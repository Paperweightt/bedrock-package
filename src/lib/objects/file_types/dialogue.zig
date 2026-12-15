const std = @import("std");
const WithExtra = @import("json_helpers.zig").WithExtra;

pub const Json = WithExtra(struct {
    @"minecraft:npc_dialogue": struct {
        scenes: []WithExtra(struct {
            scene_tag: []const u8,
        }),
    },
});

pub const Dialogue = struct {
    json: std.json.Parsed(Json),

    pub fn fromSlice(allocator: std.mem.Allocator, slice: []const u8) !Dialogue {
        const parsed = try std.json.parseFromSlice(Json, allocator, slice, .{
            .ignore_unknown_fields = true,
            .allocate = .alloc_always,
        });
        errdefer parsed.deinit();

        return Dialogue{ .json = parsed };
    }

    pub fn getIdentifierPtrs(self: *Dialogue, allocator: std.mem.Allocator) ![]*[]const u8 {
        var ptrs: std.ArrayList(*[]const u8) = .empty;

        for (self.json.value.known.@"minecraft:npc_dialogue".scenes) |*entry| {
            try ptrs.append(allocator, &entry.known.scene_tag);
        }

        return ptrs.toOwnedSlice(allocator);
    }
};

test {
    var allocator = std.testing.allocator;

    const slice =
        \\{
        \\  "format_version": "1.17",
        \\  "minecraft:npc_dialogue": {
        \\    "scenes": [
        \\      {
        \\        "scene_tag": "wiki:main_teleport_menu",
        \\        "npc_name": "Teleport",
        \\        "text": "Where would you like to teleport?",
        \\        "buttons": []
        \\      },
        \\      {
        \\        "scene_tag": "wiki:districts_teleport_menu",
        \\        "npc_name": "District Teleport",
        \\        "text": "What district would you like to teleport to?",
        \\        "buttons": []
        \\      }
        \\    ]
        \\  }
        \\}
    ;

    var file = try Dialogue.fromSlice(allocator, slice);
    defer file.json.deinit();

    const identifiers = try file.getIdentifierPtrs(allocator);
    defer allocator.free(identifiers);

    std.debug.assert(identifiers.len == 2);
}
