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

    pub fn packType(self: *const Pack) PackType {
        return self.manifest.packType();
    }

    pub fn deinit(self: *Pack) void {
        self.dir.close(self.io);
    }
};
