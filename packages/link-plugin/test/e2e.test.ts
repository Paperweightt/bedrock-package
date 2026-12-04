import { rolldown } from "rolldown";
import { expect, it } from "vitest";
import { unplugin } from "../src/index";

// Namespace wrapping via `applyArgPatches` (src/patch.ts) is implemented, so
// this asserts the real end-to-end behavior through rolldown.
it("plugs into rolldown and bundles a fixture script", async () => {
	const bundle = await rolldown({
		input: "test/fixture/main.js",
		external: [/^@minecraft/],
		plugins: [unplugin.rolldown({ namespace: "test" })],
	});

	const { output } = await bundle.generate({ format: "esm" });

	if (output[0] === undefined) expect.fail("Expected data not to be null");

	const code = output[0].code;

	expect(code).toContain('correctNamespace("minecraft:pig")');
});
