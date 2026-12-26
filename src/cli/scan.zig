const std = @import("std");
const zli = @import("zli");
const Package = @import("../lib/json/package.zig").Package;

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
    const path = ctx.getArg("path") orelse ".";

    const dir = try std.Io.Dir.cwd().openDir(
        ctx.io,
        path,
        .{ .iterate = true },
    );
    defer dir.close(ctx.io);

    const package = Package.fromDir(ctx.allocator, ctx.io, dir) catch |err| {
        std.log.err("Issue finding package {}\n", .{err});
        return;
    };
    defer package.deinit();

    const node_modules_dir = dir.openDir(ctx.io, "node_modules", .{}) catch {
        return error.NoNodeModulesFound;
    };
    defer node_modules_dir.close(ctx.io);

    const dependencies = try Package.getAllDependencies(
        ctx.allocator,
        ctx.io,
        package.value,
        node_modules_dir,
    );
    var it = dependencies.keyIterator();

    while (it.next()) |dependency| {
        std.debug.print("{s}\n", .{dependency.*});
    }
}
