const std = @import("std");
const Manifest = @import("manifest.zig").Manifest;
const PackType = @import("manifest.zig").PackType;

const copy: []const []const u8 = .{ "textures", "loot_tables" };

pub const Pack = struct {
    arena: std.heap.ArenaAllocator,
    io: std.Io,

    manifest: Manifest,
    dir: std.Io.Dir,

    pub fn init(child_allocator: std.mem.Allocator, io: std.Io, manifest: Manifest, dir: std.Io.Dir) Pack {
        var self = Pack{ .arena = std.heap.ArenaAllocator.init(child_allocator), .io = io, .manifest = manifest, .dir = dir };

        errdefer self.arena.deinit();

        return self;
    }

    pub fn fromDir(child_allocator: std.mem.Allocator, io: std.Io, dir: std.Io.Dir) !Pack {
        const maybe_file = try dir.openFile(io, "manifest.json", .{});
        defer maybe_file.close();

        const manifest = Manifest.fromFile(child_allocator, io, maybe_file);

        var self = Pack{ .arena = std.heap.ArenaAllocator.init(child_allocator), .io = io, .manifest = manifest, .dir = dir };

        errdefer self.arena.deinit();

        return self;
    }

    pub fn copy_as_lib(
        self: *Pack,
        allocator: std.mem.Allocator,
        dest_path: []const u8,
        namespace: []const u8,
    ) !void {
        for (copy) |path| {
            self.copy_folder(allocator, path, dest_path);
        }
    }

    pub fn copy_as_main(
        self: *Pack,
        allocator: std.mem.Allocator,
        dest_path: []const u8,
    ) !void {
        for (copy) |path| {
            self.copy_folder(allocator, path, dest_path);
        }
    }

    pub fn setIdentifiers(self: *Attachable, identifier: []const u8) void {
        self.json.value.known.@"minecraft:attachable".known.description.known.identifier = identifier;
    }

    pub fn copy_folder(
        self: *Pack,
        allocator: std.mem.Allocator,
        folder: []const u8,
        dest_path: []const u8,
    ) !void {
        const full_dest_path = std.fs.path.join(allocator, .{ dest_path, folder });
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
        self.arena.deinit();
    }
};
