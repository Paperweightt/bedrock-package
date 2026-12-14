const std = @import("std");
const Pack = @import("pack.zig").Pack;
const Package = @import("../json/package.zig").Package;

const merges: []const []const u8 = .{};
const copies: []const []const u8 = .{};

const Dependency = struct {
    pack: Pack,
    package_name: []const u8,
};

pub const Project = struct {
    allocator: std.mem.Allocator,
    io: std.Io,

    main: struct { resource: Pack, behavior: Pack },
    dependencies: std.ArrayList(Dependency) = .empty,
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
                std.debug.print("main      | {s} \n", .{path});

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
            const package_path = try std.fs.path.join(self.allocator, &.{ "node_modules", path });
            defer self.allocator.free(package_path);

            const package_dir = try self.dir.openDir(self.io, package_path, .{});
            defer package_dir.close(self.io);

            const child_package = Package.fromDir(self.allocator, self.io, package_dir) catch continue;

            if (child_package.value.files) |paths| {
                for (paths) |entry| {
                    const pack_dir = package_dir.openDir(self.io, entry, .{}) catch continue;
                    const pack = Pack.fromDir(self.allocator, self.io, pack_dir) catch continue;

                    try self.addDepencency(pack, try self.allocator.dupe(u8, path));
                }
            }
        }
    }

    fn addDepencency(self: *Project, pack: Pack, package_name: []const u8) !void {
        std.debug.print("package   | {s} | {s}\n", .{ package_name, pack.manifest.header.name });
        try self.dependencies.append(self.allocator, Dependency{
            .pack = pack,
            .package_name = package_name,
        });
    }

    pub fn build_dev(
        self: Project,
        allocator: std.mem.Allocator,
        rp_folder: []const u8,
        bp_folder: []const u8,
        namespace: []const u8,
    ) !void {
        try self.link_main_packs(allocator, rp_folder, bp_folder);
        try self.copy_dependencies(allocator, rp_folder, bp_folder, namespace);
    }

    fn copy_dependencies(
        self: Project,
        allocator: std.mem.Allocator,
        rp_folder: []const u8,
        bp_folder: []const u8,
        namespace: []const u8,
    ) !void {
        for (self.dependencies.items) |entry| {
            const pack = entry.pack;
            const package_name = entry.package_name;

            const folder = switch (pack.packType()) {
                .resource => rp_folder,
                .behavior => bp_folder,
                .other => continue,
            };

            try pack.copy_as_lib(allocator, folder, package_name, namespace);
        }
    }

    fn link_main_packs(
        self: Project,
        allocator: std.mem.Allocator,
        rp_folder: []const u8,
        bp_folder: []const u8,
    ) !void {
        try self.main.behavior.link_as_main(allocator, bp_folder);
        try self.main.resource.link_as_main(allocator, rp_folder);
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

    pub fn deinit(self: *Project) void {
        self.allocator.deinit();
    }
};
