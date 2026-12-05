const std = @import("std");

pub const scan = @import("./lib/scan.zig");
pub const manifest = @import("./lib/manifest.zig");

// Pull the file into the test binary so its `test` blocks are discovered,
// even if nothing else references it (Zig skips unreferenced decls).
test {
    _ = scan;
    _ = manifest;
}
