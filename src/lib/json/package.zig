const std = @import("std");

pub const Package = struct {
    @"$schema": []const u8 = "https://json.schemastore.org/package.json",
    name: []const u8 = "",
    description: []const u8 = "",
    version: []const u8 = "0.1.0",
    type: []const u8 = "module",
    devDependencies: std.json.ArrayHashMap([]const u8) = .{},
    dependencies: std.json.ArrayHashMap([]const u8) = .{},
};
