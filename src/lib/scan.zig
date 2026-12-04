const std = @import("std");
const debug = std.debug;

const WalkOptions = struct {
    max_depth: usize = 4,
    follow_symlinks: bool = true,
};

pub fn treeWalk(allocator: std.mem.Allocator, io: std.Io, dir: std.Io.Dir, options: WalkOptions) !void {
    if (options.max_depth == 0) return;

    var iterable = dir.iterate();

    const maybe_file: ?std.Io.File = dir.openFile(io, "package.json", .{}) catch |err| switch (err) {
        error.FileNotFound => null,
        else => return err,
    };

    if (maybe_file) |file| {
        defer file.close(io);

        const folders = try evaluatePackage(allocator, io, file);
        defer folders.deinit();

        for (folders.value.files) |folder| {
            const full_path = try std.fs.path.join(allocator, &.{ folder, "manifest.json" });
            defer allocator.free(full_path);

            const maybe_manifest: ?std.Io.File = dir.openFile(io, full_path, .{}) catch |err| switch (err) {
                error.FileNotFound => continue,
                error.BadPathName => continue,
                else => return err,
            };

            if (maybe_manifest) |manifest| {
                const config = evaluateManifest(allocator, io, manifest) catch continue;
                defer config.deinit();

                debug.print("{s}: {s}\n", .{ config.value.header.name, config.value.header.description });
            }
        }
    }

    while (try iterable.next(io)) |entry| {
        if (entry.kind == .directory or entry.kind == .sym_link) {
            var sub_dir = dir.openDir(io, entry.name, .{ .iterate = true }) catch |err| switch (err) {
                error.NotDir, error.FileNotFound, error.AccessDenied => continue,
                else => return err,
            };
            defer sub_dir.close(io);

            try treeWalk(allocator, io, sub_dir, .{
                .max_depth = options.max_depth - 1,
                .follow_symlinks = options.follow_symlinks,
            });
        }
    }
}

const Package = struct {
    files: []const []const u8 = &.{},
};

fn evaluatePackage(allocator: std.mem.Allocator, io: std.Io, file: std.Io.File) !std.json.Parsed(Package) {
    const len = try file.length(io);
    const size = std.math.cast(usize, len) orelse return error.FileTooBig;

    const contents = try allocator.alloc(u8, size);
    defer allocator.free(contents);

    _ = try file.readPositionalAll(io, contents, 0);

    return std.json.parseFromSlice(
        Package,
        allocator,
        contents,
        .{
            .ignore_unknown_fields = true,
            .allocate = .alloc_always,
        },
    );
}

const Manifest = struct {
    header: struct { name: []const u8, description: []const u8, version: [3]u32 },
};

fn evaluateManifest(allocator: std.mem.Allocator, io: std.Io, file: std.Io.File) !std.json.Parsed(Manifest) {
    const len = try file.length(io);
    const size = std.math.cast(usize, len) orelse return error.FileTooBig;

    const contents = try allocator.alloc(u8, size);
    defer allocator.free(contents);

    _ = try file.readPositionalAll(io, contents, 0);
    return std.json.parseFromSlice(
        Manifest,
        allocator,
        contents,
        .{
            .ignore_unknown_fields = true,
            .allocate = .alloc_always,
        },
    );
}

test {
    var debug_allocator = std.heap.DebugAllocator(.{}).init;
    defer if (debug_allocator.deinit() == .leak) {
        std.debug.print("Memory leak detected!\n", .{});
    };

    const io = std.testing.io;

    var dir = try std.Io.Dir.cwd().openDir(
        io,
        ".\\test\\mcaddon\\node_modules",
        .{ .iterate = true },
    );
    defer dir.close(io);

    const gpa = debug_allocator.allocator();

    try treeWalk(gpa, io, dir, .{});
}
