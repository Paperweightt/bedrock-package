import { Project } from "ts-morph";
import { describe, expect, it } from "vitest";
import { MC_SERVER_DTS } from "./mc-server-dts";
import type { ArgPatch } from "../src/patch";
import { applyArgPatches, runtimeSource } from "../src/patch";

/** Runs the arg-patch pass over a snippet the same way the plugin does. */
function transformCode(code: string, patches?: ArgPatch[]): string | null {
	const project = new Project({ useInMemoryFileSystem: true });
	project.createSourceFile("node_modules/@minecraft/server/index.d.ts", MC_SERVER_DTS);
	const file = project.createSourceFile("src/main.ts", code);
	return applyArgPatches(file, patches);
}

const CONSTRUCTOR_PATCH: ArgPatch = {
	cls: "Dimension",
	member: "constructor",
	param: 0,
	static: true,
};

describe("applyArgPatches", () => {
	it("wraps string-literal args through a local alias of an @minecraft/server object", () => {
		const code = [
			'import { world } from "@minecraft/server";',
			'const overworld = world.getDimension("overworld");',
			'overworld.spawnEntity("minecraft:pig", { x: 0, y: 0, z: 0 });',
		].join("\n");
		const result = transformCode(code);
		expect(result).toContain('correctNamespace("minecraft:pig")');
		expect(result).toContain('world.getDimension("overworld")'); // untouched call
	});

	it("wraps variable args, deferring value decisions to the runtime helper", () => {
		const code = [
			'import { world } from "@minecraft/server";',
			'const overworld = world.getDimension("overworld");',
			'const id = "minecraft:pig";',
			"overworld.spawnEntity(id, { x: 0, y: 0, z: 0 });",
		].join("\n");
		const result = transformCode(code);
		expect(result).toContain("overworld.spawnEntity(correctNamespace(id)");
	});

	it("wraps template-literal args", () => {
		const code = [
			'import { world } from "@minecraft/server";',
			'const overworld = world.getDimension("overworld");',
			'const kind = "pig";',
			"overworld.spawnEntity(`minecraft:${kind}`, { x: 0, y: 0, z: 0 });",
		].join("\n");
		const result = transformCode(code);
		expect(result).toContain("correctNamespace(`minecraft:${kind}`)");
	});

	it("leaves spread args untouched", () => {
		const code = [
			'import { world } from "@minecraft/server";',
			'const overworld = world.getDimension("overworld");',
			'const args = ["minecraft:pig", { x: 0, y: 0, z: 0 }] as const;',
			"overworld.spawnEntity(...args);",
		].join("\n");
		expect(transformCode(code)).toBeNull();
	});

	it("ignores same-named methods on locals not from @minecraft/server", () => {
		const code = [
			"class Dimension {",
			"\tspawnEntity(id: string, loc: unknown) {",
			"\t\treturn id;",
			"\t}",
			"}",
			"const d = new Dimension();",
			'd.spawnEntity("minecraft:pig", {});',
		].join("\n");
		expect(transformCode(code)).toBeNull();
	});

	it("ignores calls with no @minecraft/server import in the file", () => {
		const code = [
			'const overworld = helper.getDimension("overworld");',
			'overworld.spawnEntity("minecraft:pig", {});',
		].join("\n");
		expect(transformCode(code)).toBeNull();
	});

	it("ignores members that are not patched", () => {
		const code = [
			'import { world } from "@minecraft/server";',
			'const overworld = world.getDimension("overworld");',
			'overworld.spawnItem("minecraft:pig", {});',
			'overworld.spawnEntity("minecraft:pig", { x: 0, y: 0, z: 0 }, "extra");',
		].join("\n");
		const result = transformCode(code);
		expect(result).toContain('overworld.spawnItem("minecraft:pig", {});');
	});

	it("wraps setBlockType at param 1, leaving the location arg untouched", () => {
		const code = [
			'import { world } from "@minecraft/server";',
			'const overworld = world.getDimension("overworld");',
			'overworld.setBlockType({ x: 0, y: 0, z: 0 }, "minecraft:grass");',
		].join("\n");
		const result = transformCode(code);
		expect(result).toContain(
			'overworld.setBlockType({ x: 0, y: 0, z: 0 }, correctNamespace("minecraft:grass"));',
		);
	});

	it("wraps block.setType at param 0", () => {
		const code = [
			'import { world } from "@minecraft/server";',
			'const overworld = world.getDimension("overworld");',
			"const block = overworld.getBlock({ x: 0, y: 0, z: 0 })",
			'block.setType("minecraft:grass");',
		].join("\n");
		const result = transformCode(code);
		expect(result).toContain('block.setType(correctNamespace("minecraft:grass"));');
	});

	describe("constructor patches", () => {
		it("wraps string-literal args of constructor calls on imported classes", () => {
			const code = [
				'import { Dimension } from "@minecraft/server";',
				'const d = new Dimension("minecraft:pig");',
			].join("\n");
			const result = transformCode(code, [CONSTRUCTOR_PATCH]);
			expect(result).toContain('correctNamespace("minecraft:pig")');
		});

		it("matches through renamed imports", () => {
			const code = [
				'import { Dimension as Dim } from "@minecraft/server";',
				'const d = new Dim("minecraft:pig");',
			].join("\n");
			const result = transformCode(code, [CONSTRUCTOR_PATCH]);
			expect(result).toContain('correctNamespace("minecraft:pig")');
		});

		it("ignores constructors of locals not from @minecraft/server", () => {
			const code = [
				"class Dimension {",
				"\tconstructor(id: string) {}",
				"}",
				'const d = new Dimension("minecraft:pig");',
			].join("\n");
			expect(transformCode(code, [CONSTRUCTOR_PATCH])).toBeNull();
		});

		it("ignores classes other than the patched one", () => {
			const code = [
				'import { Entity } from "@minecraft/server";',
				'const e = new Entity("minecraft:pig");',
			].join("\n");
			expect(transformCode(code, [CONSTRUCTOR_PATCH])).toBeNull();
		});

		it("wraps non-literal constructor args", () => {
			const code = [
				'import { Dimension } from "@minecraft/server";',
				'const id = "minecraft:pig";',
				"const d = new Dimension(id);",
			].join("\n");
			const result = transformCode(code, [CONSTRUCTOR_PATCH]);
			expect(result).toContain("new Dimension(correctNamespace(id))");
		});

		// super(...) is a call with a Super callee, not a NewExpression — it can
		// never match a constructor patch. Pinned behavior.
		it("ignores super() calls in subclasses (pinned)", () => {
			const code = [
				'import { Dimension } from "@minecraft/server";',
				"class MyDimension extends Dimension {",
				"\tconstructor() {",
				'\t\tsuper("minecraft:pig");',
				"\t}",
				"}",
			].join("\n");
			expect(transformCode(code, [CONSTRUCTOR_PATCH])).toBeNull();
		});
	});

	describe("runtimeSource", () => {
		const correctNamespace = (namespace: string): (<T>(id: T | string) => T | string) => {
			const src = runtimeSource(namespace).replace("export function", "function");
			return new Function(`${src}; return correctNamespace;`)();
		};

		it("throws errors on strings without a ':'", () => {
			const fn = correctNamespace("mypack");
			expect(() => fn("minecraftpig")).toThrow();
		});

		it("leaves minecraft id untouched", () => {
			const fn = correctNamespace("mypack");
			expect(fn("minecraft:pig")).toBe("minecraft:pig");
			expect(fn("otherpack:pig")).toBe("mypack:pig");
		});

		it("passes non-strings through", () => {
			const fn = correctNamespace("mypack");
			expect(fn(undefined)).toBeUndefined();
			expect(fn(42)).toBe(42);
			expect(fn(null)).toBeNull();
		});
	});
});
