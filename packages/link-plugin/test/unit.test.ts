import { describe, expect, it } from "vitest";
import { unpluginFactory } from "../src/index";

describe("transformInclude", () => {
	const plugin = unpluginFactory({ namespace: "test" });
	const include = plugin.transformInclude as (id: string) => boolean;

	it("accepts pack scripts", () => {
		expect(include("packs/bp/scripts/main.js")).toBe(true);
		expect(include("packs/bp/scripts/main.ts")).toBe(true);
	});

	it("ignores everything else", () => {
		expect(include("packs/rp/textures/file.png")).toBe(false);
		expect(include("packs/bp/entities/pig.json")).toBe(false);
	});

	it("does not match .tsx/.jsx (pinned current behavior)", () => {
		expect(include("packs/bp/scripts/main.tsx")).toBe(false);
		expect(include("packs/bp/scripts/main.jsx")).toBe(false);
	});

	it("ignores module ids with query strings", () => {
		expect(include("packs/bp/scripts/main.js?used")).toBe(false);
	});

	// Virtual module ids (e.g. "\0bedrock-link/runtime") must never be
	// transformed — transformInclude excludes them explicitly.
	it("ignores virtual module ids", () => {
		expect(include("\0virtual:module.js")).toBe(false);
	});

	it("ignores extensionless files", () => {
		expect(include("packs/bp/scripts/main")).toBe(false);
	});
});

describe("transform", () => {
	it("prepends the runtime import for files importing @minecraft/server", () => {
		const plugin = unpluginFactory({ namespace: "test" });
		const result = plugin.transform!('import "@minecraft/server";', "packs/bp/scripts/main.js") as {
			code: string;
		};

		// the runtime import comes first so prototype getter patches install
		// before user code reads any getter
		expect(result.code).toBe(
			`import { correctNamespace } from "\0bedrock-link/runtime";\nimport "@minecraft/server";`,
		);
		expect(result.map).toBeNull();
	});

	it("passes files without @minecraft/server imports through", () => {
		const plugin = unpluginFactory({ namespace: "test" });
		const code = 'import helper from "other-lib";';
		const result = plugin.transform!(code, "packs/bp/scripts/main.js") as { code: string };

		expect(result.code).toBe(code);
		expect(result.map).toBeNull();
	});
});
