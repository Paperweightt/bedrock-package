import type { Argument, CallExpression, NewExpression, Node, SourceFile } from "yuku";
import { b, print, walk } from "yuku";

/** Virtual module id serving the `correctNamespace` runtime helper. */
export const RUNTIME_MODULE = "\0bedrock-link/runtime";

export function runtimeSource(namespace: string): string {
	return [
		"export function correctNamespace(id) {",
		'\tif (typeof id !== "string" || id.startsWith("minecraft:")) return id;',
		'\tconst index = id.indexOf(":");',
		"\tif (index === -1) throw new Error(`Invalid packId '${id}'`)",
		"\treturn `${" + JSON.stringify(namespace) + "}:${id.slice(index + 1)}`;",
		"}",
	].join("\n");
}

/**
 * Applied patches. Starts with a single case; the rest of `getters` comes
 * online as receiver inference matures.
 */
export const argPatches: ArgPatch[] = [
	{ cls: "Dimension", member: "spawnEntity", param: 0 },
	{ cls: "Dimension", member: "setBlockType", param: 1 },
];

/**
 * Finds calls matching `patches` through semantic analysis and wraps the
 * patched argument with `correctNamespace(...)`. Returns the printed code, or
 * null when nothing was patched.
 *
 * `file` must come from a project set with `{ analyze: true }` so bindings and
 * imports are available.
 *
 * Patches match in two shapes:
 * - `member: "constructor"` — `new Cls(id)` where `Cls` is a named import of
 *   `patch.cls` from `@minecraft/server`.
 * - anything else — `receiver.member(id)` where the receiver traces back to
 *   `@minecraft/server` (see `receiverIsFromMinecraft`).
 */
export function applyArgPatches(file: SourceFile, patches: ArgPatch[] = argPatches): string | null {
	let patched = false;

	const wrapAt = (node: { arguments: Argument[] }, patch: ArgPatch): boolean => {
		const arg = node.arguments[patch.param] as Node | undefined;
		// wrap every arg shape (literals, variables, template literals,
		// expressions) — the runtime helper decides what to do with the value.
		// Spreads can't be wrapped (they're not single values); missing args
		// are nothing to wrap.
		if (!arg || arg.type === "SpreadElement") return false;

		node.arguments[patch.param] = b.CallExpression({
			callee: b.Identifier({ name: "correctNamespace" }),
			arguments: [arg as Argument],
		});
		return true;
	};

	walk(file.program, {
		CallExpression: (node: CallExpression) => {
			const callee = node.callee;
			if (callee.type !== "MemberExpression" || callee.computed) return;
			if (callee.property.type !== "Identifier") return;

			for (const patch of patches) {
				if (callee.property.name !== patch.member) continue;
				if (!receiverIsFromMinecraft(file, callee.object, patch)) continue;

				if (wrapAt(node, patch)) {
					patched = true;
					break;
				}
			}
		},

		NewExpression: (node: NewExpression) => {
			// constructor calls: the callee is the class itself, so it must be a
			// named import of the patched class
			if (node.callee.type !== "Identifier") return;
			const binding = file.referenceOf(node.callee)?.binding;
			const imported = binding?.import;
			if (!imported || imported.specifier !== "@minecraft/server") return;

			for (const patch of patches) {
				if (patch.member !== "constructor") continue;
				if (imported.name !== patch.cls) continue;

				if (wrapAt(node, patch)) {
					patched = true;
					break;
				}
			}
		},
	});

	if (!patched) return null;
	return print(file, { quotes: "preserve" }).code;
}

/**
 * Whether the call receiver traces back to `@minecraft/server`:
 *
 * - a named import of the patched class (static patches), or
 * - a local const initialized from a call on an `@minecraft/server` binding,
 *   e.g. `const overworld = world.getDimension("overworld")` — a single-hop
 *   alias; without type inference the concrete class cannot be verified, so
 *   matching falls back to member name + param index.
 */
function receiverIsFromMinecraft(file: SourceFile, receiver: Node, patch: ArgPatch): boolean {
	if (receiver.type !== "Identifier") return false;
	const binding = file.referenceOf(receiver)?.binding;
	if (!binding) return false;

	const imported = binding.import;
	if (imported) {
		return (
			imported.specifier === "@minecraft/server" &&
			Boolean(patch.static) &&
			imported.name === patch.cls
		);
	}

	const declaration = binding.declarations[0];
	if (!declaration) return false;
	const declarator = file.parentOf(declaration);
	if (!declarator || declarator.type !== "VariableDeclarator") return false;
	const init = declarator.init;
	if (!init || init.type !== "CallExpression") return false;
	const initCallee = init.callee;
	if (initCallee.type !== "MemberExpression" || initCallee.computed) return false;
	if (initCallee.object.type !== "Identifier") return false;
	const initBinding = file.referenceOf(initCallee.object)?.binding;
	return initBinding?.import?.specifier === "@minecraft/server";
}

export interface GetterPatch {
	/** Class declared by @minecraft/server that owns the member. */
	cls: string;
	/** Member name on the class (prototype method). */
	member: string[];
	/** True when the member is a static method. */
	static?: boolean;
}

export interface ArgPatch {
	/** Class declared by @minecraft/server that owns the member. */
	cls: string;
	/** Member name on the class (prototype method, or static method). */
	member: string;
	/** Index of the id parameter (unused for getter patches). */
	param: number;
	/** True when the member is a static method. */
	static?: boolean;
	/** When set, the parameter is an object and the id lives at args[param][prop]. */
	prop?: string[];
}

export const getters: ArgPatch[] = [
	{ cls: "BiomeTypes", member: "get", param: 0, static: true },
	{ cls: "Block", member: "setType", param: 0 },
	{ cls: "BlockComponentRegistry", member: "registerCustomComponent", param: 0 },
	{ cls: "BlockRecordPlayerComponent", member: "setRecord", param: 0 },
	{ cls: "BlockTypes", member: "get", param: 0, static: true },
	{ cls: "CustomCommandRegistry", member: "registerCommand", param: 0, prop: ["name"] },
	{ cls: "CustomCommandRegistry", member: "registerEnum", param: 0 },
	{ cls: "Dimension", member: "calculateClosestBiomeFromSeed", param: 1 },
	{ cls: "Dimension", member: "fillBlocks", param: 1 },
	{ cls: "Dimension", member: "setBlockType", param: 1 },
	{ cls: "Dimension", member: "spawnEntity", param: 0 },
	{ cls: "DimensionTypes", member: "get", param: 0, static: true },
	{ cls: "EffectTypes", member: "get", param: 0, static: true },
	{ cls: "EnchantmentTypes", member: "get", param: 0, static: true },
	{ cls: "Entity", member: "addEffect", param: 0 },
	{ cls: "Entity", member: "getEffect", param: 0 },
	{ cls: "Entity", member: "playAnimation", param: 0 },
	{ cls: "Entity", member: "removeEffect", param: 0 },
	{ cls: "Entity", member: "triggerEvent", param: 0 },
	{ cls: "EntityTypes", member: "get", param: 0, static: true },
	{ cls: "ItemComponentRegistry", member: "registerCustomComponent", param: 0 },
	{ cls: "ItemEnchantableComponent", member: "getEnchantment", param: 0 },
	{ cls: "ItemEnchantableComponent", member: "hasEnchantment", param: 0 },
	{ cls: "ItemEnchantableComponent", member: "removeEnchantment", param: 0 },
	{ cls: "ItemTypes", member: "get", param: 0, static: true },
	{ cls: "ItemStack", member: "constructor", param: 0, static: true },
	{ cls: "Player", member: "playSound", param: 0 },
	{ cls: "Potions", member: "resolve", param: 0, static: true },
	{ cls: "Potions", member: "resolve", param: 1, static: true },
	{ cls: "StructureManager", member: "delete", param: 0 },
	{ cls: "StructureManager", member: "place", param: 0 },
];

export const getterPatch: GetterPatch[] = [
	{ cls: "BiomeType", member: ["id"] },
	{ cls: "Block", member: ["type", "id"] },
	{ cls: "Block", member: ["typeId"] },
	{ cls: "BlockType", member: ["id"] },
	{ cls: "EnchantmentType", member: ["id"] },
	{ cls: "Entity", member: ["typeId"] },
	{ cls: "EntityType", member: ["id"] },
	{ cls: "ItemStack", member: ["typeId"] },
	{ cls: "ItemType", member: ["id"] },
	{ cls: "Permutation", member: ["type", "id"] },
];
