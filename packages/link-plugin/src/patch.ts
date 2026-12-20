import {
	type CallExpression,
	type Expression,
	type NewExpression,
	Node,
	type PropertyAccessExpression,
	type SourceFile,
	type Symbol,
	SyntaxKind,
	type VariableDeclaration,
} from "ts-morph";
import { ArgPatch, argPatches, getterPatches } from "./patch_data";

/** The module whose calls get their namespace arguments patched. */
const MC_SERVER = "@minecraft/server";

/** Virtual module id serving the runtime helper and getter patches. */
export const RUNTIME_MODULE = "\0bedrock-link/runtime";

/** Source of the `correctNamespace` helper, shared by args and getters. */
export function correctNamespaceSource(namespace: string): string {
	return [
		"export function correctNamespace(id) {",
		'\tif (typeof id !== "string" || id.startsWith("minecraft:")) return id;',
		'\tconst index = id.indexOf(":");',
		"\tif (index === -1) throw new Error(`Invalid packId '${id}'`)",
		"\treturn `${" + JSON.stringify(namespace) + "}:${id.slice(0,index)}__${id.slice(index + 1)}`;",
		"}",
	].join("\n");
}

/**
 * Deterministic runtime symbol name for a patched class member, so the
 * transform can emit references to it.
 */
export function getterSymbolName(cls: string, member: string): string {
	return `__bl_${cls}_${member}`;
}

/** `export const` declarations for one symbol per patched class member. */
export function symbolRegistrySource(): string {
	const lines: string[] = [];
	const seen = new Set<string>();
	for (const patch of getterPatches) {
		if (patch.static === true) continue;
		for (const member of patch.member) {
			const key = `${patch.cls}.${member}`;
			if (seen.has(key)) continue;
			seen.add(key);
			lines.push(
				`export const ${getterSymbolName(patch.cls, member)} = Symbol(${JSON.stringify(`bedrock-link:${patch.cls}.${member}`)});`,
			);
		}
	}
	return lines.join("\n");
}

/**
 * Source of the getter patch installer. Evaluates in a scope providing
 * `minecraft` (the `@minecraft/server` namespace) and `correctNamespace`.
 * Adds one symbol-keyed accessor per patched member — purely additive, the
 * vanilla descriptors are never redefined. Each accessor reads the original
 * property and routes the value through `correctNamespace`.
 */
export function getterInstallerSource(): string {
	const lines: string[] = [];
	const seen = new Set<string>();
	for (const patch of getterPatches) {
		if (patch.static === true) continue;
		for (const member of patch.member) {
			const key = `${patch.cls}.${member}`;
			if (seen.has(key)) continue;
			seen.add(key);
			pushInstaller(lines, patch.cls, member);
		}
	}
	return lines.join("\n");
}

function pushInstaller(lines: string[], cls: string, member: string): void {
	const symbol = getterSymbolName(cls, member);
	lines.push(
		`{`,
		`\tconst Ctor = minecraft[${JSON.stringify(cls)}];`,
		"\tif (Ctor && Ctor.prototype) {",
		"\t\ttry {",
		"\t\t\tObject.defineProperty(Ctor.prototype, " + symbol + ", {",
		"\t\t\t\tget() { return correctNamespace(this[" + JSON.stringify(member) + "]); },",
		"\t\t\t\tconfigurable: true,",
		"\t\t\t});",
		"\t\t} catch (error) {",
		`\t\t\tconsole.warn('[bedrock-link] could not patch getter ' + ${JSON.stringify(`${cls}.${member}`)}, error);`,
		"\t\t}",
		"\t}",
		`}`,
	);
}

/** Full virtual runtime module: symbols, the helper, and the installer. */
export function runtimeSource(namespace: string): string {
	return [
		'import * as minecraft from "@minecraft/server";',
		symbolRegistrySource(),
		correctNamespaceSource(namespace),
		getterInstallerSource(),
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

/** Patched member names per class, from `getterPatches`. */
function patchedMembersByClass(): Map<string, Set<string>> {
	const map = new Map<string, Set<string>>();
	for (const patch of getterPatches) {
		if (patch.static === true) continue;
		const set = map.get(patch.cls) ?? new Set<string>();
		for (const member of patch.member) set.add(member);
		map.set(patch.cls, set);
	}
	return map;
}

/**
 * Reroutes getter reads on `@minecraft/server` objects to symbol-keyed
 * accessors installed by the runtime module: `entity.typeId` becomes
 * `entity[__bl_Entity_typeId]`, whose accessor returns the corrected id.
 * Also rewrites destructuring: `const { typeId } = entity` becomes
 * `const { [__bl_Entity_typeId]: typeId } = entity`. Vanilla descriptors are
 * never touched; the vanilla property stays available under its own name.
 *
 * `used` collects the symbol names emitted into the code, so the transform
 * can import them from the runtime module. Returns the new code, or null
 * when nothing was rewritten.
 */
export function applyGetterPatches(file: SourceFile, used: string[] = []): string | null {
	const membersByClass = patchedMembersByClass();
	const edits: Array<{ start: number; end: number; text: string }> = [];

	file.forEachDescendant((node) => {
		if (Node.isPropertyAccessExpression(node)) {
			const parent = node.getParent();
			// method references and assignment targets are not getter reads;
			// inner chain segments are rewritten via the chain's outermost node
			if (!parent) return;
			if (Node.isCallExpression(parent) && parent.getExpression() === node) return;
			if (
				Node.isBinaryExpression(parent) &&
				parent.getOperatorToken().asKind(SyntaxKind.EqualsToken) &&
				parent.getLeft() === node
			)
				return;
			if (Node.isPropertyAccessExpression(parent)) return;
			collectChainEdit(node, membersByClass, used, edits);
		} else if (Node.isVariableDeclaration(node)) {
			collectDestructuringEdits(node, membersByClass, used, edits);
		}
	});

	if (edits.length === 0) return null;
	// apply from the end so earlier spans stay valid
	edits.sort((a, b) => b.start - a.start);
	for (const edit of edits) file.replaceText([edit.start, edit.end], edit.text);
	return file.getFullText();
}

function collectChainEdit(
	chain: PropertyAccessExpression,
	membersByClass: Map<string, Set<string>>,
	used: string[],
	edits: Array<{ start: number; end: number; text: string }>,
): void {
	// flatten to [root, ...hops]
	const hops: Array<{ receiver: Expression; member: string }> = [];
	let cursor: Node = chain;
	while (Node.isPropertyAccessExpression(cursor)) {
		hops.unshift({ receiver: cursor.getExpression(), member: cursor.getName() });
		cursor = cursor.getExpression();
	}

	let text = cursor.getText();
	let changed = false;
	for (const hop of hops) {
		const symbolName = reroutedSymbol(hop.receiver, hop.member, membersByClass);
		if (symbolName !== null) {
			text += `[${symbolName}]`;
			if (!used.includes(symbolName)) used.push(symbolName);
			changed = true;
		} else {
			text += `.${hop.member}`;
		}
	}
	if (!changed) return;
	edits.push({ start: chain.getStart(), end: chain.getEnd(), text });
}

/** The runtime symbol for the member read, if the receiver's class patches it. */
function reroutedSymbol(
	receiver: Expression,
	member: string,
	membersByClass: Map<string, Set<string>>,
): string | null {
	for (const cls of minecraftClassesOf(receiver)) {
		if (membersByClass.get(cls)?.has(member) === true) return getterSymbolName(cls, member);
	}
	return null;
}

function collectDestructuringEdits(
	declaration: VariableDeclaration,
	membersByClass: Map<string, Set<string>>,
	used: string[],
	edits: Array<{ start: number; end: number; text: string }>,
): void {
	const pattern = declaration.getNameNode();
	if (!Node.isObjectBindingPattern(pattern)) return;
	const init = declaration.getInitializer();
	if (!init) return;
	const classes = minecraftClassesOf(init);

	for (const element of pattern.getElements()) {
		// rest elements leak the vanilla id through untracked keys — skip
		if (element.getDotDotDotToken()) continue;
		const propNode = element.getPropertyNameNode();
		const prop = propNode
			? Node.isStringLiteral(propNode)
				? propNode.getLiteralText()
				: propNode.getText()
			: element.getNameNode().getText();
		for (const cls of classes) {
			if (membersByClass.get(cls)?.has(prop) === false) continue;
			const symbolName = getterSymbolName(cls, prop);
			const local = element.getNameNode().getText();
			const fallback = element.getInitializer();
			edits.push({
				start: element.getStart(),
				end: element.getEnd(),
				text: `[${symbolName}]: ${local}${fallback ? ` = ${fallback.getText()}` : ""}`,
			});
			if (!used.includes(symbolName)) used.push(symbolName);
			break;
		}
	}
}

/**
 * The `@minecraft/server` classes the receiver's type includes. Alias chains
 * of any depth and inline call results resolve through the checker, e.g.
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
