import {
	type CallExpression,
	type Expression,
	type NewExpression,
	Node,
	type SourceFile,
	type Symbol,
} from "ts-morph";

/** The module whose calls get their namespace arguments patched. */
const MC_SERVER = "@minecraft/server";

/** Source of the `correctNamespace` helper, shared by args and getters. */
export function correctNamespaceSource(namespace: string): string {
	return [
		"export function correctNamespace(id) {",
		'\tif (typeof id !== "string" || id.startsWith("minecraft:")) return id;',
		'\tconst index = id.indexOf(":");',
		'\tif (index === -1) throw new Error(`Invalid packId \'${id}\'`)',
		"\treturn `${" + JSON.stringify(namespace) + "}:${id.slice(index + 1)}`;",
		"}",
	].join("\n");
}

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
 * Finds calls matching `patches` through the type checker and wraps the
 * patched argument with `correctNamespace(...)`. Returns the new code, or
 * null when nothing was patched.
 *
 * Patches match in two shapes:
 * - `member: "constructor"` — `new Cls(id)` where `Cls` resolves to the class
 *   declared by `@minecraft/server`.
 * - anything else — `receiver.member(id)` where the receiver's type is the
 *   class named by `patch.cls` (see `receiverMatches`). Alias chains of any
 *   depth resolve for free through the checker.
 */
export function applyArgPatches(file: SourceFile, patches: ArgPatch[] = argPatches): string | null {
	const wraps: Array<{ arg: Expression; text: string }> = [];

	file.forEachDescendant((node) => {
		if (Node.isCallExpression(node)) {
			const callee = node.getExpression();
			// `x.m(...)` with a plain name; element access (`x["m"]`) and
			// super(...) don't carry a matchable method name
			if (!Node.isPropertyAccessExpression(callee)) return;
			for (const patch of patches) {
				if (callee.getName() !== patch.member) continue;
				if (!receiverMatches(callee.getExpression(), patch.cls)) continue;
				collectWrap(node, patch, wraps);
				break;
			}
		} else if (Node.isNewExpression(node)) {
			// constructor calls: the callee must be the patched class itself
			const callee = node.getExpression();
			if (!Node.isIdentifier(callee)) return;
			const symbol = callee.getSymbol();
			if (!symbol || !isFromMinecraftServer(symbol)) return;
			// renamed imports (`{ Dimension as Dim }`) alias the symbol; resolve to
			// the class name the module exports
			const className = symbol.getAliasedSymbol()?.getName() ?? symbol.getName();
			for (const patch of patches) {
				if (patch.member !== "constructor") continue;
				if (className !== patch.cls) continue;
				collectWrap(node, patch, wraps);
				break;
			}
		}
	});

	if (wraps.length === 0) return null;
	for (const { arg, text } of wraps) arg.replaceWithText(text);
	return file.getFullText();
}

/**
 * Queues `correctNamespace(arg)` for the patched parameter. Wraps every arg
 * shape (literals, variables, template literals, expressions) — the runtime
 * helper decides what to do with the value. Spreads can't be wrapped (they're
 * not single values); missing args are nothing to wrap.
 */
function collectWrap(
	call: CallExpression | NewExpression,
	patch: ArgPatch,
	wraps: Array<{ arg: Expression; text: string }>,
): void {
	const arg = call.getArguments()[patch.param];
	// SpreadElement extends Expression in the TS AST, so it needs its own guard
	if (!arg || Node.isSpreadElement(arg) || !Node.isExpression(arg)) return;
	wraps.push({ arg, text: `correctNamespace(${arg.getText()})` });
}


/**
 * The `@minecraft/server` classes the receiver's type includes. Alias chains
 * of any depth resolve through the checker, e.g.
 * `const block = world.getDimension("overworld").getBlock(loc)` is a `Block`.
 * Union types (`Block | undefined`) contribute all of their class members.
 */
function minecraftClassesOf(receiver: Expression): string[] {
	const type = receiver.getType();
	const members = type.isUnion() ? type.getUnionTypes() : [type];
	const classes: string[] = [];
	for (const member of members) {
		const symbol = member.getSymbol() ?? member.getAliasSymbol();
		if (!symbol || !isFromMinecraftServer(symbol)) continue;
		classes.push(symbol.getName());
	}
	return classes;
}

/** Whether the receiver's type is `cls` as declared by `@minecraft/server`. */
function receiverMatches(receiver: Expression, cls: string): boolean {
	if (!Node.isIdentifier(receiver)) return false;
	return minecraftClassesOf(receiver).includes(cls);
}

/** Whether a symbol is declared in `@minecraft/server`'s declaration files. */
function isFromMinecraftServer(symbol: Symbol | undefined): boolean {
	if (!symbol) return false;
	// an imported name's symbol declares the import statement itself, so the
	// aliased symbol — the real declaration in the module — is checked too
	const declarations = [...symbol.getDeclarations()];
	const aliased = symbol.getAliasedSymbol();
	if (aliased && aliased !== symbol) declarations.push(...aliased.getDeclarations());
	return declarations.some((declaration) =>
		declaration.getSourceFile().getFilePath().includes(MC_SERVER),
	);
}

export interface GetterPatch {
	/** Class declared by @minecraft/server that owns the member. */
	cls: string;
	/** Prototype member names whose getter returns a namespaced id. */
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

export const argPatches: ArgPatch[] = [
	{ cls: "BiomeTypes", member: "get", param: 0, static: true },
	{ cls: "Block", member: "setType", param: 0 },
	{ cls: "BlockComponentRegistry", member: "registerCustomComponent", param: 0 },
	{ cls: "BlockRecordPlayerComponent", member: "setRecord", param: 0 },
	{ cls: "BlockPermutation", member: "resolve", param: 0, static: true },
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

export const getterPatches: GetterPatch[] = [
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
