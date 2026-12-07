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
        defer allocator.free(ptrs);

        for (ptrs) |ptr| {
            const namespace_len = std.mem.findScalar(u8, ptr.*, ':') orelse continue;
            const old_namespace = ptr.*[0..namespace_len];

            if (std.mem.eql(u8, old_namespace, "minecraft")) continue;

            const type_id = ptr.*[namespace_len + 1 ..];
            const arena = self.getArena().allocator();

            if (options.inline_old) {
                ptr.* = try std.mem.concat(arena, u8, &.{ namespace, ":", old_namespace, "__", type_id });
            } else {
                ptr.* = try std.mem.concat(arena, u8, &.{ namespace, ":", type_id });
            }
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

    // const expected_out =
    //     \\{
    //     \\  "format_version": "1.10.0",
    //     \\  "minecraft:attachable": {
    //     \\    "description": {
    //     \\      "identifier": "test:custom__bow",
    //     \\      "materials": {
    //     \\        "default": "entity_alphatest",
    //     \\        "enchanted": "entity_alphatest_glint"
    //     \\      },
    //     \\      "textures": {
    //     \\        "default": "textures/items/bow_standby",
    //     \\        "bow_pulling_0": "textures/items/bow_pulling_0",
    //     \\        "bow_pulling_1": "textures/items/bow_pulling_1",
    //     \\        "bow_pulling_2": "textures/items/bow_pulling_2",
    //     \\        "enchanted": "textures/misc/enchanted_item_glint"
    //     \\      },
    //     \\      "geometry": {
    //     \\        "default": "geometry.bow_standby",
    //     \\        "bow_pulling_0": "geometry.test.bow_pulling_0",
    //     \\        "bow_pulling_1": "geometry.test.bow_pulling_1",
    //     \\        "bow_pulling_2": "geometry.test.bow_pulling_2"
    //     \\      },
    //     \\      "animations": {
    //     \\        "wield": "animation.test.bow.wield",
    //     \\        "wield_first_person_pull": "animation.bow.test.wield_first_person_pull"
    //     \\      },
    //     \\      "scripts": {
    //     \\        "pre_animation": [
    //     \\          "variable.charge_amount = math.clamp((query.main_hand_item_max_duration - (query.main_hand_item_use_duration - query.frame_alpha + 1.0)) / 10.0, 0.0, 1.0f);"
    //     \\        ],
    //     \\        "animate": [
    //     \\          "wield",
    //     \\          {
    //     \\            "wield_first_person_pull": "query.main_hand_item_use_duration > 0.0f && c.is_first_person"
    //     \\          }
    //     \\        ]
    //     \\      },
    //     \\      "render_controllers": [ "controller.render.test.bow" ]
    //     \\    }
    //     \\  }
    //     \\}
    // ;

    var attachable: Json = .{ .attachable = try Attachable.fromSlice(allocator, slice) };
    defer attachable.deinit();

    try attachable.setNamespace(allocator, "test", .{ .inline_old = true });

    const out = try attachable.stringify(allocator, .{
        .whitespace = .indent_2,
    });
    defer allocator.free(out);

    // std.debug.assert(std.mem.eql(u8, out, expected_out));

    std.debug.print("{s}", .{out});
}
