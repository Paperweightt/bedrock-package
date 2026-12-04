import { defineConfig } from "tsdown";

export default defineConfig({
	entry: ["src/index.ts"],
	dts: true,
	format: ["esm", "cjs"],
	sourcemap: true,
	clean: true,
	// @minecraft/server only exists inside the game runtime
	external: ["@minecraft/server"],
});
