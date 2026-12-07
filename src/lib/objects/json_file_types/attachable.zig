const std = @import("std");
const WithExtra = @import("json.zig").WithExtra;

pub const Json = WithExtra(struct {
    format_version: []const u8,
    @"minecraft:attachable": WithExtra(struct {
        description: WithExtra(struct {
            identifier: []const u8,
            geometry: std.json.ArrayHashMap([]const u8) = .{},
            animations: std.json.ArrayHashMap([]const u8) = .{},
            animation_controllers: std.json.ArrayHashMap([]const u8) = .{},
            render_controllers: [][]const u8 = &.{},
        }),
    }),
});

pub const Attachable = struct {
    json: std.json.Parsed(Json),

    pub fn fromSlice(allocator: std.mem.Allocator, slice: []const u8) !Attachable {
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

        return Attachable{ .json = parsed };
    }

    pub fn getIdentifierPtrs(self: *Attachable, allocator: std.mem.Allocator) ![]*[]const u8 {
        var ptrs: std.ArrayList(*[]const u8) = .empty;
        var geometry_it = self.json.value.known.@"minecraft:attachable".known.description.known.geometry.map.iterator();
        var animation_it = self.json.value.known.@"minecraft:attachable".known.description.known.animations.map.iterator();
        // var animation_controller_it = self.json.value.known.@"minecraft:attachable".known.description.known.animation_controller.map.iterator();

        try ptrs.append(allocator, &self.json.value.known.@"minecraft:attachable".known.description.known.identifier);

        while (geometry_it.next()) |entry| {
            try ptrs.append(allocator, entry.value_ptr);
        }

        while (animation_it.next()) |entry| {
            try ptrs.append(allocator, entry.value_ptr);
        }
        // while (animation_controller_it.next()) |entry| {
        //     try ptrs.append(allocator, entry.value_ptr);
        // }

        for (self.json.value.known.@"minecraft:attachable".known.description.known.render_controllers) |*entry| {
            try ptrs.append(allocator, entry);
        }

        return try ptrs.toOwnedSlice(allocator);
    }
};

test {
    var allocator = std.testing.allocator;

    const slice =
        \\{
        \\  "format_version": "1.10.0",
        \\  "minecraft:attachable": {
        \\    "description": {
        \\      "identifier": "custom:bow",
        \\      "materials": {
        \\        "default": "entity_alphatest",
        \\        "enchanted": "entity_alphatest_glint"
        \\      },
        \\      "textures": {
        \\        "default": "textures/items/bow_standby",
        \\        "bow_pulling_0": "textures/items/bow_pulling_0",
        \\        "bow_pulling_1": "textures/items/bow_pulling_1",
        \\        "bow_pulling_2": "textures/items/bow_pulling_2",
        \\        "enchanted": "textures/misc/enchanted_item_glint"
        \\      },
        \\      "geometry": {
        \\        "default": "geometry.bow_standby",
        \\        "bow_pulling_0": "geometry.bow_pulling_0",
        \\        "bow_pulling_1": "geometry.bow_pulling_1",
        \\        "bow_pulling_2": "geometry.bow_pulling_2"
        \\      },
        \\      "animations": {
        \\        "wield": "animation.bow.wield",
        \\        "wield_first_person_pull": "animation.bow.wield_first_person_pull"
        \\      },
        \\      "scripts": {
        \\        "pre_animation": [
        \\          "variable.charge_amount = math.clamp((query.main_hand_item_max_duration - (query.main_hand_item_use_duration - query.frame_alpha + 1.0)) / 10.0, 0.0, 1.0f);"
        \\        ],
        \\        "animate": [
        \\          "wield",
        \\          {
        \\            "wield_first_person_pull": "query.main_hand_item_use_duration > 0.0f && c.is_first_person"
        \\          }
        \\        ]
        \\      },
        \\      "render_controllers": [ "controller.render.bow" ]
        \\    }
        \\  }
        \\}
    ;

    var attachable = try Attachable.fromSlice(allocator, slice);
    defer attachable.json.deinit();

    const identifiers = try attachable.getIdentifierPtrs(allocator);
    defer allocator.free(identifiers);

    std.debug.assert(identifiers.len == 8);
}
