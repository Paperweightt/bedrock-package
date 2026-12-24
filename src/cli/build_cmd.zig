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
        .name = "out",
        .shortcut = "o",
        .description = "out path",
        .type = .String,
        .default_value = .{ .String = "dist/pack/" },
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

    const dir = try std.Io.Dir.cwd().openDir(
        ctx.io,
        path,
        .{ .iterate = true },
    );
    defer dir.close(ctx.io);

    const out = getDist(ctx) catch |e| {
        std.log.err("error getting dist: {}", .{e});
        return error.NoDist;
    };
    defer ctx.allocator.free(out.behavior);
    defer ctx.allocator.free(out.resource);

    const project = try Project.init(ctx.allocator, ctx.io, dir);

    const bundle = Bundle.init(ctx.allocator, ctx.io, project, .{
        .bp_out = out.behavior,
        .rp_out = out.resource,
        .namespace = ctx.flag("id", []const u8),
        .dev = ctx.flag("watch", bool),
    });

    try bundle.build();
}

fn getDist(ctx: zli.CommandContext) !struct { resource: []const u8, behavior: []const u8 } {
    const name = try getName(ctx);
    var behavior: ?[]u8 = null;
    var resource: ?[]u8 = null;

    if (ctx.isFlagSet("out")) {
        const out = ctx.flag("out", []const u8);
        const full_path = try std.Io.Dir.cwd().realPathFileAlloc(ctx.io, ".", ctx.allocator);
        defer ctx.allocator.free(full_path);

        behavior = try std.fs.path.join(ctx.allocator, &.{ full_path, out, "bp" });
        resource = try std.fs.path.join(ctx.allocator, &.{ full_path, out, "rp" });
    } else {
        behavior = try std.fs.path.join(
            ctx.allocator,
            &.{ ctx.flag("behavior_out", []const u8), name },
        );
        resource = try std.fs.path.join(
            ctx.allocator,
            &.{ ctx.flag("resource_out", []const u8), name },
        );
    }

    const bpPtr = &(behavior orelse return error.No);
    const rpPtr = &(resource orelse return error.No);

    try normalizePath(bpPtr, ctx.environ_map, ctx.allocator);
    try normalizePath(rpPtr, ctx.environ_map, ctx.allocator);

    return .{
        .resource = resource orelse return error.NoBehaviorDist,
        .behavior = behavior orelse return error.NoResourceDist,
    };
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
