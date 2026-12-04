import { describe, expect, it } from "vitest";
import { configureNamespace, correctNamespace, getNamespace } from "../src/correct";

describe("correctNamespace", () => {
	it("is inert until a namespace is configured", () => {
		expect(getNamespace()).toBe("");
		expect(correctNamespace("test_entity")).toBe("test_entity");
		expect(correctNamespace("bad:test_entity")).toBe("bad:test_entity");
	});

	it("prepends the namespace to unprefixed ids", () => {
		configureNamespace("good");
		expect(correctNamespace("test_entity")).toBe("good:test_entity");
	});

	it("reroutes dependency namespaces into the main namespace", () => {
		configureNamespace("good");
		expect(correctNamespace("bad:test_entity")).toBe("good:test_entity");
	});

	it("is idempotent", () => {
		configureNamespace("good");
		expect(correctNamespace("good:test_entity")).toBe("good:test_entity");
		expect(correctNamespace(correctNamespace("bad:test_entity"))).toBe("good:test_entity");
	});

	it("leaves vanilla ids untouched", () => {
		configureNamespace("good");
		expect(correctNamespace("minecraft:pig")).toBe("minecraft:pig");
		expect(correctNamespace("pig")).toBe("good:pig"); // unprefixed is NOT vanilla
	});
});
