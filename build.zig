const std = @import("std");

const NpmTarget = struct {
    query: std.Target.Query,
    pkg: []const u8,
};

/// Platforms shipped via npm. Keep in sync with:
///  - PLATFORM_PACKAGES in packages/cli/bin/bpkg.js
///  - optionalDependencies in packages/cli/package.json
const npm_targets = [_]NpmTarget{
    .{ .query = .{ .cpu_arch = .x86_64, .os_tag = .windows }, .pkg = "win32-x64" },
    .{ .query = .{ .cpu_arch = .aarch64, .os_tag = .windows }, .pkg = "win32-arm64" },
};

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const npm_optimize = b.option(
        std.builtin.Optimize,
        "npm-optimize",
        "Optimization mode for npm-packaged binaries (default: ReleaseSafe)",
    ) orelse .safe;

    const zli_dep = b.dependency("zli", .{ .target = target, .optimize = optimize });
    const zli_mod = zli_dep.module("zli");
    const zlob_mod = zlob(b, target, optimize);

    const night_dep = b.dependency("nightwatch", .{ .target = target, .optimize = optimize });
    const night_mod = night_dep.module("nightwatch");

    const lib = b.addModule("bedrock_package", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .imports = &.{
            .{ .name = "zlob", .module = zli_mod },
            .{ .name = "night", .module = night_mod },
        },
    });

    const cli = b.addExecutable(.{
        .name = "bpkg",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "bedrock_package", .module = lib },
                .{ .name = "zli", .module = zli_mod },
                .{ .name = "zlob", .module = zlob_mod },
                .{ .name = "night", .module = night_mod },
            },
        }),
    });

    //packages/*              -> @bedrock-package/cli (bin shim, optionalDependencies)
    //packages/*-win32-x64    -> @bedrock-package/cli-win32-x64 (bpkg.exe)
    //packages/*-win32-arm64  -> @bedrock-package/cli-win32-arm64 (bpkg.exe)
    const npm_step = b.step("npm", "Copy the CLI binaries into the packages/ platform packages");
    for (npm_targets) |t| {
        const t_resolved = b.resolveTargetQuery(t.query);
        const zli_npm_dep = b.dependency("zli", .{ .target = t_resolved, .optimize = npm_optimize });
        const zli_npm_mod = zli_npm_dep.module("zli");

        {
            const npm_exe = b.addExecutable(.{
                .name = "bpkg",
                .root_module = b.createModule(.{
                    .root_source_file = b.path("src/main.zig"),
                    .target = t_resolved,
                    .optimize = npm_optimize,
                    .imports = &.{
                        .{ .name = "bedrock_package", .module = lib },
                        .{ .name = "zli", .module = zli_npm_mod },
                        .{ .name = "zlob", .module = zlob_mod },
                        .{ .name = "night", .module = night_mod },
                    },
                }),
            });

            const npm_install = b.addInstallFileWithDir(
                npm_exe.getEmittedBin(),
                .{ .custom = b.fmt("../packages/cli-{s}", .{t.pkg}) },
                "bpkg.exe",
            );
            npm_step.dependOn(&npm_install.step);
        }
        {
            const npm_exe = b.addExecutable(.{
                .name = "bpkg",
                .root_module = b.createModule(.{
                    .root_source_file = b.path("src/create.zig"),
                    .target = t_resolved,
                    .optimize = npm_optimize,
                    .imports = &.{
                        .{ .name = "bedrock_package", .module = lib },
                        .{ .name = "zli", .module = zli_npm_mod },
                        .{ .name = "night", .module = night_mod },
                    },
                }),
            });

            const npm_install = b.addInstallFileWithDir(
                npm_exe.getEmittedBin(),
                .{ .custom = b.fmt("../packages/create-{s}", .{t.pkg}) },
                "bpkg.exe",
            );
            npm_step.dependOn(&npm_install.step);
        }
    }

    // This declares intent for the executable to be installed into the
    // install prefix when running `zig build` (i.e. when executing the default
    // step). By default the install prefix is `zig-out/` but can be overridden
    // by passing `--prefix` or `-p`.
    b.installArtifact(cli);

    // This creates a top level step. Top level steps have a name and can be
    // invoked by name when running `zig build` (e.g. `zig build run`).
    // This will evaluate the `run` step rather than the default step.
    // For a top level step to actually do something, it must depend on other
    // steps (e.g. a Run step, as we will see in a moment).
    const run_step = b.step("run", "Run the app");
    const run_cmd = b.addRunArtifact(cli);
    run_step.dependOn(&run_cmd.step);

    // By making the run step depend on the default step, it will be run from the
    // installation directory rather than directly from within the cache directory.
    run_cmd.step.dependOn(b.getInstallStep());

    // This allows the user to pass arguments to the application in the build
    // command itself, like this: `zig build run -- arg1 arg2 etc`
    run_cmd.addPassthruArgs();

    // Creates an executable that will run `test` blocks from the provided module.
    // Here `mod` needs to define a target, which is why earlier we made sure to
    // set the releative field.
    const mod_tests = b.addTest(.{ .root_module = lib });
    const run_mod_tests = b.addRunArtifact(mod_tests);
    const exe_tests = b.addTest(.{ .root_module = cli.root_module });
    const run_exe_tests = b.addRunArtifact(exe_tests);

    const test_step = b.step("test", "Run tests");
    test_step.dependOn(&run_mod_tests.step);
    test_step.dependOn(&run_exe_tests.step);

    run_mod_tests.has_side_effects = true;

    const create_template_exe = b.addExecutable(.{
        .name = "create",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/create.zig"),
            .target = target,
            .imports = &.{
                .{ .name = "zli", .module = zli_mod },
            },
        }),
    });
    const create_template_run = b.addRunArtifact(create_template_exe);

    b.step("run-create", "Run alternate binary").dependOn(&create_template_run.step);

    create_template_run.step.dependOn(b.getInstallStep());
    create_template_run.addPassthruArgs();
}

fn zlob(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.builtin.Optimize) *std.Build.Module {
    const zlob_dep = b.dependency("zlob", .{ .target = target, .optimize = optimize });

    // Apply our local zlob patches at build time (survives dep cache re-fetch).
    const zlob_patched_src = b.dependency("patch", .{
        .source = zlob_dep.path("src"),
        .patches = &[_]std.Build.LazyPath{
            b.path("patches/zlob-mark.patch"),
        },
    }).namedLazyPath("patched");

    // Rebuild zlob's internal module graph against the patched source dir.
    // Mirrors zlob's own use_libc logic so MSVC/Android/mobile targets keep
    // their libc-free stubs.
    const zlob_use_libc = !(target.result.os.tag == .windows and target.result.abi == .msvc) and
        !target.result.abi.isAndroid() and
        !switch (target.result.os.tag) {
            .ios, .tvos, .watchos, .visionos => true,
            else => false,
        };

    const zlob_header_mod = blk: {
        const c_header = b.addTranslateC(.{
            .root_source_file = zlob_dep.path("include/zlob.h"),
            .target = target,
            .optimize = optimize,
            .link_libc = zlob_use_libc,
        });
        if (!zlob_use_libc) {
            c_header.defineCMacro("__STDC_HOSTED__", "0");
        }
        break :blk c_header.createModule();
    };

    const zlob_dirent_mod = b.addModule("zlob_dirent", .{
        .root_source_file = zlob_patched_src.path(b, "walker/dirent.zig"),
        .target = target,
        .link_libc = zlob_use_libc,
    });

    const zlob_walker_mod = b.addModule("zlob_walker", .{
        .root_source_file = zlob_patched_src.path(b, "walker.zig"),
        .target = target,
        .link_libc = zlob_use_libc,
        .imports = &.{
            .{ .name = "dirent", .module = zlob_dirent_mod },
        },
    });

    const zlob_flags_mod = b.addModule("zlob_flags", .{
        .root_source_file = zlob_patched_src.path(b, "flags.zig"),
        .target = target,
        .link_libc = zlob_use_libc,
        .imports = &.{
            .{ .name = "zlob_header", .module = zlob_header_mod },
        },
    });

    const zlob_core_mod = b.addModule("zlob_core", .{
        .root_source_file = zlob_patched_src.path(b, "zlob.zig"),
        .target = target,
        .link_libc = zlob_use_libc,
        .imports = &.{
            .{ .name = "walker", .module = zlob_walker_mod },
            .{ .name = "zlob_flags", .module = zlob_flags_mod },
            .{ .name = "dirent", .module = zlob_dirent_mod },
            .{ .name = "zlob_header", .module = zlob_header_mod },
        },
    });

    const zlob_mod = b.addModule("zlob", .{
        .root_source_file = zlob_patched_src.path(b, "lib.zig"),
        .target = target,
        .link_libc = zlob_use_libc,
        .imports = &.{
            .{ .name = "zlob", .module = zlob_core_mod },
            .{ .name = "zlob_flags", .module = zlob_flags_mod },
        },
    });

    return zlob_mod;
}
