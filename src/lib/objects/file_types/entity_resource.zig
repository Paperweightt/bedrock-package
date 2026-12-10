const std = @import("std");
const WithExtra = @import("json_helpers.zig").WithExtra;
const NamedController = @import("json_helpers.zig").NamedController;

pub const Json = WithExtra(struct {
    @"minecraft:client_entity": WithExtra(struct {
        description: WithExtra(struct {
            identifier: []const u8,
            geometry: std.json.ArrayHashMap([]const u8) = .{},
            animations: std.json.ArrayHashMap([]const u8) = .{},
            animation_controllers: []NamedController = &.{},
            render_controllers: [][]const u8 = &.{},
        }),
    }),
});

pub const EntityResource = struct {
    json: std.json.Parsed(Json),

    pub fn fromSlice(allocator: std.mem.Allocator, slice: []const u8) !EntityResource {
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

        return EntityResource{ .json = parsed };
    }

    pub fn getIdentifierPtrs(self: *EntityResource, allocator: std.mem.Allocator) ![]*[]const u8 {
        var ptrs: std.ArrayList(*[]const u8) = .empty;
        var geometry_it = self.json.value.known.@"minecraft:client_entity".known.description.known.geometry.map.iterator();
        var animation_it = self.json.value.known.@"minecraft:client_entity".known.description.known.animations.map.iterator();

        try ptrs.append(allocator, &self.json.value.known.@"minecraft:client_entity".known.description.known.identifier);

        while (geometry_it.next()) |entry| {
            try ptrs.append(allocator, entry.value_ptr);
        }

        while (animation_it.next()) |entry| {
            try ptrs.append(allocator, entry.value_ptr);
        }

        for (self.json.value.known.@"minecraft:client_entity".known.description.known.animation_controllers) |*entry| {
            try ptrs.append(allocator, &entry.value);
        }

        for (self.json.value.known.@"minecraft:client_entity".known.description.known.render_controllers) |*entry| {
            try ptrs.append(allocator, entry);
        }

        return try ptrs.toOwnedSlice(allocator);
    }
};

test {
    var allocator = std.testing.allocator;

    const slice =
        \\{
        \\"format_version": "1.8.0",
        \\  "minecraft:client_entity": {
        \\     "description": {
        \\       "identifier": "minecraft:pig",
        \\       "min_engine_version": "1.8.0",
        \\       "materials": { "default": "pig" },
        \\       "textures": {
        \\         "default": "textures/entity/pig/pig",
        \\         "saddled": "textures/entity/pig/pig_saddle"
        \\       },
        \\       "geometry": {
        \\         "default": "geometry.pig.v1.8"
        \\       },
        \\       "animations": {
        \\         "setup": "animation.pig.setup",
        \\         "walk": "animation.quadruped.walk",
        \\         "look_at_target": "animation.common.look_at_target",
        \\         "baby_transform": "animation.pig.baby_transform"
        \\       },
        \\       "animation_controllers": [
        \\         { "setup": "controller.animation.pig.setup" },
        \\         { "move": "controller.animation.pig.move" },
        \\         { "baby": "controller.animation.pig.baby" }
        \\       ],
        \\       "render_controllers": [ "controller.render.pig" ],
        \\       "locators": {
        \\         "lead": { "head": [ 0.0, 14.0, -6.0 ] }
        \\       },
        \\       "spawn_egg": {
        \\         "texture": "spawn_egg",
        \\         "texture_index": 2
        \\       }
        \\     }
        \\   }
        \\}
    ;

    var entity = try EntityResource.fromSlice(allocator, slice);
    defer entity.json.deinit();

    const identifiers = try entity.getIdentifierPtrs(allocator);
    defer allocator.free(identifiers);

    std.debug.assert(identifiers.len == 10);
}
