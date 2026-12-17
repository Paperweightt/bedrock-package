const std = @import("std");
const zlob = @import("zlob");
const link = @import("link.zig");
const Project = @import("./objects/project.zig").Project;
const Dependency = @import("./objects/project.zig").Dependency;
const Pack = @import("./objects/pack.zig").Pack;
const Json = @import("./objects/file_types/json.zig").Json;
const C = @import("../constants.zig");

pub const Bundle = struct {
    allocator: std.mem.Allocator,
    io: std.Io,
    project: Project,
    config: Config,

    pub const Config = struct {
        rp_out: []const u8,
        bp_out: []const u8,
        namespace: []const u8,
        dev: bool = false,
        dry: bool = false,
    };

    pub fn init(allocator: std.mem.Allocator, io: std.Io, project: Project, config: Config) Bundle {
        return Bundle{ .allocator = allocator, .io = io, .project = project, .config = config };
    }

    pub fn build(self: Bundle) !void {
        std.debug.print("rp out    | {s}\nbp out    | {s}\n", .{
            self.config.rp_out,
            self.config.bp_out,
        });

        self.emptyFolder(self.config.rp_out) catch |err| {
            std.log.err("Could not empty resource: {}", .{err});
        };

        self.emptyFolder(self.config.bp_out) catch |err| {
            std.log.err("Could not empty behavior: {}", .{err});
        };

        try self.linkRoot();
        try self.copyDependencies();
    }

    fn emptyFolder(self: Bundle, path: []const u8) !void {
        const folder = try self.project.dir.createDirPathOpen(self.io, path, .{
            .open_options = .{ .iterate = true },
        });
        defer folder.close(self.io);

        var iter = folder.iterate();
        while (try iter.next(self.io)) |entry| {
            try folder.deleteTree(self.io, entry.name);
        }
    }

    fn linkRoot(self: Bundle) !void {
        try self.linkPack(self.project.main.behavior);
        try self.linkPack(self.project.main.resource);
    }

    fn copyDependencies(self: Bundle) !void {
        for (self.project.dependencies.items) |dependency| {
            try self.copyDependency(dependency);
        }
    }

    pub fn linkPack(self: Bundle, pack: Pack) !void {
        const dest_path, const globs = switch (pack.packType()) {
            .resource => .{ self.config.rp_out, &C.RP_LINK_GLOBS },
            .behavior => .{ self.config.bp_out, &C.BP_LINK_GLOBS },
            else => return error.UnsupportedPackType,
        };

        const base_path = try pack.dir.realPathFileAlloc(self.io, ".", self.allocator);
        defer self.allocator.free(base_path);

        std.debug.print("\n----------+- {s}\n", .{base_path});

        for (globs) |glob| {
            var result = try self.matchAt(base_path, glob) orelse continue;
            defer result.deinit();

            var it = result.iterator();
            while (it.next()) |path| {
                const full_dest_path = try std.fs.path.join(self.allocator, &.{ dest_path, path });
                defer self.allocator.free(full_dest_path);
                const full_base_path = try std.fs.path.join(self.allocator, &.{ base_path, path });
                defer self.allocator.free(full_base_path);

                if (std.mem.endsWith(u8, path, "/")) {
                    std.debug.print("junction  | {s} -> {s}\n", .{ path, full_dest_path });
                    try link.createJunction(self.allocator, self.io, full_dest_path, full_base_path);
                } else {
                    std.debug.print("hardlink  | {s} -> {s}\n", .{ path, full_dest_path });
                    try link.createHardLink(self.allocator, full_dest_path, full_base_path);
                }
            }
        }
    }

    fn copyDependency(self: Bundle, dependency: Dependency) !void {
        const dest_path, const edits = switch (dependency.pack.packType()) {
            .resource => .{ self.config.rp_out, &C.RP_NAMESPACE_EDIT_GLOBS },
            .behavior => .{ self.config.bp_out, &C.BP_NAMESPACE_EDIT_GLOBS },
            else => return error.UnsupportedPackType,
        };

        const base_path = try dependency.pack.dir.realPathFileAlloc(self.io, ".", self.allocator);
        defer self.allocator.free(base_path);

        std.debug.print("\n---------------+- {s}\n", .{dependency.package_name});

        for (edits) |edit| {
            var result = try self.matchAt(base_path, edit.glob) orelse continue;
            defer result.deinit();

            var it = result.iterator();
            while (it.next()) |path| {
                if (!std.mem.endsWith(u8, path, "/")) {
                    std.log.err("glob:{s} found file:{s}", .{ path, edit.glob });
                    continue;
                }

                const full_dest_path = try std.fs.path.join(self.allocator, &.{
                    dest_path,
                    path,
                    "node_modules",
                    dependency.package_name,
                });
                defer self.allocator.free(full_dest_path);

                const in_dir = try dependency.pack.dir.openDir(self.io, path, .{ .iterate = true });
                defer in_dir.close(self.io);

                const out_dir = try dependency.pack.dir.createDirPathOpen(self.io, full_dest_path, .{});
                defer out_dir.close(self.io);

                try self.copyDependencyFolder(in_dir, out_dir, edit.file_type);
            }
        }
    }

    fn copyDependencyFolder(self: Bundle, in_dir: std.Io.Dir, out_dir: std.Io.Dir, file_type: Json.FileTypes) !void {
        var walker = try in_dir.walk(self.allocator);
        defer walker.deinit();

        while (try walker.next(self.io)) |entry| {
            if (entry.kind != .file) continue;

            const file = try in_dir.openFile(self.io, entry.path, .{});
            defer file.close(self.io);

            var json = try Json.fromFile(self.allocator, self.io, file_type, file);
            defer json.deinit();

            try json.setNamespace(self.allocator, self.config.namespace, .{ .inline_old = true });

            const out = try json.stringify(self.allocator, .{});
            defer self.allocator.free(out);

            if (std.fs.path.dirname(entry.path)) |dir_path| {
                try out_dir.createDirPath(self.io, dir_path);
            }

            const dest_file = try out_dir.createFile(self.io, entry.path, .{});
            defer dest_file.close(self.io);

            try dest_file.writeStreamingAll(self.io, out);
        }
    }

    fn matchAt(self: Bundle, path: []const u8, glob: []const u8) !?zlob.ZlobResults {
        return zlob.matchAt(
            self.allocator,
            self.io,
            path,
            glob,
            .{ .brace = true, .extglob = true, .mark = true },
        );
    }
};
