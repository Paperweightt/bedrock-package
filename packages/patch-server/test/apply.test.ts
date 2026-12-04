import { beforeEach, describe, expect, it } from "vitest";
import { applyPatches } from "../src/apply";
import { configureNamespace, correctNamespace, restore } from "../src/correct";
import { Dimension, Entity, EntityTypes } from "./stub";

beforeEach(() => configureNamespace("good"));

describe("applyPatches", () => {
	it("wraps prototype methods so string ids are corrected", () => {
		applyPatches(
			{ Dimension },
			[{ cls: "Dimension", member: "spawnEntity", param: 0 }],
			correctNamespace,
			restore,
		);

		const dimension = new Dimension();
		expect((dimension.spawnEntity as (id: string, location: unknown) => unknown)("bad:test_entity", null)).toEqual({
			spawned: "good:test_entity",
		});
	});

	it("keeps `this` bound to the instance", () => {
		const calls: unknown[] = [];
		class Thing {
			public value = 42;
			public get(what: string): { what: string; value: number } {
				calls.push(this);
				return { what, value: this.value };
			}
		}
		applyPatches({ Thing }, [{ cls: "Thing", member: "get", param: 0 }], correctNamespace, restore);

		expect(new Thing().get("x")).toEqual({ what: "good:x", value: 42 });
	});

	it("wraps static methods", () => {
		applyPatches(
			{ EntityTypes },
			[{ cls: "EntityTypes", member: "get", param: 0, static: true }],
			correctNamespace,
			restore,
		);

		expect(EntityTypes.get("bad:test_entity")).toEqual({ id: "good:test_entity" });
	});

	it("leaves non-string arguments untouched", () => {
		const marker = { entityType: true };
		const dimension = new Dimension();
		expect((dimension.spawnEntity as (id: unknown, location: unknown) => unknown)(marker, null)).toEqual({
			spawned: marker,
		});
	});

	it("skips already-patched members instead of double-wrapping", () => {
		const patches = [{ cls: "Dimension", member: "spawnEntity", param: 0 }];
		applyPatches({ Dimension }, patches, correctNamespace, restore);
		const once = new Dimension().spawnEntity;
		applyPatches({ Dimension }, patches, correctNamespace, restore);
		expect(new Dimension().spawnEntity).toBe(once);
	});

	it("ignores missing classes and members", () => {
		expect(() =>
			applyPatches(
				{ Dimension },
				[
					{ cls: "DoesNotExist", member: "x", param: 0 },
					{ cls: "Dimension", member: "noSuchMethod", param: 0 },
				],
				correctNamespace,
			restore,
			),
		).not.toThrow();
	});
});

describe("getter patches", () => {
	it("restores ids read back from the game to the original form", () => {
		class StubEntity {
			public get typeId(): string {
				return "good:test_entity"; // what the game knows post-merge
			}
		}

		// the script spawned it as "bad:test_entity" -> pair is recorded
		correctNamespace("bad:test_entity");

		applyPatches(
			{ StubEntity: StubEntity as unknown as Record<string, unknown> },
			[{ cls: "StubEntity", member: "typeId", param: 0, kind: "getter" }],
			correctNamespace,
			restore,
		);

		expect(new StubEntity().typeId).toBe("bad:test_entity");
	});

	it("leaves unknown ids untouched (main pack's own content)", () => {
		class StubEntity {
			public get typeId(): string {
				return "good:pig";
			}
		}

		applyPatches(
			{ StubEntity: StubEntity as unknown as Record<string, unknown> },
			[{ cls: "StubEntity", member: "typeId", param: 0, kind: "getter" }],
			correctNamespace,
			restore,
		);

		expect(new StubEntity().typeId).toBe("good:pig");
	});

	it("restores non-string values untouched and walks the prototype chain", () => {
		class Base {
			public get typeId(): number {
				return 7;
			}
		}
		class Sub extends Base {}

		applyPatches(
			{ Sub: Sub as unknown as Record<string, unknown> },
			[{ cls: "Sub", member: "typeId", param: 0, kind: "getter" }],
			correctNamespace,
			restore,
		);

		expect(new Sub().typeId).toBe(7);
	});
});
