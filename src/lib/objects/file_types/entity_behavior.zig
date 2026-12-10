const std = @import("std");
const WithExtra = @import("json_helpers.zig").WithExtra;

// FIX: include referenced component_groups in events

// FIX: implement entity components
// minecraft:ageable            │ feed_items                                               │ item IDs
// minecraft:breedable          │ breed_items                                              │ item IDs
// minecraft:tameable           │ tame_items                                               │ item IDs
// minecraft:trusting           │ trust_items                                              │ item IDs
// minecraft:shareables         │ items[].item                                             │ item IDs
// minecraft:home               │ home_block_list                                          │ block IDs
// minecraft:block_sensor       │ on_break[].block_list                                    │ block IDs
// minecraft:transformation     │ delay.block_types                                        │ block IDs
// minecraft:offspring          │ offspring_pairs keys / property_inheritance keys         │ entity IDs
// minecraft:behavior.eat_block │ eat_and_replace_block_pairs[].{eat_block, replace_block} │ block IDs

pub const Json = WithExtra(struct {
    @"minecraft:entity": WithExtra(struct {
        description: WithExtra(struct {
            identifier: []const u8,
            properties: std.json.ArrayHashMap(WithExtra(struct {})),
        }),
        component_groups: std.json.ArrayHashMap(WithExtra(struct {})) = .{},
    }),
});

pub const EntityBehavior = struct {
    json: std.json.Parsed(Json),

    pub fn fromSlice(allocator: std.mem.Allocator, slice: []const u8) !EntityBehavior {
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

        return EntityBehavior{ .json = parsed };
    }

    pub fn getIdentifierPtrs(self: *EntityBehavior, allocator: std.mem.Allocator) ![]*[]const u8 {
        var properties_it = self.json.value.known.@"minecraft:entity".known.description.known.properties.map.iterator();
        var ptrs: std.ArrayList(*[]const u8) = .empty;

        try ptrs.append(allocator, &self.json.value.known.@"minecraft:entity".known.description.known.identifier);

        while (properties_it.next()) |entry| {
            try ptrs.append(allocator, entry.key_ptr);
        }

        return try ptrs.toOwnedSlice(allocator);
    }
};

test {
    var allocator = std.testing.allocator;

    const slice =
        \\{
        \\  "format_version": "1.26.10",
        \\  "minecraft:entity": {
        \\    "description": {
        \\      "identifier": "minecraft:cow",
        \\      "spawn_category": "creature",
        \\      "is_spawnable": true,
        \\      "is_summonable": true,
        \\      "properties": {
        \\        "minecraft:climate_variant": {
        \\          "type": "enum",
        \\          "values": ["temperate", "warm", "cold"],
        \\          "default": "temperate",
        \\          "client_sync": true
        \\        },
        \\        "minecraft:sound_variant": {
        \\          "type": "enum",
        \\          "values": [ "default", "moody" ],
        \\          "default": "default",
        \\          "client_sync": true
        \\        }
        \\      }
        \\    },
        \\    "component_groups": {
        \\      "minecraft:cow_baby": {
        \\        "minecraft:is_baby": {},
        \\        "minecraft:scale": {
        \\          "value": 0.5
        \\        },
        \\        "minecraft:ageable": {
        \\          "duration": 1200,
        \\          "feed_items": "wheat",
        \\          "pause_growth_items": [ "golden_dandelion" ],
        \\          "reset_growth_items": [ "golden_dandelion" ],
        \\          "grow_up": {
        \\            "event": "minecraft:ageable_grow_up",
        \\            "target": "self"
        \\          }
        \\        },
        \\        "minecraft:rideable": {
        \\          "seat_count": 1,
        \\          "family_types": ["baby_undead"],
        \\          "seats": {
        \\            "position": [0.0, 1.0, 0.0]
        \\          }
        \\        },
        \\        "minecraft:behavior.follow_parent": {
        \\          "priority": 6,
        \\          "speed_multiplier": 1.1
        \\        }
        \\      }
        \\    },
        \\    "components": {
        \\        "minecraft:conditional_bandwidth_optimization": {}
        \\    },
        \\    "events": {
        \\      "minecraft:entity_spawned": {
        \\        "sequence": [
        \\          {
        \\            "randomize": [
        \\              {
        \\                "weight": 95,
        \\                "trigger": "minecraft:spawn_adult"
        \\              },
        \\              {
        \\                "weight": 5,
        \\                "add": {
        \\                  "component_groups": ["minecraft:cow_baby"]
        \\                }
        \\              }
        \\            ]
        \\          },
        \\          {
        \\            "first_valid": [
        \\              {
        \\                "filters": {
        \\                  "test": "has_biome_tag",
        \\                  "value": "spawns_warm_variant_farm_animals"
        \\                },
        \\                "set_property": {
        \\                  "minecraft:climate_variant": "warm"
        \\                }
        \\              },
        \\              {
        \\                "filters": {
        \\                  "test": "has_biome_tag",
        \\                  "value": "spawns_cold_variant_farm_animals"
        \\                },
        \\                "set_property": {
        \\                  "minecraft:climate_variant": "cold"
        \\                }
        \\              }
        \\            ]
        \\          }
        \\        ]
        \\      },
        \\      "minecraft:entity_born": {
        \\        "add": {
        \\          "component_groups": ["minecraft:cow_baby"]
        \\        },
        \\        "trigger": "minecraft:randomize_sound_variant"
        \\      },
        \\      "minecraft:entity_transformed": {
        \\        "remove": {},
        \\        "add": {
        \\          "component_groups": ["minecraft:cow_adult"]
        \\        }
        \\      },
        \\      "minecraft:ageable_grow_up": {
        \\        "remove": {
        \\          "component_groups": ["minecraft:cow_baby"]
        \\        },
        \\        "add": {
        \\          "component_groups": ["minecraft:cow_adult"]
        \\        }
        \\      },
        \\      "minecraft:spawn_adult": {
        \\        "add": {
        \\          "component_groups": ["minecraft:cow_adult"]
        \\        },
        \\        "trigger": "minecraft:randomize_sound_variant"
        \\      },
        \\      "minecraft:randomize_sound_variant": {
        \\        "randomize": [
        \\          {
        \\            "weight": 1,
        \\            "set_property": {
        \\              "minecraft:sound_variant": "default"
        \\            }
        \\          },
        \\          {
        \\            "weight": 1,
        \\            "set_property": {
        \\              "minecraft:sound_variant": "moody"
        \\            }
        \\          }
        \\        ]
        \\      }
        \\    }
        \\  }
        \\}
    ;

    var attachable = try EntityBehavior.fromSlice(allocator, slice);
    defer attachable.json.deinit();

    const identifiers = try attachable.getIdentifierPtrs(allocator);
    defer allocator.free(identifiers);

    std.debug.assert(identifiers.len == 3);
}
