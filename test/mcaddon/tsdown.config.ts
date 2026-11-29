import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { defineConfig } from "tsdown";
import { comptime } from "@paperweightt/comptime/rolldown"

const pkgPath = resolve(process.cwd(), "package.json");
const pkg = JSON.parse(readFileSync(pkgPath, "utf-8"));
const allDependencies = Object.keys(pkg.dependencies || {});
const devDependencies = Object.keys(pkg.devDependencies || {});

export default defineConfig({
	entry: ["src/main.ts"],
	outDir: "./packs/BP/scripts",
	format: ["esm"],
	sourcemap: false,
	plugins: [comptime()],
	deps: {
		neverBundle: devDependencies,
		alwaysBundle: allDependencies,
	},
	outputOptions: {
		comments: false,
		entryFileNames: "[name].js",
	},
});
