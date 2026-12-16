const std = @import("std");

const NamespaceOptions = struct { inline_old: bool = false, id: u8 = 0 };

pub const Json = union(enum) {
    attachable: @import("attachable.zig").Attachable,
    animation: @import("animation.zig").Animation,
    animation_controller: @import("animation_controller.zig").AnimationController,
    entity_behavior: @import("entity_behavior.zig").EntityBehavior,
    entity_resource: @import("entity_resource.zig").EntityResource,
    block_behavior: @import("block_behavior.zig").BlockBehavior,
    block_culling: @import("block_culling.zig").BlockCulling,
    dialogue: @import("dialogue.zig").Dialogue,
    fog: @import("fog.zig").Fog,
    model: @import("model.zig").Model,
    particle: @import("particle.zig").Particle,
    render_controller: @import("render_controller.zig").RenderController,

    pub const FileTypes = std.meta.Tag(Json);

    pub fn getIdentifierPtrs(self: *Json, allocator: std.mem.Allocator) ![]*[]const u8 {
        return switch (self.*) {
            inline else => |*impl| try impl.getIdentifierPtrs(allocator),
        };
    }

    pub fn setNamespace(
        self: *Json,
        allocator: std.mem.Allocator,
        namespace: []const u8,
        options: NamespaceOptions,
    ) !void {
        const ptrs = try self.getIdentifierPtrs(allocator);
        defer allocator.free(ptrs);

        const arena = self.getArena().allocator();

        for (ptrs) |ptr| {
            ptr.* = editNamespace(arena, ptr.*, namespace, options) catch continue;
        }
    }

    pub fn fromSlice(allocator: std.mem.Allocator, file_type: Json.FileTypes, slice: []const u8) !Json {
        return switch (file_type) {
            inline else => |tag| {
                const field_name = @tagName(tag);
                const FieldType = @FieldType(Json, field_name);
                return @unionInit(Json, field_name, try FieldType.fromSlice(allocator, slice));
            },
        };
    }

    pub fn fromFile(allocator: std.mem.Allocator, io: std.Io, file_type: Json.FileTypes, file: std.Io.File) !Json {
        const len = try file.length(io);
        const size = std.math.cast(usize, len) orelse return error.FileTooBig;

        const contents = try allocator.alloc(u8, size);
        defer allocator.free(contents);

        _ = try file.readPositionalAll(io, contents, 0);

        return fromSlice(allocator, file_type, contents);
    }

    pub fn stringify(self: Json, allocator: std.mem.Allocator, options: std.json.Stringify.Options) ![]const u8 {
        return switch (self) {
            inline else => |impl| try std.json.Stringify.valueAlloc(allocator, impl.json.value, options),
        };
    }

    pub fn getArena(self: *Json) *std.heap.ArenaAllocator {
        return switch (self.*) {
            inline else => |*impl| impl.json.arena,
        };
    }

    pub fn deinit(self: Json) void {
        return switch (self) {
            inline else => |impl| impl.json.deinit(),
        };
    }
};

// FIX: filter against every vanilla render_controller, animation_controller, animation, geometry
// TODO: add index option functionality for duplicate namespace edge case
fn editNamespace(allocator: std.mem.Allocator, identifier: []const u8, namespace: []const u8, options: NamespaceOptions) ![]const u8 {
    if (std.mem.findScalar(u8, identifier, ':')) |len| {
        const old_namespace = identifier[0..len];

        if (std.mem.eql(u8, old_namespace, "minecraft")) return error.MinecraftNamespace;

        const type_id = identifier[len + 1 ..];

        if (options.inline_old) {
            return try std.mem.concat(allocator, u8, &.{ namespace, ":", old_namespace, "__", type_id });
        } else {
            return try std.mem.concat(allocator, u8, &.{ namespace, ":", type_id });
        }
    } else if (std.mem.startsWith(u8, identifier, "controller.animation.")) {
        return try std.mem.concat(allocator, u8, &.{ "controller.animation.", namespace, identifier[20..] });
    } else if (std.mem.startsWith(u8, identifier, "controller.render.")) {
        return try std.mem.concat(allocator, u8, &.{ "controller.render.", namespace, identifier[17..] });
    } else if (std.mem.startsWith(u8, identifier, "geometry.")) {
        return try std.mem.concat(allocator, u8, &.{ "geometry.", namespace, identifier[8..] });
    } else if (std.mem.startsWith(u8, identifier, "animation.")) {
        return try std.mem.concat(allocator, u8, &.{ "animation.", namespace, identifier[9..] });
    }

    return error.InvalidNamespace;
}

test {
    var allocator = std.testing.allocator;

    const animation = try editNamespace(allocator, "animation.duck", "test", .{});
    defer allocator.free(animation);
    std.debug.assert(std.mem.eql(u8, animation, "animation.test.duck"));

    const geometry = try editNamespace(allocator, "geometry.duck", "test", .{});
    defer allocator.free(geometry);
    std.debug.assert(std.mem.eql(u8, geometry, "geometry.test.duck"));

    const animation_controller = try editNamespace(allocator, "controller.animation.duck", "test", .{});
    defer allocator.free(animation_controller);
    std.debug.assert(std.mem.eql(u8, animation_controller, "controller.animation.test.duck"));

    const render_controller = try editNamespace(allocator, "controller.render.duck", "test", .{});
    defer allocator.free(render_controller);
    std.debug.assert(std.mem.eql(u8, render_controller, "controller.render.test.duck"));

    const identifier = try editNamespace(allocator, "old:duck", "test", .{});
    defer allocator.free(identifier);
    std.debug.assert(std.mem.eql(u8, identifier, "test:duck"));

    const identifier_preserved = try editNamespace(allocator, "old:duck", "test", .{ .inline_old = true });
    defer allocator.free(identifier_preserved);
    std.debug.assert(std.mem.eql(u8, identifier_preserved, "test:old__duck"));
}
