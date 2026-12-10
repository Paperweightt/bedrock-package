const std = @import("std");
const zli = @import("zli");
const scan = @import("../lib/scan.zig");

pub fn register(init_options: zli.InitOptions) !*zli.Command {
    const cmd = try zli.Command.init(init_options, .{
        .name = "scan",
        .shortcut = "s",
        .description = "Scan a folder for installed dependencies",
    }, show);

    try cmd.addPositionalArg(.{
        .name = "path",
        .description = "path to scan",
        .required = false,
    });

    return cmd;
}

fn show(ctx: zli.CommandContext) !void {
    const path = ctx.isFlagSet("path") orelse ".";

    var dir = try std.Io.Dir.cwd().openDir(
        ctx.io,
        path,
        .{ .iterate = true },
    );
    defer dir.close(ctx.io);

    try scan.treeWalk(ctx.allocator, ctx.io, dir, .{});
}
