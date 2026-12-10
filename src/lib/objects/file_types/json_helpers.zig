const std = @import("std");

pub fn WithExtraOrLiteral(comptime T: type) type {
    return union(enum) {
        extra: WithExtra(T),
        string: []const u8,
        number: i32,
    };
}

pub const NamedController = struct {
    name: []const u8,
    value: []const u8,

    pub fn jsonParse(
        allocator: std.mem.Allocator,
        source: anytype,
        options: std.json.ParseOptions,
    ) !NamedController {
        if (try source.next() != .object_begin) return error.UnexpectedToken;
        const token = try source.nextAlloc(allocator, options.allocate orelse .alloc_if_needed);
        const name = switch (token) {
            .string, .allocated_string => |s| s,
            else => return error.UnexpectedToken,
        };
        const value = try std.json.innerParse([]const u8, allocator, source, options);
        if (try source.next() != .object_end) return error.UnexpectedToken; // enforces single-key
        return .{ .name = name, .value = value };
    }

    pub fn jsonStringify(self: @This(), jws: *std.json.Stringify) !void {
        try jws.beginObject();
        try jws.objectField(self.name);
        try jws.write(self.value);
        try jws.endObject();
    }
};

pub fn WithExtra(comptime T: type) type {
    return struct {
        known: T,
        extra: []RawEntry,

        pub const RawEntry = struct {
            key: []const u8,
            raw_json: []const u8,
        };

        const Self = @This();

        pub fn jsonParse(
            allocator: std.mem.Allocator,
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
