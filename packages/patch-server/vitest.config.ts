import { fileURLToPath } from "node:url";
import { defineConfig } from "vitest/config";

// @minecraft/server is a types-only package; the real runtime lives in-game.
export default defineConfig({
	resolve: {
		alias: {
			"@minecraft/server": fileURLToPath(new URL("./test/stub.ts", import.meta.url)),
		},
	},
	test: {
		environment: "node",
	},
});
