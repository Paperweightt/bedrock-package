const std = @import("std");

pub const PackType = enum { resource, behavior, other };

pub const Manifest = struct {
    header: struct { name: []const u8, description: []const u8, version: [3]u32 },
    modules: []struct { description: []const u8 = "", type: []const u8, version: [3]u32 },

    pub fn fromFile(allocator: std.mem.Allocator, io: std.Io, file: std.Io.File) !std.json.Parsed(Manifest) {
        const len = try file.length(io);
        const size = std.math.cast(usize, len) orelse return error.FileTooBig;

        const contents = try allocator.alloc(u8, size);
        defer allocator.free(contents);

        _ = try file.readPositionalAll(io, contents, 0);

        return fromSlice(allocator, contents);
    }

    pub fn fromSlice(allocator: std.mem.Allocator, slice: []const u8) !std.json.Parsed(Manifest) {
        return std.json.parseFromSlice(
            Manifest,
            allocator,
            slice,
            .{
                .ignore_unknown_fields = true,
                .allocate = .alloc_always,
            },
        );
    }

    pub fn packType(self: *const Manifest) PackType {
        for (self.modules) |module| {
            if (std.mem.eql(u8, module.type, "resources")) {
                return PackType.resource;
            }
            if (std.mem.eql(u8, module.type, "script") or
                std.mem.eql(u8, module.type, "data"))
            {
                return PackType.behavior;
            }
        }
        return PackType.other;
    }
};

test {
    var debug_allocator = std.heap.DebugAllocator(.{}).init;
    defer if (debug_allocator.deinit() == .leak) {
        std.debug.print("Memory leak detected!\n", .{});
    };

    const io = std.testing.io;

    var file = try std.Io.Dir.cwd().openFile(
        io,
        "./test/mcaddon/packs/bp/manifest.json",
        .{},
    );
    defer file.close(io);

    const gpa = debug_allocator.allocator();

    const manifest = try Manifest.fromFile(gpa, io, file);
    defer manifest.deinit();

    std.debug.assert(manifest.value.packType() == .behavior);
}

test {
    var debug_allocator = std.heap.DebugAllocator(.{}).init;
    defer if (debug_allocator.deinit() == .leak) {
        std.debug.print("Memory leak detected!\n", .{});
    };

    const io = std.testing.io;

    var file = try std.Io.Dir.cwd().openFile(
        io,
        "./test/mcaddon/packs/rp/manifest.json",
        .{},
    );
    defer file.close(io);

    const gpa = debug_allocator.allocator();

    const manifest = try Manifest.fromFile(gpa, io, file);
    defer manifest.deinit();

    std.debug.assert(manifest.value.packType() == .resource);
}
