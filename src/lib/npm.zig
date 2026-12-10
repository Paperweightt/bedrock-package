const std = @import("std");

const DistTags = struct {
    latest: []const u8,
    beta: ?[]const u8 = null,
    rc: ?[]const u8 = null,
};

/// Fallback dist-tags used when the npm registry is unreachable (e.g. offline).
/// Keep in sync with the latest published releases.
const fallback_dist_tags = .{
    .@"%40minecraft%2Fserver" =
    \\{"latest":"2.12.0","beta":"2.14.0-beta.1.27.0-preview.22","rc":"2.13.0-rc.1.27.0-preview.22"}
    ,
    .@"%40minecraft%2Fserver-ui" =
    \\{"latest":"2.4.0","beta":"2.6.0-beta.1.27.0-preview.22","rc":"2.5.0-rc.1.27.0-preview.22"}
    ,
};

fn fetchDistTags(
    allocator: std.mem.Allocator,
    client: *std.http.Client,
    encoded_pkg: []const u8,
) !std.json.Parsed(DistTags) {
    const url = try std.fmt.allocPrint(allocator, "https://registry.npmjs.org/-/package/{s}/dist-tags", .{encoded_pkg});
    defer allocator.free(url);

    var body: std.Io.Writer.Allocating = .init(allocator);
    defer body.deinit();

    const res = try client.fetch(.{
        .location = .{ .url = url },
        .method = .GET,
        .response_writer = &body.writer,
    });

    if (res.status != .ok) return error.NpmRegistryRequestFailed;

    return parseDistTags(allocator, body.written());
}

pub fn getDistTags(
    allocator: std.mem.Allocator,
    client: *std.http.Client,
    encoded_pkg: []const u8,
) !std.json.Parsed(DistTags) {
    return fetchDistTags(allocator, client, encoded_pkg) catch |err| switch (err) {
        error.NpmRegistryRequestFailed => err,
        else => blk: {
            std.log.warn("npm registry unreachable ({s}); using fallback dist-tags for {s}", .{
                @errorName(err),
                encoded_pkg,
            });
            break :blk fallbackDistTags(allocator, encoded_pkg);
        },
    };
}

fn fallbackDistTags(allocator: std.mem.Allocator, encoded_pkg: []const u8) !std.json.Parsed(DistTags) {
    const info = @typeInfo(@TypeOf(fallback_dist_tags)).@"struct";
    inline for (info.field_names) |name| {
        if (std.mem.eql(u8, name, encoded_pkg)) {
            return parseDistTags(allocator, @field(fallback_dist_tags, name));
        }
    }
    return error.UnknownPackage;
}

fn parseDistTags(allocator: std.mem.Allocator, json: []const u8) !std.json.Parsed(DistTags) {
    return std.json.parseFromSlice(DistTags, allocator, json, .{
        .ignore_unknown_fields = true,
        .allocate = .alloc_always,
    });
}

test {
    const allocator = std.testing.allocator;

    const server = try fallbackDistTags(allocator, "%40minecraft%2Fserver");
    defer server.deinit();

    try std.testing.expectEqualStrings("2.12.0", server.value.latest);
    try std.testing.expectEqualStrings("2.14.0-beta.1.27.0-preview.22", server.value.beta.?);

    const ui = try fallbackDistTags(allocator, "%40minecraft%2Fserver-ui");
    defer ui.deinit();

    try std.testing.expectEqualStrings("2.4.0", ui.value.latest);
    try std.testing.expectEqualStrings("2.6.0-beta.1.27.0-preview.22", ui.value.beta.?);

    // Unknown packages have no fallback entry.
    try std.testing.expectError(error.UnknownPackage, fallbackDistTags(allocator, "%40example%2Fnope"));
}
