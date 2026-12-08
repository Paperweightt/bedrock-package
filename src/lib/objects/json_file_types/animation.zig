const std = @import("std");
const WithExtra = @import("json_helpers.zig").WithExtra;

pub const Json = WithExtra(struct {
    animations: std.json.ArrayHashMap(WithExtra(struct {})),
});

pub const Animation = struct {
    json: std.json.Parsed(Json),

    pub fn fromSlice(allocator: std.mem.Allocator, slice: []const u8) !Animation {
        const parsed = try std.json.parseFromSlice(Json, allocator, slice, .{
            .ignore_unknown_fields = true,
            .allocate = .alloc_always,
        });
        errdefer parsed.deinit();

        return Animation{ .json = parsed };
    }

    pub fn getIdentifierPtrs(self: *Animation, allocator: std.mem.Allocator) ![]*[]const u8 {
        var it = self.json.value.known.animations.map.iterator();
        var ptrs: std.ArrayList(*[]const u8) = .empty;

        while (it.next()) |entry| {
            try ptrs.append(allocator, entry.key_ptr);
        }

        return ptrs.toOwnedSlice(allocator);
    }
};

test {
    var allocator = std.testing.allocator;

    const slice =
        \\{
        \\  "format_version": "1.8.0",
        \\  "animations": {
        \\    "animation.quadruped.walk": {
        \\      "anim_time_update": "query.modified_distance_moved",
        \\      "loop": true,
        \\      "bones": {
        \\        "leg0": { "rotation": [ "Math.cos(query.anim_time * 38.17) *  80.0", 0.0, 0.0 ] },
        \\        "leg1": { "rotation": [ "Math.cos(query.anim_time * 38.17) * -80.0", 0.0, 0.0 ] },
        \\        "leg2": { "rotation": [ "Math.cos(query.anim_time * 38.17) * -80.0", 0.0, 0.0 ] },
        \\        "leg3": { "rotation": [ "Math.cos(query.anim_time * 38.17) *  80.0", 0.0, 0.0 ] }
        \\      }
        \\    }
        \\  }
        \\}
    ;

    var animation = try Animation.fromSlice(allocator, slice);
    defer animation.json.deinit();

    const identifiers = try animation.getIdentifierPtrs(allocator);
    defer allocator.free(identifiers);

    std.debug.assert(identifiers.len == 1);
}
