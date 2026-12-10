const std = @import("std");
const WithExtra = @import("json_helpers.zig").WithExtra;

pub const Json = WithExtra(struct {
    @"minecraft:fog_settings": struct {
        description: struct {
            identifier: []const u8,
        },
    },
});

pub const Fog = struct {
    json: std.json.Parsed(Json),

    pub fn fromSlice(allocator: std.mem.Allocator, slice: []const u8) !Fog {
        const parsed = try std.json.parseFromSlice(Json, allocator, slice, .{
            .ignore_unknown_fields = true,
            .allocate = .alloc_always,
        });
        errdefer parsed.deinit();

        return Fog{ .json = parsed };
    }

    pub fn getIdentifierPtrs(self: *Fog, allocator: std.mem.Allocator) ![]*[]const u8 {
        var ptrs: std.ArrayList(*[]const u8) = .empty;

        try ptrs.append(allocator, &self.json.value.known.@"minecraft:fog_settings".description.identifier);

        return ptrs.toOwnedSlice(allocator);
    }
};

test {
    var allocator = std.testing.allocator;

    const slice =
        \\{
        \\  "format_version": "1.16.100",
        \\  "minecraft:fog_settings": {
        \\    "description": {
        \\      "identifier": "minecraft:fog_default"
        \\    }
        \\  }
        \\}
    ;

    var file = try Fog.fromSlice(allocator, slice);
    defer file.json.deinit();

    const identifiers = try file.getIdentifierPtrs(allocator);
    defer allocator.free(identifiers);

    std.debug.assert(identifiers.len == 1);
}
