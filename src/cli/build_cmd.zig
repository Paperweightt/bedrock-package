const std = @import("std");
const zli = @import("zli");

const init = @import("init.zig");
const version = @import("version.zig");
const scan = @import("scan.zig");
const Pack = @import("../lib/objects/pack.zig").Pack;
const Manifest = @import("../lib/objects/manifest.zig").Manifest;

pub fn register(init_options: zli.InitOptions) !*zli.Command {
    const cmd = try zli.Command.init(init_options, .{
        .name = "build",
        .description = "Build to com.mojang or locally",
    }, build);

    try cmd.addPositionalArg(.{
        .name = "behavior",
        .description = "Path of behavior",
        .required = true,
    });

    try cmd.addPositionalArg(.{
        .name = "resource",
        .description = "Path of resource",
        .required = true,
    });

    try cmd.addFlag(.{
        .name = "behavior_out",
        .shortcut = "b",
        .description = "Path to behavior output",
        .type = .String,
        .default_value = .{ .String = "~/AppData/Roaming/Minecraft Bedrock/Users/Shared/games/com.mojang/development_behavior_packs/" },
    });

    try cmd.addFlag(.{
        .name = "resource_out",
        .shortcut = "r",
        .description = "Path to resource output",
        .type = .String,
        .default_value = .{ .String = "~/AppData/Roaming/Minecraft Bedrock/Users/Shared/games/com.mojang/development_resource_packs/" },
    });

    try cmd.addFlag(.{
        .name = "node_modules",
        .shortcut = "n",
        .description = "Path to node_modules",
        .type = .String,
        .default_value = .{ .String = "./node_modules/" },
    });

    try cmd.addFlag(.{
        .name = "watch",
        .shortcut = "w",
        .description = "Automatically build",
        .type = .Bool,
        .default_value = .{ .Bool = false },
    });

    return cmd;
}

fn build(ctx: zli.CommandContext) !void {
    const behavior_dir = try std.Io.Dir.cwd().openDir(
        ctx.io,
        ctx.getArg("behavior") orelse "",
        .{},
    );
    defer behavior_dir.close(ctx.io);

    const resource_dir = try std.Io.Dir.cwd().openDir(
        ctx.io,
        ctx.getArg("resource") orelse "",
        .{},
    );
    defer resource_dir.close(ctx.io);

    const behavior = try Pack.fromDir(ctx.allocator, ctx.io, behavior_dir);
    const resource = try Pack.fromDir(ctx.allocator, ctx.io, resource_dir);

    const behavior_dist = try std.fs.path.join(
        ctx.allocator,
        &.{ ctx.flag("behavior_out", []const u8), behavior.manifest.header.name },
    );
    const resource_dist = try std.fs.path.join(
        ctx.allocator,
        &.{ ctx.flag("resource_out", []const u8), behavior.manifest.header.name },
    );

    try behavior.link_as_main(ctx.allocator, behavior_dist);
    try resource.link_as_main(ctx.allocator, resource_dist);
}
