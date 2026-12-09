const std = @import("std");
const WithExtra = @import("json_helpers.zig").WithExtra;

pub const Json = WithExtra(struct {
    @"minecraft:block_culling_rules": WithExtra(struct {
        description: struct {
            identifier: []const u8,
        },
    }),
});

pub const BlockCulling = struct {
    json: std.json.Parsed(Json),

    pub fn fromSlice(allocator: std.mem.Allocator, slice: []const u8) !BlockCulling {
        const parsed = try std.json.parseFromSlice(Json, allocator, slice, .{
            .ignore_unknown_fields = true,
            .allocate = .alloc_always,
        });
        errdefer parsed.deinit();

        return BlockCulling{ .json = parsed };
    }

    pub fn getIdentifierPtrs(self: *BlockCulling, allocator: std.mem.Allocator) ![]*[]const u8 {
        var ptrs: std.ArrayList(*[]const u8) = .empty;

        try ptrs.append(allocator, &self.json.value.known.@"minecraft:block_culling_rules".known.description.identifier);

        return ptrs.toOwnedSlice(allocator);
    }
};

test {
    var allocator = std.testing.allocator;

    const slice =
        \\{
        \\  "format_version": "1.21.80",
        \\  "minecraft:block_culling_rules": {
        \\    "description": {
        \\      "identifier": "demo:horizontal_glass"
        \\    },
        \\    "rules": []
        \\  }
        \\}
    ;

    var file = try BlockCulling.fromSlice(allocator, slice);
    defer file.json.deinit();

    const identifiers = try file.getIdentifierPtrs(allocator);
    defer allocator.free(identifiers);

    std.debug.assert(identifiers.len == 1);
}
