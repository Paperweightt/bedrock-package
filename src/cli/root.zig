const std = @import("std");
const zli = @import("zli");

const init = @import("init.zig");
const version = @import("version.zig");
const scan = @import("scan.zig");
const build_cmd = @import("build_cmd.zig");
const clear = @import("clear.zig");

pub fn build(init_options: zli.InitOptions) !*zli.Command {
    const root = try zli.Command.init(init_options, .{
        .name = "bpkg",
        .description = "Toolkit for furthering MCBE development",
        .version = .{ .major = 0, .minor = 0, .patch = 1, .pre = null, .build = null },
    }, showHelp);

    try root.addCommands(&.{
        try version.register(init_options),
        try scan.register(init_options),
        try init.register(init_options),
        try build_cmd.register(init_options),
        try clear.register(init_options),
    });

    return root;
}

fn showHelp(ctx: zli.CommandContext) !void {
    try ctx.command.printHelp();
}
