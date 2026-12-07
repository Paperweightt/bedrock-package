const std = @import("std");
const WithExtra = @import("json.zig").WithExtra;

pub const Json = WithExtra(struct {
    format_version: []const u8,
    @"minecraft:attachable": WithExtra(struct {
        description: WithExtra(struct {
            identifier: []const u8,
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

        try ptrs.append(allocator, &self.json.value.known.@"minecraft:attachable".known.description.known.identifier);

        return try ptrs.toOwnedSlice(allocator);
    }
};
