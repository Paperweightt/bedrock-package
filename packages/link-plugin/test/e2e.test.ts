import path from "node:path";
import { rolldown } from "rolldown";
import { expect, it } from "vitest";
import { unplugin } from "../src/index";

// Namespace wrapping via `applyArgPatches` (src/patch.ts) is implemented, so
// this asserts the real end-to-end behavior through rolldown.
it("plugs into rolldown and bundles a fixture script", async () => {
	const root = path.resolve(import.meta.dirname, "..");
	const bundle = await rolldown({
		input: path.join(root, "test/fixture/main.js"),
		external: [/^@minecraft/],
		// raw rolldown has no root hook, so the plugin root is passed explicitly
		plugins: [unplugin.rolldown({ namespace: "test", root })],
	});

	const { output } = await bundle.generate({ format: "esm" });

	if (output[0] === undefined) expect.fail("Expected data not to be null");

	const code = output[0].code;

	expect(code).toContain('correctNamespace("minecraft:pig")');
	// getter reads are rerouted to symbol accessors installed by the runtime
	expect(code).toContain("__bl_Block_typeId");
	expect(code).toContain("Symbol(");
});
