const std = @import("std");

pub const json = @import("./lib/objects/json_file_types/json.zig");

test {
    _ = json;

    _ = @import("./lib/objects/json_file_types/entity_behavior.zig");
    _ = @import("./lib/objects/json_file_types/animation.zig");
    _ = @import("./lib/objects/json_file_types/animation_controller.zig");
    _ = @import("./lib/objects/json_file_types/attachable.zig");
    _ = @import("./lib/objects/json_file_types/block_behavior.zig");
    _ = @import("./lib/objects/json_file_types/entity_resource.zig");
    _ = @import("./lib/objects/json_file_types/block_behavior.zig");
}
