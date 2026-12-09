const std = @import("std");
const WithExtra = @import("json_helpers.zig").WithExtra;

pub const Json = WithExtra(struct {
    render_controllers: std.json.ArrayHashMap(WithExtra(struct {})),
});

pub const RenderController = struct {
    json: std.json.Parsed(Json),

    pub fn fromSlice(allocator: std.mem.Allocator, slice: []const u8) !RenderController {
        const parsed = try std.json.parseFromSlice(Json, allocator, slice, .{
            .ignore_unknown_fields = true,
            .allocate = .alloc_always,
        });
        errdefer parsed.deinit();

        return RenderController{ .json = parsed };
    }

    pub fn getIdentifierPtrs(self: *RenderController, allocator: std.mem.Allocator) ![]*[]const u8 {
        var ptrs: std.ArrayList(*[]const u8) = .empty;
        var it = self.json.value.known.render_controllers.map.iterator();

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
        \\    "format_version": "1.8.0",
        \\    "render_controllers": {
        \\        "controller.render.else": {
        \\            "geometry": "Geometry.default",
        \\            "materials": [
        \\                {
        \\                    "*": "Material.default"
        \\                }
        \\            ],
        \\            "textures": ["Texture.default"]
        \\        },
        \\        "controller.render.cow": {
        \\            "geometry": "Geometry.default",
        \\            "materials": [
        \\                {
        \\                    "*": "Material.default"
        \\                }
        \\            ],
        \\            "textures": ["Texture.default"]
        \\        }
        \\    }
        \\}
    ;

    var file = try RenderController.fromSlice(allocator, slice);
    defer file.json.deinit();

    const identifiers = try file.getIdentifierPtrs(allocator);
    defer allocator.free(identifiers);

    std.debug.assert(identifiers.len == 2);
}
