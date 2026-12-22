const std = @import("std");
const zli = @import("zli");
const builtin = @import("builtin");

const init = @import("init.zig");
const version = @import("version.zig");
const scan = @import("scan.zig");
const Project = @import("../lib/objects/project.zig").Project;
const Bundle = @import("../lib/bundle.zig").Bundle;

const DEFAULT_BEHAVIOR_OUT = "~\\AppData\\Roaming\\Minecraft Bedrock\\Users\\Shared\\games\\com.mojang\\development_behavior_packs\\";
const DEFAULT_RESOURCE_OUT = "~\\AppData\\Roaming\\Minecraft Bedrock\\Users\\Shared\\games\\com.mojang\\development_resource_packs\\";

pub fn register(init_options: zli.InitOptions) !*zli.Command {
    const cmd = try zli.Command.init(init_options, .{
        .name = "build",
        .description = "Build to com.mojang or locally",
    }, build);

    try cmd.addPositionalArg(.{
        .name = "path",
        .description = "Path to project",
        .required = false,
    });

    try cmd.addFlag(.{
        .name = "id",
        .shortcut = "i",
        .description = "Namespace of project",
        .type = .String,
        .default_value = .{ .String = "main" },
    });

    try cmd.addFlag(.{
        .name = "behavior_out",
        .shortcut = "b",
        .description = "Path to behavior output",
        .type = .String,
        .default_value = .{ .String = DEFAULT_BEHAVIOR_OUT },
    });

    try cmd.addFlag(.{
        .name = "resource_out",
        .shortcut = "r",
        .description = "Path to resource output",
        .type = .String,
        .default_value = .{ .String = DEFAULT_RESOURCE_OUT },
    });

    try cmd.addFlag(.{
        .name = "watch",
        .shortcut = "w",
        .description = "Automatically build",
        .type = .Bool,
        .default_value = .{ .Bool = false },
    });

    try cmd.addFlag(.{
        .name = "name",
        .shortcut = "n",
        .description = "Include a name",
        .type = .String,
        .default_value = .{ .String = "auto" },
    });

    return cmd;
}

fn build(ctx: zli.CommandContext) !void {
    const path = ctx.getArg("path") orelse ".";
    const name = try getName(ctx);

    const dir = try std.Io.Dir.cwd().openDir(
        ctx.io,
        path,
        .{ .iterate = true },
    );
    defer dir.close(ctx.io);

    var behavior_dist = try std.fs.path.join(
        ctx.allocator,
        &.{ ctx.flag("behavior_out", []const u8), name },
    );
    var resource_dist = try std.fs.path.join(
        ctx.allocator,
        &.{ ctx.flag("resource_out", []const u8), name },
    );

    try normalizePath(&behavior_dist, ctx.environ_map, ctx.allocator);
    try normalizePath(&resource_dist, ctx.environ_map, ctx.allocator);

    const project = try Project.init(ctx.allocator, ctx.io, dir);

    const bundle = Bundle.init(ctx.allocator, ctx.io, project, .{
        .bp_out = behavior_dist,
        .rp_out = resource_dist,
        .namespace = ctx.flag("id", []const u8),
        .dev = ctx.flag("watch", bool),
    });

    try bundle.build();
}

fn getName(ctx: zli.CommandContext) ![]const u8 {
    const name = ctx.flag("name", []const u8);

    if (ctx.getArg("path")) |path| {
        return try ctx.allocator.dupe(u8, std.fs.path.basename(path));
    }

    if (std.mem.eql(u8, name, "auto")) {
        const cwd_path = try std.process.currentPathAlloc(ctx.io, ctx.allocator);
        defer ctx.allocator.free(cwd_path);

        return try ctx.allocator.dupe(u8, std.fs.path.basename(cwd_path));
    }

    return try ctx.allocator.dupe(u8, name);
}

fn normalizePath(
    path: *[]u8,
    environ_map: ?*const std.process.Environ.Map,
    allocator: std.mem.Allocator,
) !void {
    if (std.mem.startsWith(u8, path.*, "~")) {
        const map = environ_map orelse return error.EnvironmentMapNotFound;
        const home_env = if (builtin.os.tag == .windows) "USERPROFILE" else "HOME";
        const home_dir = map.get(home_env) orelse return error.EnvironmentVariableNotFound;

        const target_path = try std.fs.path.join(allocator, &.{ home_dir, path.*[2..] });

        path.* = target_path;
    }
}
