const std = @import("std");
const WithExtra = @import("json_helpers.zig").WithExtra;

// TODO: verify minecraft:geometry
//
// FIX: implement block components
// minecraft:placement_filter (component) │ conditions[].block_filter │ block references (namespace:block or {name: …})
// minecraft:placement_direction(trait)   │ blocks_to_corner_with     │ block references

pub const Json = WithExtra(struct {
    @"minecraft:block": WithExtra(struct {
        description: WithExtra(struct {
            identifier: []const u8,
        }),
        components: WithExtra(struct {
            @"minecraft:geometry": ?[]const u8 = null,
        }),
    }),
});

pub const BlockBehavior = struct {
    json: std.json.Parsed(Json),

    pub fn fromSlice(allocator: std.mem.Allocator, slice: []const u8) !BlockBehavior {
        const parsed = try std.json.parseFromSlice(
            Json,
            allocator,
            slice,
            .{
                .ignore_unknown_fields = true,
                .allocate = .alloc_always,
            },
        );
        errdefer parsed.deinit();

        return BlockBehavior{ .json = parsed };
    }

    pub fn getIdentifierPtrs(self: *BlockBehavior, allocator: std.mem.Allocator) ![]*[]const u8 {
        var ptrs: std.ArrayList(*[]const u8) = .empty;

        try ptrs.append(allocator, &self.json.value.known.@"minecraft:block".known.description.known.identifier);

        if (self.json.value.known.@"minecraft:block".known.components.known.@"minecraft:geometry") |*ptr| {
            try ptrs.append(allocator, ptr);
        }

        for (self.json.value.known.@"minecraft:block".known.components.extra) |*entry| {
            if (std.mem.startsWith(u8, entry.key, "minecraft:") != true) {
                try ptrs.append(allocator, &entry.key);
            }
        }

        return try ptrs.toOwnedSlice(allocator);
    }
};

test {
    var allocator = std.testing.allocator;

    const slice =
        \\{ 
        \\  "format_version": "1.21.80", 
        \\  "minecraft:block": {
        \\    "description": {
        \\      "identifier": "demo:die"
        \\    },
        \\    "components": {
        \\      "minecraft:normal": "minecraft:geometry.full_block",
        \\      "minecraft:geometry": "minecraft:geometry.full_block",
        \\      "custom:component": {}
        \\    }
        \\  }
        \\}
    ;

    var block = try BlockBehavior.fromSlice(allocator, slice);
    defer block.json.deinit();

    const identifiers = try block.getIdentifierPtrs(allocator);
    defer allocator.free(identifiers);

    std.debug.assert(identifiers.len == 3);
}

// test {
//     const File = @import("json.zig").Json;
//     const allocator = std.testing.allocator;
//
//     const slice =
//         \\{
//         \\  "format_version": "1.21.80",
//         \\  "minecraft:block": {
//         \\    "description": {
//         \\      "identifier": "demo:die"
//         \\    },
//         \\    "components": {
//         \\      "minecraft:normal": "minecraft:geometry.full_block",
//         \\      "minecraft:geometry": "custom:geometry.full_block",
//         \\      "custom:component": {}
//         \\    }
//         \\  }
//         \\}
//     ;
//
//     var file: File = .{ .block_behavior = try BlockBehavior.fromSlice(allocator, slice) };
//
//     defer file.deinit();
//
//     try file.setNamespace(allocator, "testtest", .{ .inline_old = true });
//
//     const outt = try file.stringify(allocator, .{ .whitespace = .indent_2 });
//     defer allocator.free(outt);
//
//     std.debug.print("{s}", .{outt});
// }
