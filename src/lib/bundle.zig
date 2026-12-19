const std = @import("std");
const zlob = @import("zlob");
const link = @import("link.zig");
const Night = @import("night");
const Project = @import("./objects/project.zig").Project;
const Dependency = @import("./objects/project.zig").Dependency;
const Pack = @import("./objects/pack.zig").Pack;
const Json = @import("./objects/file_types/json.zig").Json;
const Packtype = @import("./objects/manifest.zig").PackType;
const C = @import("../constants.zig");
const wait = @import("./wait.zig").wait;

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

    const Watch = struct {
        const vtable: Night.Default.Handler.VTable = .{ .change = change, .rename = rename };

        handler: Night.Default.Handler = .{ .vtable = &vtable },
        allocator: std.mem.Allocator,
        io: std.Io,

        bp_in: []const u8,
        bp_out: []const u8,
        rp_in: []const u8,
        rp_out: []const u8,

        fn init(bundle: Bundle, bp_path: []const u8, rp_path: []const u8) !Watch {
            return Watch{
                .rp_out = bundle.config.rp_out,
                .bp_out = bundle.config.bp_out,
                .bp_in = bp_path,
                .rp_in = rp_path,
                .allocator = bundle.allocator,
                .io = bundle.io,
            };
        }

        fn change(handler: *Night.Default.Handler, path: []const u8, event: Night.EventType, kind: Night.ObjectType) error{HandlerFailed}!void {
            const self: *Watch = @fieldParentPtr("handler", handler);

            const targets = .{
                .{ .dir = self.bp_in, .pack_type = .behavior },
                .{ .dir = self.rp_in, .pack_type = .resource },
            };

            inline for (targets) |target| {
                if (isSubpath(self.allocator, target.dir, path) catch return error.HandlerFailed) |rel| {
                    defer self.allocator.free(rel);
                    self.implChange(rel, path, target.pack_type, event, kind) catch return error.HandlerFailed;
                    return;
                }
            }
        }

        fn rename(handler: *Night.Default.Handler, src: []const u8, dst: []const u8, kind: Night.ObjectType) error{HandlerFailed}!void {
            const self: *Watch = @fieldParentPtr("handler", handler);

            const targets = .{
                .{ .dir = self.bp_in, .pack_type = .behavior },
                .{ .dir = self.rp_in, .pack_type = .resource },
            };

            inline for (targets) |target| {
                if (isSubpath(self.allocator, target.dir, src) catch return error.HandlerFailed) |rel| {
                    defer self.allocator.free(rel);
                    self.implChange(rel, src, target.pack_type, .deleted, kind) catch return error.HandlerFailed;
                }
                if (isSubpath(self.allocator, target.dir, dst) catch return error.HandlerFailed) |rel| {
                    defer self.allocator.free(rel);
                    self.implChange(rel, dst, target.pack_type, .created, kind) catch return error.HandlerFailed;
                }
            }
        }

        fn implChange(
            self: *Watch,
            rel_path: []const u8,
            path: []const u8,
            pack_type: Packtype,
            event: Night.EventType,
            kind: Night.ObjectType,
        ) !void {
            const in_path, const out_path, const globs = switch (pack_type) {
                .behavior => .{ self.bp_in, self.bp_out, &C.BP_LINK_GLOBS },
                .resource => .{ self.rp_in, self.rp_out, &C.RP_LINK_GLOBS },
                else => return error.UnsupportedPackType,
            };

            const options = .{ .brace = true, .extglob = true, .mark = true };
            var match = false;

            for (globs) |glob| {
                const result = try zlob.matchPathsAt(self.allocator, in_path, glob, &.{path}, options);
                if (result.len() > 0) match = true;
            }

            if (!match) return;

            const full_out = try std.fs.path.join(self.allocator, &.{ out_path, rel_path });
            defer self.allocator.free(full_out);
            const full_in = try std.fs.path.join(self.allocator, &.{ in_path, rel_path });
            defer self.allocator.free(full_in);

            if (event == .deleted) {
                std.debug.print("delete    | {s}\n", .{full_out});
                try std.Io.Dir.cwd().deleteTree(self.io, full_out);
            }

            if (event == .created) {
                if (std.fs.path.dirname(full_out)) |parent_dir| {
                    try std.Io.Dir.cwd().createDirPath(self.io, parent_dir);
                }

                if (kind == .dir) {
                    std.debug.print("junction  | {s} -> {s}\n", .{ full_in, full_out });
                    try link.createJunction(self.allocator, self.io, full_out, full_in);
                } else {
                    std.debug.print("hardlink  | {s} -> {s}\n", .{ full_in, full_out });
                    try link.createHardLink(self.allocator, full_out, full_in);
                }
            }
        }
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

        if (self.config.dev) try self.syncFolders();
    }

    pub fn syncFolders(self: Bundle) !void {
        const bp_path = try self.project.behavior.dir.realPathFileAlloc(self.io, ".", self.allocator);
        defer self.allocator.free(bp_path);
        const rp_path = try self.project.resource.dir.realPathFileAlloc(self.io, ".", self.allocator);
        defer self.allocator.free(rp_path);

        var h = try Watch.init(self, bp_path, rp_path);
        var night = try Night.Default.init(self.io, self.allocator, &h.handler);

        defer night.deinit();

        std.debug.print("Watching: {s}\n", .{rp_path});
        std.debug.print("Watching: {s}\n", .{bp_path});

        try night.watch(bp_path);
        try night.watch(rp_path);

        try wait(self.io);
    }

    fn emptyFolder(self: Bundle, path: []const u8) !void {
        const folder = std.Io.Dir.cwd().openDir(self.io, path, .{ .iterate = true }) catch |err| switch (err) {
            error.FileNotFound => return,
            else => return err,
        };
        defer folder.close(self.io);

        var iter = folder.iterate();
        while (try iter.next(self.io)) |entry| {
            try folder.deleteTree(self.io, entry.name);
        }
    }

    fn linkRoot(self: Bundle) !void {
        try self.linkPack(self.project.behavior);
        try self.linkPack(self.project.resource);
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
                const full_src_path = try std.fs.path.join(self.allocator, &.{ base_path, path });
                defer self.allocator.free(full_src_path);

                if (std.fs.path.dirname(full_dest_path)) |parent_dir| {
                    try pack.dir.createDirPath(self.io, parent_dir);
                }

                if (std.mem.endsWith(u8, path, "/")) {
                    std.debug.print("junction  | {s} -> {s}\n", .{ path, full_dest_path });

                    try link.createJunction(self.allocator, self.io, full_dest_path, full_src_path);
                } else {
                    std.debug.print("hardlink  | {s} -> {s}\n", .{ path, full_dest_path });
                    try link.createHardLink(self.allocator, full_dest_path, full_src_path);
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
        const options = .{ .brace = true, .extglob = true, .mark = true };
        return zlob.matchAt(self.allocator, self.io, path, glob, options);
    }
};

pub fn isSubpath(allocator: std.mem.Allocator, parent: []const u8, target: []const u8) !?[]const u8 {
    const rel = try std.fs.path.relative(allocator, parent, null, parent, target);

    if (rel.len == 0) return rel;

    if (std.fs.path.isAbsolute(rel)) return null;

    var it = std.mem.tokenizeAny(u8, rel, "/\\");
    if (it.next()) |first| {
        if (std.mem.eql(u8, first, "..")) return null;
    }

    return rel;
}
