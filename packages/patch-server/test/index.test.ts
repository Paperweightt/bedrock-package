import { beforeEach, describe, expect, it } from "vitest";
import { configureNamespace, correctNamespace } from "../src/index";
import { Dimension, EntityTypes } from "./stub";

beforeEach(() => configureNamespace("good"));

// Importing the entry point must patch the stub prototypes as a side effect
// (same mechanism as the real @minecraft/server at runtime).
describe("entry point", () => {
	it("patches prototypes on import", () => {
		configureNamespace("good");

		const dimension = new Dimension();
		expect((dimension.spawnEntity as (id: string, location: unknown) => unknown)("bad:test_entity", null)).toEqual({
			spawned: "good:test_entity",
		});
		expect((EntityTypes.get as (id: string) => { id: string } | undefined)("bad:test_entity")).toEqual({
			id: "good:test_entity",
		});
		expect(correctNamespace).toBeTypeOf("function");
	});
});
