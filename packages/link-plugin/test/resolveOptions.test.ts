import { describe, expect, it } from "vitest";
import type { BedrockUnpluginOptions } from "../src/types";
import { resolveOptions } from "../src/types";

describe("resolveOptions", () => {
	it("applies defaults for an empty object", () => {
		expect(resolveOptions({} as BedrockUnpluginOptions)).toEqual({
			namespace: "main",
			editNamespace: true,
			sourceFiles: ["src/"],
			dependencies: [],
			root: process.cwd(),
		});
	});

	it("applies defaults for undefined", () => {
		expect(resolveOptions(undefined)).toEqual(resolveOptions({} as BedrockUnpluginOptions));
	});

	it("lets explicit options override defaults", () => {
		const resolved = resolveOptions({
			namespace: "custom",
			editNamespace: false,
			sourceFiles: ["packs/bp/scripts"],
			dependencies: ["@bedrock-samples/some-pack"],
		});

		expect(resolved.namespace).toBe("custom");
		expect(resolved.editNamespace).toBe(false);
		expect(resolved.sourceFiles).toEqual(["packs/bp/scripts"]);
		expect(resolved.dependencies).toEqual(["@bedrock-samples/some-pack"]);
	});

	it("merges partial options with defaults", () => {
		const resolved = resolveOptions({ namespace: "partial" } as BedrockUnpluginOptions);

		expect(resolved.namespace).toBe("partial");
		expect(resolved.editNamespace).toBe(true);
		expect(resolved.sourceFiles).toEqual(["src/"]);
		expect(resolved.dependencies).toEqual([]);
	});
});
