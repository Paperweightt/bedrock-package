const std = @import("std");

pub const Tsconfig = struct {
    @"$schema": []const u8 = "https://json.schemastore.org/tsconfig",
    compilerOptions: struct {
        target: []const u8 = "ESNext",
        module: []const u8 = "esnext",
        moduleResolution: []const u8 = "Bundler",
        esModuleInterop: bool = false,
        forceConsistentCasingInFileNames: bool = true,
        allowJs: bool = true,
        strict: bool = true,
        skipLibCheck: bool = true,
        rootDir: []const u8 = "./src",
        outDir: []const u8 = "./packs/bp/scripts",
    },
    exclude: []const []const u8 = &.{},
};
