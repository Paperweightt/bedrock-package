const std = @import("std");
const WithExtra = @import("json_helpers.zig").WithExtra;

pub const Json = WithExtra(struct {
    animation_controllers: std.json.ArrayHashMap(WithExtra(struct {})),
});

pub const AnimationController = struct {
    json: std.json.Parsed(Json),

    pub fn fromSlice(allocator: std.mem.Allocator, slice: []const u8) !AnimationController {
        const parsed = try std.json.parseFromSlice(Json, allocator, slice, .{
            .ignore_unknown_fields = true,
            .allocate = .alloc_always,
        });
        errdefer parsed.deinit();

        return AnimationController{ .json = parsed };
    }

    pub fn getIdentifierPtrs(self: *AnimationController, allocator: std.mem.Allocator) ![]*[]const u8 {
        var it = self.json.value.known.animation_controllers.map.iterator();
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
        \\  "format_version": "1.17.30",
        \\  "animation_controllers": {
        \\    "controller.animation.my_mob.move": {
        \\      "initial_state": "moving",
        \\      "states": {
        \\        "moving": {
        \\          "animations": [
        \\            "wag_tail",
        \\            "wiggle_ears",
        \\            { "walk": "query.modified_move_speed" }
        \\          ],
        \\          "transitions": [
        \\            { "grazing": "query.is_grazing" }
        \\          ]
        \\        },
        \\        "grazing": {
        \\          "animations": [ "grazing" ],
        \\          "transitions": [
        \\            { "moving": "query.all_animations_finished" }
        \\          ]
        \\        }
        \\      }
        \\    }
        \\  }
        \\}
    ;

    var animation = try AnimationController.fromSlice(allocator, slice);
    defer animation.json.deinit();

    const identifiers = try animation.getIdentifierPtrs(allocator);
    defer allocator.free(identifiers);

    std.debug.assert(identifiers.len == 1);
}
