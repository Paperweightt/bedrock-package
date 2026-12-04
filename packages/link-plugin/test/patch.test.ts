import { Project } from "ts-morph";
import { describe, expect, it } from "vitest";
import { MC_SERVER_DTS } from "./mc-server-dts";
import type { ArgPatch } from "../src/patch";
import {
	applyArgPatches,
	applyGetterPatches,
	correctNamespaceSource,
	getterInstallerSource,
	getterPatches,
	symbolRegistrySource,
} from "../src/patch";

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

	/** Builds the correctNamespace helper from its generated source. */
	const buildHelper = (namespace: string): (<T>(id: T | string) => T | string) => {
		const src = correctNamespaceSource(namespace).replace("export function", "function");
		return new Function(`${src}; return correctNamespace;`)();
	};

	describe("runtimeSource", () => {

		it("throws errors on strings without a ':'", () => {
			const fn = buildHelper("mypack");
			expect(() => fn("minecraftpig")).toThrow();
		});

		it("leaves minecraft id untouched", () => {
			const fn = buildHelper("mypack");
			expect(fn("minecraft:pig")).toBe("minecraft:pig");
			expect(fn("otherpack:pig")).toBe("mypack:pig");
		});

		it("passes non-strings through", () => {
			const fn = buildHelper("mypack");
			expect(fn(undefined)).toBeUndefined();
			expect(fn(42)).toBe(42);
			expect(fn(null)).toBeNull();
		});
	});

	describe("getter rerouting", () => {
		/** Builds the runtime symbols from their generated source (memoized: symbols are identity). */
		let symbolsCache: Record<string, symbol> | undefined;
		const buildSymbols = (): Record<string, symbol> => {
			symbolsCache ??= (() => {
				const src = symbolRegistrySource().replaceAll("export ", "");
				const names = [...src.matchAll(/const\s+(\w+)\s*=\s*Symbol/g)].map((m) => m[1]);
				return new Function(`${src}; return { ${names.join(", ")} };`)();
			})();
			return symbolsCache;
		};

		const install = (minecraft: Record<string, unknown>, namespace = "mypack"): void => {
			const symbols = buildSymbols();
			const names = Object.keys(symbols);
			const fn = new Function(...names, "minecraft", "correctNamespace", getterInstallerSource());
			fn(...names.map((n) => symbols[n]), minecraft, buildHelper(namespace));
		};

		const transformGetters = (code: string): { result: string | null; symbols: string[] } => {
			const project = new Project({ useInMemoryFileSystem: true });
			project.createSourceFile("node_modules/@minecraft/server/index.d.ts", MC_SERVER_DTS);
			const file = project.createSourceFile("src/main.ts", code);
			const symbols: string[] = [];
			const result = applyGetterPatches(file, symbols);
			return { result, symbols };
		};

		class FakeEntity {
			get typeId(): string {
				return "otherpack:pig";
			}
		}

		it("installer adds symbol accessors reading the vanilla property", () => {
			install({ Entity: FakeEntity });
			const { __bl_Entity_typeId } = buildSymbols();
			const entity = new FakeEntity();
			expect(entity[__bl_Entity_typeId]).toBe("mypack:pig");
			// the vanilla property stays untouched under its own name
			expect(entity.typeId).toBe("otherpack:pig");
		});

		it("installer passes vanilla ids through", () => {
			class Vanilla {
				get typeId(): string {
					return "minecraft:pig";
				}
			}
			install({ Entity: Vanilla });
			const { __bl_Entity_typeId } = buildSymbols();
			expect(new Vanilla()[__bl_Entity_typeId]).toBe("minecraft:pig");
		});

		it("skips missing classes without throwing", () => {
			expect(() => install({ Nothing: class {} })).not.toThrow();
		});

		it("rewrites plain getter reads", () => {
			const { result, symbols } = transformGetters([
				'import type { Entity } from "@minecraft/server";',
				"declare const entity: Entity;",
				"console.log(entity.typeId);",
			].join("\n"));
			expect(result).toContain("entity[__bl_Entity_typeId]");
			expect(symbols).toContain("__bl_Entity_typeId");
		});

		it("reroutes every patched hop of a chain", () => {
			const { result } = transformGetters([
				'import type { Block } from "@minecraft/server";',
				"declare const block: Block;",
				"console.log(block.type.id);",
			].join("\n"));
			expect(result).toContain("block[__bl_Block_type][__bl_BlockType_id]");
		});

		it("rewrites destructuring to symbol keys", () => {
			const { result, symbols } = transformGetters([
				'import type { Entity } from "@minecraft/server";',
				"declare const entity: Entity;",
				"const { typeId } = entity;",
			].join("\n"));
			expect(result).toContain("const { [__bl_Entity_typeId]: typeId } = entity;");
			expect(symbols).toContain("__bl_Entity_typeId");
		});

		it("keeps renames and defaults through destructuring", () => {
			const { result } = transformGetters([
				'import type { Entity } from "@minecraft/server";',
				"declare const entity: Entity;",
				'const { typeId: pig = "x" } = entity;',
			].join("\n"));
			expect(result).toContain('const { [__bl_Entity_typeId]: pig = "x" } = entity;');
		});

		it("reroutes reads through alias chains and inline calls", () => {
			const { result } = transformGetters([
				'import { world } from "@minecraft/server";',
				'const overworld = world.getDimension("overworld");',
				"const block = overworld.getBlock({ x: 0, y: 0, z: 0 });",
				"console.log(block.typeId);",
				"console.log(overworld.getBlock({ x: 1, y: 1, z: 1 }).typeId);",
			].join("\n"));
			expect(result).toContain("block[__bl_Block_typeId]");
			expect(result).toContain("overworld.getBlock({ x: 1, y: 1, z: 1 })[__bl_Block_typeId]");
		});

		it("leaves locals of the same shape untouched", () => {
			const { result } = transformGetters([
				"class Entity { typeId = \"local:pig\"; }",
				"const entity = new Entity();",
				"console.log(entity.typeId);",
			].join("\n"));
			expect(result).toBeNull();
		});

		it("leaves assignment targets untouched", () => {
			const { result } = transformGetters([
				'import type { Entity } from "@minecraft/server";',
				"declare const entity: Entity;",
				'entity.typeId = "otherpack:pig";',
			].join("\n"));
			expect(result).toBeNull();
		});

		it("leaves method calls untouched", () => {
			const { result } = transformGetters([
				'import type { Block } from "@minecraft/server";',
				"declare const block: Block;",
				'block.setBlockType("minecraft:grass");',
			].join("\n"));
			expect(result).toBeNull();
		});
	});
});
