const Json = @import("./lib/objects/file_types/json.zig").Json;

const FileTypePath = struct {
    file_type: Json.FileTypes,
    glob: []const u8,
};

pub const BP_NAMESPACE_EDIT_GLOBS = [_]FileTypePath{
    .{ .file_type = .entity_behavior, .glob = "entities/!(player.json)" },
    .{ .file_type = .animation, .glob = "animations/" },
    .{ .file_type = .animation_controller, .glob = "animation_controllers/" },
    .{ .file_type = .block_behavior, .glob = "blocks/" },
    .{ .file_type = .dialogue, .glob = "dialogue/" },
    // .{ .file_type= item, glob="items" },
    // .{ .file_type= loot_table, glob="loot_tables" },
    // .{ .file_type= recipe, glob="recipes" },
    // .{ .file_type= trade, glob="trading" },
};

pub const RP_NAMESPACE_EDIT_GLOBS = [_]FileTypePath{
    .{ .file_type = .animation, .glob = "animations/" },
    .{ .file_type = .animation_controller, .glob = "animation_controllers/" },
    .{ .file_type = .render_controller, .glob = "render_controllers/" },
    .{ .file_type = .attachable, .glob = "attachables/" },
    .{ .file_type = .block_culling, .glob = "block_culling/" },
    .{ .file_type = .entity_resource, .glob = "entity/" },
    .{ .file_type = .fog, .glob = "fog/" },
    .{ .file_type = .model, .glob = "models/{entity,blocks}/" },
    .{ .file_type = .particle, .glob = "particles/" },
};

// globs to junction or symlink from the main pack

pub const BP_LINK_GLOBS = [_][]const u8{
    "manifest.json",
    "entities/!(player.json)",
    "scripts/",
    "{animations,animation_controllers,blocks,dialogue,items,loot_tables,recipes,trading}/*",
};

pub const RP_LINK_GLOBS = [_][]const u8{
    "manifest.json",
    "{animations,animation_controllers,render_controllers,attachables,block_culling,entity,fog,particles}/*",
    "models/{entity,blocks}/*",
};

pub const copy = [_][]const u8{ "textures", "loot_tables" };
