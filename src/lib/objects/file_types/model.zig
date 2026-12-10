const std = @import("std");
const WithExtra = @import("json_helpers.zig").WithExtra;

pub const Json = WithExtra(struct {
    @"minecraft:geometry": []WithExtra(struct {
        description: struct {
            identifier: []const u8,
        },
    }) = &.{},
});

pub const Model = struct {
    json: std.json.Parsed(Json),

    pub fn fromSlice(allocator: std.mem.Allocator, slice: []const u8) !Model {
        const parsed = try std.json.parseFromSlice(Json, allocator, slice, .{
            .ignore_unknown_fields = true,
            .allocate = .alloc_always,
        });
        errdefer parsed.deinit();

        return Model{ .json = parsed };
    }

    pub fn getIdentifierPtrs(self: *Model, allocator: std.mem.Allocator) ![]*[]const u8 {
        var ptrs: std.ArrayList(*[]const u8) = .empty;

        for (self.json.value.known.@"minecraft:geometry") |*entry| {
            try ptrs.append(allocator, &entry.known.description.identifier);
        }

        return ptrs.toOwnedSlice(allocator);
    }
};

test {
    const allocator = std.testing.allocator;

    const slice =
        \\{
        \\  "format_version": "1.26.50",
        \\  "minecraft:geometry": [
        \\    {
        \\      "description": {
        \\        "identifier": "minecraft:geometry.straw_bed_foot"
        \\      }
        \\    }
        \\  ]
        \\}
    ;

    var file = try Model.fromSlice(allocator, slice);
    defer file.json.deinit();

    const identifiers = try file.getIdentifierPtrs(allocator);
    defer allocator.free(identifiers);

    std.debug.assert(std.mem.eql(u8, identifiers[0].*, "minecraft:geometry.straw_bed_foot"));
}
