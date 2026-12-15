const std = @import("std");
const WithExtra = @import("json_helpers.zig").WithExtra;

pub const EffectType = union(enum) {
    sound_effect: WithExtra(struct { event_name: []const u8 }),
    expression: WithExtra(struct { expression: []const u8 }),
    particle_effect: WithExtra(struct { effect: []const u8 }),
};

pub const Json = WithExtra(struct {
    particle_effect: WithExtra(struct {
        description: WithExtra(struct {
            identifier: []const u8,
        }),
        events: ?std.json.ArrayHashMap(EffectType) = null,
    }),
});

pub const Particle = struct {
    json: std.json.Parsed(Json),

    pub fn fromSlice(allocator: std.mem.Allocator, slice: []const u8) !Particle {
        const parsed = try std.json.parseFromSlice(Json, allocator, slice, .{
            .ignore_unknown_fields = true,
            .allocate = .alloc_always,
        });
        errdefer parsed.deinit();

        return Particle{ .json = parsed };
    }

    pub fn getIdentifierPtrs(self: *Particle, allocator: std.mem.Allocator) ![]*[]const u8 {
        var ptrs: std.ArrayList(*[]const u8) = .empty;

        try ptrs.append(allocator, &self.json.value.known.particle_effect.known.description.known.identifier);

        if (self.json.value.known.particle_effect.known.events) |events| {
            var it = events.map.iterator();

            while (it.next()) |entry| {
                switch (entry.value_ptr.*) {
                    .sound_effect => |*effect| try ptrs.append(allocator, &effect.known.event_name),
                    .particle_effect => |*effect| try ptrs.append(allocator, &effect.known.effect),
                    .expression => {},
                }
            }
        }

        return ptrs.toOwnedSlice(allocator);
    }
};

test {
    var allocator = std.testing.allocator;

    const slice =
        \\{
        \\  "format_version": "1.10.0",
        \\  "particle_effect": {
        \\    "description": {
        \\      "identifier": "minecraft:basic_flame_particle",
        \\      "basic_render_parameters": {
        \\        "material": "particles_alpha",
        \\        "texture": "textures/particle/particles"
        \\      }
        \\    },
        \\    "events": {
        \\      "event": {
        \\        "particle_effect": {
        \\          "effect": "gps:teleport_arrive_pink_spark",
        \\          "type": "emitter"
        \\        }
        \\      }
        \\    },
        \\    "components": {
        \\      "minecraft:emitter_rate_instant": {
        \\        "num_particles": 1
        \\      },
        \\      "minecraft:emitter_lifetime_expression": {
        \\        "activation_expression": 1,
        \\        "expiration_expression": 0
        \\      },
        \\      "minecraft:emitter_shape_sphere": {
        \\        "radius": 0.025,
        \\        "direction": [ 0, 0, 0 ]
        \\      },
        \\      "minecraft:particle_lifetime_expression": {
        \\        "max_lifetime": "Math.random(0.6, 2.0)"
        \\      },
        \\      "minecraft:particle_appearance_billboard": {
        \\        "size": [
        \\          "(0.1 + variable.ParticleRandom1*0.1) - (0.1 * variable.ParticleAge)",
        \\          "(0.1 + variable.ParticleRandom1*0.1) - (0.1 * variable.ParticleAge)"
        \\        ],
        \\        "facing_camera_mode": "lookat_xyz",
        \\        "uv": {
        \\          "texture_width": 128,
        \\          "texture_height": 128,
        \\          "uv": [ 0, 24 ],
        \\          "uv_size": [ 8, 8 ]
        \\        }
        \\      }
        \\    }
        \\  }
        \\}
    ;

    var file = try Particle.fromSlice(allocator, slice);
    defer file.json.deinit();

    const identifiers = try file.getIdentifierPtrs(allocator);
    defer allocator.free(identifiers);

    std.debug.assert(identifiers.len == 2);
}
