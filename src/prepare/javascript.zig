const std = @import("std");
const parser = @import("parser");
const yuku = @import("yuku");

const mc_server_dts = @embedFile("mc_server_dts");

pub fn prepare() !void {
    var gpa_state: std.heap.DebugAllocator(.{}) = .{};
    defer _ = gpa_state.deinit();
    const allocator = gpa_state.allocator();

    findNamespaceFunctions(allocator, mc_server_dts);
}

pub fn findNamespaceFunctions(allocator: std.mem.Allocator, dts_source: []const u8) !void {
    // 1. Parse the .d.ts file
    var tree = try yuku.parse(allocator, dts_source, .{ .lang = .dts });
    defer tree.deinit();

    // 2. Run semantic analysis to resolve namespace declarations & imports
    var semantic = try yuku.analyzer.analyze(allocator, &tree, .{});
    defer semantic.deinit();

    // 3. Walk AST nodes to find functions/methods whose parameter types reference a namespace
    for (tree.nodes.items, 0..) |node, idx| {
        switch (node) {
            .function_declaration,
            .ts_declare_function,
            .method_definition,
            .ts_method_signature,
            => {
                // Inspect each parameter's type annotation:
                // - If `TSTypeReference` points to a symbol declared as `TSModuleDeclaration`
                //   or `ImportNamespaceSpecifier`, record (function_name, param_index, namespace_name).
                _ = idx;
            },
            else => {},
        }
    }
}
