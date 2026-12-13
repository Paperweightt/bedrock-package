const std = @import("std");
const Pack = @import("pack.zig").Pack;
const Package = @import("../json/package.zig").Package;

const merges: []const []const u8 = .{};
const copies: []const []const u8 = .{};

pub const Project = struct {
    allocator: std.mem.Allocator,
    io: std.Io,

    main: struct { resource: Pack, behavior: Pack },
    dependencies: std.ArrayList(Pack) = .empty,
    dir: std.Io.Dir,

    pub fn init(
        allocator: std.mem.Allocator,
        io: std.Io,
        dir: std.Io.Dir,
    ) !Project {
        const package = Package.fromDir(allocator, io, dir) catch return error.FailedPackageParse;
        defer package.deinit();

        var resource: ?Pack = null;
        var behavior: ?Pack = null;

        if (package.value.files) |paths| {
            for (paths) |path| {
                std.debug.print("main   | {s} \n", .{path});

                const pack_dir = try dir.openDir(io, path, .{});
                const pack = try Pack.fromDir(allocator, io, pack_dir);

                switch (pack.packType()) {
                    .resource => resource = pack,
                    .behavior => behavior = pack,
                    .other => {},
                }
            }
        }

        var self = Project{
            .allocator = allocator,
            .dir = dir,
            .io = io,
            .main = .{
                .resource = resource orelse return error.NoResource,
                .behavior = behavior orelse return error.NoBehavior,
            },
        };

        try self.addPackageDependencies(package.value);

        return self;
    }

    fn addPackageDependencies(
        self: *Project,
        package: Package,
    ) !void {
        for (package.dependencies.map.keys()) |path| {
            const package_path = try std.fs.path.join(self.allocator, &.{
                "node_modules",
                path,
                "package.json",
            });
            defer self.allocator.free(package_path);

            const child_package_file = try self.dir.openFile(self.io, package_path, .{});
            defer child_package_file.close(self.io);

            const child_package = Package.fromFile(
                self.allocator,
                self.io,
                child_package_file,
            ) catch continue;

            if (child_package.value.files) |paths| {
                var has_pack = false;

                for (paths) |entry| {
                    const pack_dir = self.dir.openDir(self.io, entry, .{}) catch continue;
                    const pack = Pack.fromDir(self.allocator, self.io, pack_dir) catch continue;

                    has_pack = true;

                    try self.addDepencency(pack);
                }

                if (has_pack) {
                    std.debug.print("package|{s}\n", .{path});
                }
            }
        }
    }

    fn addDepencency(self: *Project, pack: Pack) !void {
        try self.dependencies.append(self.allocator, pack);
    }

    pub fn build_dev(
        self: Project,
        allocator: std.mem.Allocator,
        rp_folder: []const u8,
        bp_folder: []const u8,
    ) !void {
        try self.link_main_packs(allocator, rp_folder, bp_folder);
    }

    fn link_main_packs(
        self: Project,
        allocator: std.mem.Allocator,
        rp_folder: []const u8,
        bp_folder: []const u8,
    ) !void {
        try self.main.behavior.link_as_main(allocator, bp_folder);
        try self.main.behavior.link_as_main(allocator, rp_folder);
    }

    fn clear_target(self: Project, rp_folder: []const u8, bp_folder: []const u8) !void {
        const rp_dir = try std.Io.Dir.cwd().openDir(self.io, rp_folder, .{ .iterate = true });
        const bp_dir = try std.Io.Dir.cwd().openDir(self.io, bp_folder, .{ .iterate = true });

        var rp_iter = rp_dir.iterate();
        while (try rp_iter.next(self.io)) |entry| {
            try rp_dir.deleteTree(self.io, entry.name);
        }

        var bp_iter = bp_dir.iterate();
        while (try bp_iter.next(self.io)) |entry| {
            try bp_dir.deleteTree(self.io, entry.name);
        }
    }

    // pub fn build_lib(folder: []const u8) !void {}

    // fn copy(rp_folder: []const u8, bp_folder: []const u8) !void {}

    // fn merge(rp_folder: []const u8, bp_folder: []const u8) !void {}

    pub fn deinit(self: *Project) void {
        self.allocator.deinit();
    }
};

test {
    var debug_allocator = std.heap.DebugAllocator(.{}).init;
    defer if (debug_allocator.deinit() == .leak) {
        std.debug.print("Memory leak detected!\n", .{});
    };

    const io = std.testing.io;
    const packs: std.ArrayList(Pack) = .empty;

    try packs.append(
        debug_allocator,
    );
    const project = Project.init(debug_allocator, io, packs);

    defer project.deinit();

    project.build();
}
