const std = @import("std");
const zlob = @import("zlob");
const Manifest = @import("manifest.zig").Manifest;
const PackType = @import("manifest.zig").PackType;
const link = @import("../link.zig");

const copy: []const []const u8 = .{ "textures", "loot_tables" };

const BP_COPY_EDIT_GLOB = [_][]const u8{
    "entities/!(player.json)",
    "{animations,animation_controllers,blocks,dialogue,items,loot_tables,recipes,trading}/*",
};

const RP_COPY_EDIT_GLOBS = [_][]const u8{
    "{animations,animation_controllers,render_controllers,attachables,block_culling,entity,fog,particles}/*",
    "models/{entity,blocks}/*",
};

const BP_LINK_GLOB = [_][]const u8{
    "manifest.json",
    "entities/!(player.json)",
    "scripts/",
    "{animations,animation_controllers,blocks,dialogue,items,loot_tables,recipes,trading}/*",
};

const RP_LINK_GLOBS = [_][]const u8{
    "manifest.json",
    "{animations,animation_controllers,render_controllers,attachables,block_culling,entity,fog,particles}/*",
    "models/{entity,blocks}/*",
};

pub const Pack = struct {
    io: std.Io,
    manifest: Manifest,
    dir: std.Io.Dir,

    pub fn init(
        io: std.Io,
        manifest: Manifest,
        dir: std.Io.Dir,
    ) Pack {
        var self = Pack{
            .io = io,
            .manifest = manifest,
            .dir = dir,
        };

        errdefer self.deinit();

        return self;
    }

    pub fn fromDir(
        allocator: std.mem.Allocator,
        io: std.Io,
        dir: std.Io.Dir,
    ) !Pack {
        const maybe_file = dir.openFile(io, "manifest.json", .{}) catch return error.NoManifest;
        defer maybe_file.close(io);

        const manifest = Manifest.fromFile(allocator, io, maybe_file) catch return error.ManifestNonValid;

        return Pack{
            .io = io,
            .manifest = manifest.value,
            .dir = dir,
        };
    }

    pub fn copy_as_lib(
        self: *Pack,
        allocator: std.mem.Allocator,
        dest_path: []const u8,
        namespace: []const u8,
    ) !void {
        _ = namespace;
        // for (copy) |path| {
        //     self.copy_folder(allocator, path, dest_path);
        // }
        switch (self.packType()) {
            .resource => try self.copy_edit_globs(allocator, &RP_LINK_GLOBS, dest_path),
            .behavior => try self.copy_edit_globs(allocator, &BP_LINK_GLOB, dest_path),
            .other => {},
        }
    }

    pub fn copy_edit_globs(
        self: Pack,
        allocator: std.mem.Allocator,
        globs: []const []const u8,
        dest_path: []const u8,
    ) !void {
        const base_path = try self.dir.realPathFileAlloc(self.io, ".", allocator);
        defer allocator.free(base_path);

        std.debug.print("{s}\n", .{base_path});

        for (globs) |glob| {
            var maybe_result = try zlob.matchAt(
                allocator,
                self.io,
                base_path,
                glob,
                .{ .brace = true, .extglob = true, .mark = true },
            );

            if (maybe_result) |*result| {
                defer result.deinit();
                var it = result.iterator();
                while (it.next()) |path| {
                    const full_dest_path = try std.fs.path.join(allocator, &.{ dest_path, path });
                    defer allocator.free(full_dest_path);

                    if (std.mem.endsWith(u8, path, "/")) {
                        std.debug.print("copy edit  {s} \n", .{path});
                    } else {
                        std.debug.print("copy edit  {s} \n", .{path});
                    }
                }
            }
        }
    }

    pub fn link_globs(
        self: Pack,
        allocator: std.mem.Allocator,
        globs: []const []const u8,
        dest_path: []const u8,
    ) !void {
        const base_path = try self.dir.realPathFileAlloc(self.io, ".", allocator);
        defer allocator.free(base_path);

        std.debug.print("{s}\n", .{base_path});

        for (globs) |glob| {
            var maybe_result = try zlob.matchAt(
                allocator,
                self.io,
                base_path,
                glob,
                .{ .brace = true, .extglob = true, .mark = true },
            );

            if (maybe_result) |*result| {
                defer result.deinit();
                var it = result.iterator();
                while (it.next()) |path| {
                    const full_dest_path = try std.fs.path.join(allocator, &.{ dest_path, path });
                    defer allocator.free(full_dest_path);

                    if (std.mem.endsWith(u8, path, "/")) {
                        std.debug.print("junction  {s} \n", .{path});
                        // link.createJunction(allocator, path, full_dest_path);
                    } else {
                        std.debug.print("hardlink  {s} \n", .{path});
                        // link.createHardLink(allocator, path, full_dest_path);
                    }
                }
            }
        }
    }

    pub fn link_as_main(
        self: Pack,
        allocator: std.mem.Allocator,
        dest_path: []const u8,
    ) !void {
        // for (copy) |path| {
        //     self.copy_folder(allocator, path, dest_path);
        // }

        switch (self.packType()) {
            .resource => try self.link_globs(allocator, &RP_LINK_GLOBS, dest_path),
            .behavior => try self.link_globs(allocator, &BP_LINK_GLOB, dest_path),
            .other => {},
        }
    }

    pub fn copy_folder(
        self: *Pack,
        allocator: std.mem.Allocator,
        folder: []const u8,
        dest_path: []const u8,
    ) !void {
        const full_dest_path = try std.fs.path.join(allocator, .{ dest_path, folder });
        var src_dir = self.dir.openDir(self.io, folder) catch return;
        var dest_dir = try std.Io.Dir.cwd().openDir(full_dest_path, .{ .iterate = true });
        defer dest_dir.close();

        var walker = try self.dir.walk(allocator);
        defer walker.deinit();

        while (try walker.next()) |entry| {
            switch (entry.kind) {
                .directory => {
                    try dest_dir.makePath(entry.path);
                },
                .file => {
                    if (std.fs.path.dirname(entry.path)) |dir| {
                        try dest_dir.makePath(dir);
                    }
                    try src_dir.copyFile(entry.path, dest_dir, entry.path, .{});
                },
                else => {},
            }
        }
    }

    pub fn packType(self: *const Pack) PackType {
        return self.manifest.packType();
    }

    pub fn deinit(self: *Pack) void {
        self.dir.close(self.io);
    }
};
