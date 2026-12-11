#!/usr/bin/env node
"use strict";

const { existsSync } = require("node:fs");
const { spawnSync } = require("node:child_process");

// Maps process.platform/process.arch to the package containing the binary.
// Add entries here as new targets are built (see the `npm` step in build.zig).
const PLATFORM_PACKAGES = {
	win32: { x64: "@bedrock-package/create-win32-x64", arm64: "@bedrock-package/create-win32-arm64" },
};

const platform = PLATFORM_PACKAGES[process.platform];
const packageName = platform && platform[process.arch];

function fail(message) {
	console.error(`bpkg: ${message}`);
	process.exit(1);
}

if (!packageName) {
	fail(`unsupported platform: ${process.platform}-${process.arch}`);
}

let binaryPath;
try {
	binaryPath = require.resolve(`${packageName}/bpkg.exe`);
} catch {
	// require.resolve throws on missing packages; fall through to existsSync.
}

if (!binaryPath || !existsSync(binaryPath)) {
	fail(
		`platform package "${packageName}" is not installed. ` +
			"If you installed with --no-optional or --ignore-scripts, reinstall without those flags.",
	);
}

const result = spawnSync(binaryPath, process.argv.slice(2), {
	stdio: "inherit",
});

if (result.error) {
	fail(`failed to launch ${binaryPath}: ${result.error.message}`);
}

process.exit(result.status ?? 1);
