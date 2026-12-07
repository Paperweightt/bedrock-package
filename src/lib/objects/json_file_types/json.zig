const std = @import("std");
const Attachable = @import("attachable.zig").Attachable;

const NamespaceOptions = struct { inline_old: bool = false, id: u8 = 0 };

pub const Json = union(enum) {
    attachable: Attachable,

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
        const arena = self.getArena().allocator();
        defer allocator.free(ptrs);

        for (ptrs) |ptr| {
            ptr.* = try editNamespace(arena, ptr.*, namespace, options);
        }
    }

    pub fn stringify(self: Json, allocator: std.mem.Allocator, options: std.json.Stringify.Options) ![]const u8 {
        const value = switch (self) {
            inline else => |impl| impl.json.value,
        };

        return try std.json.Stringify.valueAlloc(allocator, value, options);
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

pub fn WithExtra(comptime T: type) type {
    return struct {
        known: T,
        extra: []const RawEntry,

        pub const RawEntry = struct {
            key: []const u8,
            raw_json: []const u8,
        };

        const Self = @This();

        pub fn jsonParse(
            allocator: std.mem.Allocator,
            /// *std.json.Scanner or *std.json.Reader
            source: *std.json.Scanner,
            options: std.json.ParseOptions,
        ) !Self {
            if (try source.next() != .object_begin) return error.UnexpectedToken;

            const fields = @typeInfo(T).@"struct";
            const fields_len = fields.field_names.len;

            var known: T = undefined;
            var seen: [fields_len]bool = @splat(false);
            var extra_list: std.ArrayList(RawEntry) = .empty;

            while (true) {
                const token = try source.nextAlloc(allocator, options.allocate orelse .alloc_if_needed);
                switch (token) {
                    .object_end => break,
                    .string, .allocated_string => |key| {
                        var matched = false;
                        inline for (0..fields_len) |i| {
                            if (std.mem.eql(u8, key, fields.field_names[i])) {
                                if (seen[i]) return error.DuplicateField;
                                @field(known, fields.field_names[i]) = try std.json.innerParse(
                                    fields.field_types[i],
                                    allocator,
                                    source,
                                    options,
                                );
                                seen[i] = true;
                                matched = true;
                                break;
                            }
                        }
                        if (!matched) {
                            const raw = try captureRawValue(allocator, source);
                            try extra_list.append(allocator, .{ .key = key, .raw_json = raw });
                        }
                    },
                    else => return error.UnexpectedToken,
                }
            }

            inline for (0..fields_len) |i| {
                if (!seen[i]) {
                    if (fields.field_attrs[i].defaultValue(fields.field_types[i])) |default_val| {
                        @field(known, fields.field_names[i]) = default_val;
                    } else {
                        return error.MissingField;
                    }
                }
            }

            return .{
                .known = known,
                .extra = try extra_list.toOwnedSlice(allocator),
            };
        }

        pub fn jsonStringify(self: Self, jws: *std.json.Stringify) !void {
            try jws.beginObject();

            const fields = @typeInfo(T).@"struct";
            const field_len = fields.field_names.len;

            inline for (0..field_len) |i| {
                if (@typeInfo(fields.field_types[i]) == .optional) {
                    const val = @field(self.known, fields.field_names[i]);
                    if (val != null) {
                        try jws.objectField(fields.field_names[i]);
                        try jws.write(val);
                    }
                } else {
                    try jws.objectField(fields.field_names[i]);
                    try jws.write(@field(self.known, fields.field_names[i]));
                }
            }

            for (self.extra) |entry| {
                try jws.objectField(entry.key);
                try jws.print("{s}", .{entry.raw_json});
            }

            try jws.endObject();
        }
    };
}

fn captureRawValue(allocator: std.mem.Allocator, source: *std.json.Scanner) ![]const u8 {
    const start = source.cursor;
    try source.skipValue();

    // `cursor` is right after the key token, so the slice still contains
    // the ':' separator and any surrounding whitespace; trim it off.
    var i = start;
    while (i < source.input.len and std.ascii.isWhitespace(source.input[i])) : (i += 1) {}
    if (i >= source.input.len or source.input[i] != ':') return error.UnexpectedToken;
    i += 1;
    while (i < source.input.len and std.ascii.isWhitespace(source.input[i])) : (i += 1) {}
    return allocator.dupe(u8, source.input[i..source.cursor]);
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
