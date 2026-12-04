import { defineConfig } from "tsdown";

const entries = [
	"src/index.ts",
	"src/vite.ts",
	"src/webpack.ts",
	"src/rspack.ts",
	"src/rollup.ts",
	"src/rolldown.ts",
	"src/esbuild.ts",
];

export default defineConfig({
	entry: entries,
	dts: true,
	format: ["esm", "cjs"],
	sourcemap: true,
	clean: true,
	treeshake: true,
	external: ["unplugin"],
});
