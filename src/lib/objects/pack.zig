const std = @import("std");
const zlob = @import("zlob");
const Manifest = @import("manifest.zig").Manifest;
const PackType = @import("manifest.zig").PackType;
const link = @import("../link.zig");
const Json = @import("file_types/json.zig").Json;

pub const Pack = struct {
    io: std.Io,
    manifest: Manifest,
    dir: std.Io.Dir,

    pub fn init(
        io: std.Io,
        manifest: Manifest,
        dir: std.Io.Dir,
    ) Pack {
        return Pack{ .io = io, .manifest = manifest, .dir = dir };
    }

    pub fn fromDir(
        allocator: std.mem.Allocator,
        io: std.Io,
        dir: std.Io.Dir,
    ) !Pack {
        const maybe_file = dir.openFile(io, "manifest.json", .{}) catch return error.NoManifest;
        defer maybe_file.close(io);

        const manifest = Manifest.fromFile(allocator, io, maybe_file) catch return error.ManifestNonValid;

        return Pack{ .io = io, .manifest = manifest.value, .dir = dir };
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
