const Uuid = struct {
    bytes: [36]u8,

    pub fn jsonStringify(self: *const Uuid, jw: anytype) !void {
        try jw.print("\"{s}\"", .{self.bytes});
    }
};

const Version = [3]u32;

const Header = struct {
    name: []const u8,
    description: []const u8,
    version: Version = .{ 1, 0, 0 },
    uuid: Uuid,
    min_engine_version: Version = .{ 1, 20, 30 },
};

const ScriptModule = struct {
    description: []const u8 = "Script resources",
    language: []const u8 = "javascript",
    type: []const u8 = "script",
    uuid: Uuid,
    version: Version = .{ 1, 0, 0 },
    entry: []const u8 = "scripts/main.js",
};

const ResourceModule = struct {
    description: []const u8 = "Resources",
    type: []const u8 = "resources",
    uuid: Uuid,
    version: Version = .{ 1, 0, 0 },
};

const ModuleDependency = struct {
    module_name: []const u8,
    version: []const u8,
};

const HeaderDependency = struct {
    uuid: Uuid,
    version: Version = .{ 1, 0, 0 },
};

const Dependency = union(enum) {
    module: ModuleDependency,
    header: HeaderDependency,

    // Serialize the payload directly (no union field-name wrapper).
    pub fn jsonStringify(self: Dependency, jw: anytype) !void {
        switch (self) {
            inline else => |payload| try jw.write(payload),
        }
    }
};

pub const Behavior = struct {
    format_version: u32 = 2,
    header: Header,
    modules: []const ScriptModule,
    dependencies: []const Dependency,
};

pub const Resource = struct {
    format_version: u32 = 2,
    header: Header,
    modules: []const ResourceModule,
    dependencies: []const HeaderDependency,
};
