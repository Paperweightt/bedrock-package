const std = @import("std");
const zli = @import("zli");
const Manifest = @import("../lib/json/manifest.zig");
const Package = @import("../lib/json/package.zig").Package;
const Tsconfig = @import("../lib/json/tsconfig.zig").Tsconfig;
const npm = @import("../lib/npm.zig");
const icon = @embedFile("../assets/bundle.png");

const Versions = struct {
    server: []const u8,
    ui: []const u8,
};

pub fn register(init_options: zli.InitOptions) !*zli.Command {
    const cmd = try zli.Command.init(init_options, .{
        .name = "init",
        .description = "Create a standard pack",
    }, init);

    try cmd.addFlag(.{
        .name = "bundler",
        .shortcut = "b",
        .description = "Bundler (tsdown or esbuild)",
        .type = .String,
        .default_value = .{ .String = "tsdown" },
    });

    try cmd.addFlag(.{
        .name = "tsconfig",
        .shortcut = "t",
        .description = "Include a tsconfig",
        .type = .Bool,
        .default_value = .{ .Bool = true },
    });

    try cmd.addFlag(.{
        .name = "name",
        .shortcut = "n",
        .description = "Include a name",
        .type = .String,
        .default_value = .{ .String = "auto" },
    });

    try cmd.addFlag(.{
        .name = "description",
        .shortcut = "t",
        .description = "Include a description",
        .type = .String,
        .default_value = .{ .String = "none" },
    });

    try cmd.addFlag(.{
        .name = "extras",
        .shortcut = "e",
        .description = "Include extras (@mincraft/vanilla-data, @minecraft/math, @paperweightt/bedrock-types)",
        .type = .Bool,
        .default_value = .{ .Bool = false },
    });

    try cmd.addFlag(.{
        .name = "clear",
        .shortcut = "c",
        .description = "Clear target directory",
        .type = .Bool,
        .default_value = .{ .Bool = false },
    });

    return cmd;
}

fn getName(ctx: zli.CommandContext) ![]const u8 {
    const name = ctx.flag("name", []const u8);

    if (std.mem.eql(u8, name, "auto")) {
        const cwd_path = try std.process.currentPathAlloc(ctx.io, ctx.allocator);
        defer ctx.allocator.free(cwd_path);

        return try ctx.allocator.dupe(u8, std.fs.path.basename(cwd_path));
    }

    return try ctx.allocator.dupe(u8, name);
}

fn init(ctx: zli.CommandContext) !void {
    var client: std.http.Client = .{ .allocator = ctx.allocator, .io = ctx.io };
    defer client.deinit();
    const server = try npm.getDistTags(ctx.allocator, &client, "%40minecraft%2Fserver");
    defer server.deinit();
    const ui = try npm.getDistTags(ctx.allocator, &client, "%40minecraft%2Fserver-ui");
    defer ui.deinit();

    const versions = Versions{ .ui = ui.value.latest, .server = server.value.latest };

    if (ctx.flag("clear", bool)) {
        var dir = try std.Io.Dir.cwd().openDir(ctx.io, ".", .{ .iterate = true });
        defer dir.close(ctx.io);

        var it = dir.iterate();
        while (try it.next(ctx.io)) |entry| {
            try dir.deleteTree(ctx.io, entry.name);
        }
    }

    try addBundler(ctx);
    try addTsconfig(ctx);
    try addPacks(ctx, versions);
    try addPackage(ctx, versions);
    try addSrc(ctx);
    try addGitignore(ctx);
}

fn addGitignore(ctx: zli.CommandContext) !void {
    const file = try std.Io.Dir.cwd().createFile(ctx.io, ".gitignore", .{});
    defer file.close(ctx.io);

    try file.writeStreamingAll(ctx.io,
        \\# Compiled output directories
        \\/dist
        \\/packs/bp/scripts/
        \\generated/
        \\
        \\# Dependencies
        \\/node_modules
    );
}

fn addSrc(ctx: zli.CommandContext) !void {
    var dir = try std.Io.Dir.cwd().createDirPathOpen(ctx.io, "src", .{});
    defer dir.close(ctx.io);

    var file = try dir.createFile(ctx.io, "main.ts", .{});
    defer file.close(ctx.io);
}

fn addPackage(ctx: zli.CommandContext, versions: Versions) !void {
    const description = ctx.flag("description", []const u8);
    const bundler = ctx.flag("bundler", []const u8);
    const extras = ctx.flag("extras", bool);
    const name = try getName(ctx);
    defer ctx.allocator.free(name);

    const file = try std.Io.Dir.cwd().createFile(ctx.io, "package.json", .{});
    var package = Package{ .name = name, .description = description };

    try package.devDependencies.map.put(ctx.allocator, "@minecraft/server", versions.server);
    try package.devDependencies.map.put(ctx.allocator, "@minecraft/server-ui", versions.ui);
    try package.devDependencies.map.put(ctx.allocator, "@types/node", "^26.6.5");

    if (extras) {
        try package.devDependencies.map.put(ctx.allocator, "@paperweightt/bedrock-types", "^0.1.0");

        try package.dependencies.map.put(ctx.allocator, "@minecraft/math", "^2.2.11");
        try package.dependencies.map.put(ctx.allocator, "@minecraft/vanilla-data", "^1.21.90");
    }

    if (std.mem.eql(u8, bundler, "tsdown")) {
        try package.devDependencies.map.put(ctx.allocator, "tsdown", "^0.23.2");
    } else if (std.mem.eql(u8, bundler, "esbuild")) {
        try package.devDependencies.map.put(ctx.allocator, "esbuild", "^0.25.5");
    }

    const out = try std.json.Stringify.valueAlloc(ctx.allocator, package, .{ .whitespace = .indent_2 });

    try file.writeStreamingAll(ctx.io, out);
}

fn addPacks(ctx: zli.CommandContext, versions: Versions) !void {
    const packs = try std.Io.Dir.cwd().createDirPathOpen(ctx.io, "packs", .{});
    defer packs.close(ctx.io);

    const resource = try packs.createDirPathOpen(ctx.io, "rp", .{});
    defer resource.close(ctx.io);

    const behavior = try packs.createDirPathOpen(ctx.io, "bp", .{});
    defer behavior.close(ctx.io);

    const behavior_icon = try behavior.createFile(ctx.io, "icon.png", .{});
    defer behavior_icon.close(ctx.io);
    try behavior_icon.writeStreamingAll(ctx.io, icon);

    const resource_icon = try resource.createFile(ctx.io, "icon.png", .{});
    defer resource_icon.close(ctx.io);
    try resource_icon.writeStreamingAll(ctx.io, icon);

    const resource_manifest = try resource.createFile(ctx.io, "manifest.json", .{});
    defer resource_manifest.close(ctx.io);

    const behavior_manifest = try behavior.createFile(ctx.io, "manifest.json", .{});
    defer behavior_manifest.close(ctx.io);

    const description = ctx.flag("description", []const u8);
    const name = try getName(ctx);
    defer ctx.allocator.free(name);

    const manifests = try getManifests(ctx.allocator, ctx.io, description, name, versions);
    defer ctx.allocator.free(manifests.bp);
    defer ctx.allocator.free(manifests.rp);

    try behavior_manifest.writeStreamingAll(ctx.io, manifests.bp);
    try resource_manifest.writeStreamingAll(ctx.io, manifests.rp);
}

const Manifests = struct {
    bp: []const u8,
    rp: []const u8,
};

fn getManifests(
    allocator: std.mem.Allocator,
    io: std.Io,
    description: []const u8,
    name: []const u8,
    versions: Versions,
) !Manifests {
    const bp_uuid = generateUuidV4(io);
    const rp_uuid = generateUuidV4(io);

    const bp = try std.json.Stringify.valueAlloc(allocator, Manifest.Behavior{
        .header = .{
            .name = name,
            .description = description,
            .uuid = .{ .bytes = bp_uuid },
        },
        .modules = &.{
            .{ .uuid = .{ .bytes = generateUuidV4(io) } },
        },
        .dependencies = &.{
            .{ .module = .{ .module_name = "@minecraft/server", .version = versions.server } },
            .{ .module = .{ .module_name = "@minecraft/server-ui", .version = versions.ui } },
            .{ .header = .{ .uuid = .{ .bytes = rp_uuid } } },
        },
    }, .{ .whitespace = .indent_2 });

    const rp = try std.json.Stringify.valueAlloc(allocator, Manifest.Resource{
        .header = .{
            .name = name,
            .description = description,
            .uuid = .{ .bytes = rp_uuid },
        },
        .modules = &.{
            .{ .uuid = .{ .bytes = generateUuidV4(io) } },
        },
        .dependencies = &.{
            .{ .uuid = .{ .bytes = bp_uuid } },
        },
    }, .{ .whitespace = .indent_2 });

    return .{ .bp = bp, .rp = rp };
}

fn addTsconfig(ctx: zli.CommandContext) !void {
    const add = ctx.flag("tsconfig", bool);

    if (add) {
        const bundler = ctx.flag("bundler", []const u8);
        var exclude: std.ArrayList([]const u8) = .empty;
        var tsconfig = Tsconfig{ .compilerOptions = .{} };
        const file = try std.Io.Dir.cwd().createFile(ctx.io, "tsconfig.json", .{});
        defer file.close(ctx.io);

        try exclude.append(ctx.allocator, "node_modules");
        try exclude.append(ctx.allocator, "packs/bp/scripts");

        if (std.mem.eql(u8, bundler, "tsdown")) {
            try exclude.append(ctx.allocator, "tsdown.config.ts");
        } else if (std.mem.eql(u8, bundler, "esbuild")) {
            try exclude.append(ctx.allocator, "esbuild.mjs");
        }

        tsconfig.exclude = exclude.items;

        const json = try std.json.Stringify.valueAlloc(ctx.allocator, tsconfig, .{ .whitespace = .indent_2 });
        defer ctx.allocator.free(json);

        try file.writeStreamingAll(ctx.io, json);
    }
}

fn addBundler(ctx: zli.CommandContext) !void {
    const bundler = ctx.flag("bundler", []const u8);

    if (std.mem.eql(u8, bundler, "tsdown")) {
        const file = try std.Io.Dir.cwd().createFile(ctx.io, "tsdown.config.ts", .{});
        defer file.close(ctx.io);

        try file.writeStreamingAll(ctx.io,
            \\import { readFileSync } from "node:fs";
            \\import { resolve } from "node:path";
            \\import { defineConfig } from "tsdown";
            \\
            \\const pkgPath = resolve(process.cwd(), "package.json");
            \\const pkg = JSON.parse(readFileSync(pkgPath, "utf-8"));
            \\const allDependencies = Object.keys(pkg.dependencies || {});
            \\const devDependencies = Object.keys(pkg.devDependencies || {});
            \\
            \\export default defineConfig({
            \\    entry: ["src/main.ts"],
            \\    outDir: "./packs/bp/scripts",
            \\    format: ["esm"],
            \\    sourcemap: false,
            \\    deps: {
            \\        neverBundle: devDependencies,
            \\        alwaysBundle: allDependencies,
            \\    },
            \\    outputOptions: {
            \\        comments: false,
            \\        entryFileNames: "[name].js",
            \\    },
            \\});
        );
    } else if (std.mem.eql(u8, bundler, "esbuild")) {
        const file = try std.Io.Dir.cwd().createFile(ctx.io, "esbuild.mjs", .{});
        defer file.close(ctx.io);

        try file.writeStreamingAll(ctx.io,
            \\import * as esbuild from 'esbuild';
            \\
            \\const args = process.argv.slice(2);
            \\const watch = args.includes('--watch');
            \\
            \\const config = {
            \\    entryPoints: ['src/main.ts'],
            \\    outfile: 'packs/bp/scripts/main.js',
            \\    bundle: true,
            \\    minify: true,
            \\    platform: 'node',
            \\    treeShaking: true,
            \\    format: 'esm',
            \\    sourcemap: false,
            \\    logLevel: 'info',
            \\    external: ['@minecraft/server', '@minecraft/server-ui'],
            \\};
            \\
            \\async function build() {
            \\    if (watch) {
            \\        const ctx = await esbuild.context(config);
            \\        await ctx.watch();
            \\        console.log('Watching for changes...');
            \\    } else {
            \\        await esbuild.build(config);
            \\        console.log('Build complete!');
            \\    }
            \\}
            \\
            \\build().catch(() => process.exit(1));
        );
    }
}

pub fn generateUuidV4(io: std.Io) [36]u8 {
    var bytes: [16]u8 = undefined;
    io.random(&bytes);

    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    var buf: [36]u8 = undefined;
    _ = std.fmt.bufPrint(&buf, "{x:0>2}{x:0>2}{x:0>2}{x:0>2}-{x:0>2}{x:0>2}-{x:0>2}{x:0>2}-{x:0>2}{x:0>2}-{x:0>2}{x:0>2}{x:0>2}{x:0>2}{x:0>2}{x:0>2}", .{
        bytes[0],  bytes[1],  bytes[2],  bytes[3],
        bytes[4],  bytes[5],  bytes[6],  bytes[7],
        bytes[8],  bytes[9],  bytes[10], bytes[11],
        bytes[12], bytes[13], bytes[14], bytes[15],
    }) catch unreachable;

    return buf;
}
