const std = @import("std");

pub const Package = struct {
    @"$schema": []const u8 = "https://json.schemastore.org/package.json",
    name: []const u8 = "",
    description: []const u8 = "",
    version: []const u8 = "0.1.0",
    type: []const u8 = "module",
    scripts: ?std.json.ArrayHashMap([]const u8) = null,
    files: ?[]const []const u8 = null,
    devDependencies: std.json.ArrayHashMap([]const u8) = .{},
    dependencies: std.json.ArrayHashMap([]const u8) = .{},

    pub fn fromDir(
        allocator: std.mem.Allocator,
        io: std.Io,
        dir: std.Io.Dir,
    ) !std.json.Parsed(Package) {
        const file = dir.openFile(io, "package.json", .{}) catch return error.NoPackageFound;
        defer file.close(io);
        return try fromFile(allocator, io, file);
    }

    pub fn fromFile(
        allocator: std.mem.Allocator,
        io: std.Io,
        file: std.Io.File,
    ) !std.json.Parsed(Package) {
        const len = try file.length(io);
        const size = std.math.cast(usize, len) orelse return error.FileTooBig;

        const contents = try allocator.alloc(u8, size);
        defer allocator.free(contents);

        _ = try file.readPositionalAll(io, contents, 0);

        return fromSlice(allocator, contents);
    }

    pub fn fromSlice(
        allocator: std.mem.Allocator,
        slice: []const u8,
    ) !std.json.Parsed(Package) {
        return std.json.parseFromSlice(
            Package,
            allocator,
            slice,
            .{
                .ignore_unknown_fields = true,
                .allocate = .alloc_always,
            },
        );
    }

    pub fn getAllDependencies(gpa: std.mem.Allocator, io: std.Io, package: Package, dir: std.Io.Dir) !std.StringHashMapUnmanaged(void) {
        var visited: std.StringHashMapUnmanaged(void) = .empty;
        var stack: std.ArrayList([]const u8) = .empty;

        for (package.dependencies.map.keys()) |key| {
            try stack.append(gpa, key);
        }

        while (stack.pop()) |key| {
            try visited.put(gpa, key, {});

            const sub_dir = dir.openDir(io, key, .{}) catch |err| {
                std.log.err("Issue finding package {s} | {}\n", .{ key, err });
                continue;
            };
            defer sub_dir.close(io);

            const sub_package = try Package.fromDir(gpa, io, sub_dir);
            defer sub_package.deinit();

            for (sub_package.value.dependencies.map.keys()) |sub_key| {
                if (visited.contains(sub_key)) continue;
                try stack.append(gpa, sub_key);
            }
        }

        return visited;
    }
};
