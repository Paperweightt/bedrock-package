/**
 * Generates `src/patches.ts` — the manifest of @minecraft/server members
 * whose parameters sit in namespaced-id slots.
 *
 * Detection:
 * 1. Union slots  — parameters typed `<OpaqueType> | string` where the opaque
 *    arm is a class declared in the .d.ts (EntityType, BlockType, ...).
 *    Text-carrying unions are excluded via SKIP (RawMessage is a type alias,
 *    so it never matches the class allowlist in the first place).
 * 2. Registry get — static `get(typeName: string)` methods on `*Types`
 *    registry classes (EntityTypes.get, BlockTypes.get, ...).
 * 3. Extras — curated plain-string id methods (triggerEvent, playAnimation),
 *    emitted only when the member exists on the class.
 *
 * Run with: pnpm generate   (node >= 24 runs TS natively)
 */

import { readFileSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import ts from "typescript";

interface Patch {
	cls: string;
	member: string;
	param: number;
	static?: boolean;
	/** When set, the parameter is an object and the id lives at args[param][prop]. */
	prop?: string;
	/** arg (write path, default) or getter (read path, no param). */
	kind?: "arg" | "getter";
}

const require = createRequire(import.meta.url);

const pkgJsonPath = require.resolve("@minecraft/server/package.json");
const pkg = JSON.parse(readFileSync(pkgJsonPath, "utf8")) as {
	version: string;
};
const dtsPath = join(dirname(pkgJsonPath), "index.d.ts");

const source = ts.createSourceFile(
	dtsPath,
	readFileSync(dtsPath, "utf8"),
	ts.ScriptTarget.Latest,
	/* setParentNodes */ true,
);

/** Opaque id types that must never be treated as ids when unioned with string. */
const SKIP = new Set(["Entity", "Player", "Block", "ItemStack", "ScoreboardIdentity"]);

/** Classes whose string parameters are not namespaced content ids at all. */
const EXCLUDED_CLASSES = new Set(["Scoreboard", "ScoreboardObjective", "WorldClock"]);

/** Curated plain-string id slots (member existence is verified before emitting). */
const EXTRAS: Patch[] = [
	{ cls: "Entity", member: "triggerEvent", param: 0 },
	{ cls: "Entity", member: "playAnimation", param: 0 },
	{ cls: "BlockComponentRegistry", member: "registerCustomComponent", param: 0 },
	{ cls: "ItemComponentRegistry", member: "registerCustomComponent", param: 0 },
	{ cls: "CustomCommandRegistry", member: "registerEnum", param: 0 },
	// command name lives inside the descriptor object
	{ cls: "CustomCommandRegistry", member: "registerCommand", param: 0, prop: "name" },
];

/**
 * Curated output slots: readonly members that carry a namespaced id.
 * Emitted as getter patches (read path). Detection is curated on purpose —
 * blanket readonly-string detection catches non-id strings
 * (localizationKey, config fields) where restore() would be a no-op anyway.
 */
const GETTER_EXTRAS: Patch[] = [
	{ cls: "Entity", member: "typeId", param: 0, kind: "getter" },
	{ cls: "Block", member: "typeId", param: 0, kind: "getter" },
	{ cls: "ItemStack", member: "typeId", param: 0, kind: "getter" },
	{ cls: "EntityType", member: "id", param: 0, kind: "getter" },
	{ cls: "BlockType", member: "id", param: 0, kind: "getter" },
	{ cls: "ItemType", member: "id", param: 0, kind: "getter" },
	{ cls: "BiomeType", member: "id", param: 0, kind: "getter" },
	{ cls: "DimensionType", member: "id", param: 0, kind: "getter" },
	{ cls: "EffectType", member: "id", param: 0, kind: "getter" },
	{ cls: "EnchantmentType", member: "id", param: 0, kind: "getter" },
];

// --- pass 1: collect every class name (the opaque-type allowlist) ---

const classNames = new Set<string>();
const classes = new Map<string, ts.ClassDeclaration>();

for (const statement of source.statements) {
	if (ts.isClassDeclaration(statement) && statement.name) {
		classNames.add(statement.name.text);
		classes.set(statement.name.text, statement);
	}
}

// --- pass 2: scan members for id slots ---

const seen = new Set<string>();
const found: Patch[] = [];

function push(patch: Patch): void {
	const key = `${patch.cls}.${patch.member}:${patch.kind ?? "arg"}:${patch.param}:${patch.static === true ? "s" : ""}:${patch.prop ?? ""}`;
	if (seen.has(key)) return;
	seen.add(key);
	found.push(patch);
}

function isIdSlot(typeNode: ts.TypeNode | undefined): boolean {
	if (!typeNode) return false;
	const parts = ts.isUnionTypeNode(typeNode) ? typeNode.types : [typeNode];

	let hasString = false;
	let hasOpaque = false;
	for (const part of parts) {
		if (part.kind === ts.SyntaxKind.StringKeyword) {
			hasString = true;
		} else if (
			ts.isTypeReferenceNode(part) &&
			ts.isIdentifier(part.typeName) &&
			classNames.has(part.typeName.text) &&
			!SKIP.has(part.typeName.text)
		) {
			hasOpaque = true;
		}
	}
	return hasString && hasOpaque;
}

for (const [cls, declaration] of classes) {
	if (EXCLUDED_CLASSES.has(cls)) continue;
	const isRegistry = cls.endsWith("Types");

	for (const member of declaration.members) {
		const memberName = member.name;
		if (memberName === undefined || !ts.isIdentifier(memberName)) continue;

		if (!ts.isMethodDeclaration(member)) continue;

		const isStatic = member.modifiers?.some((m) => m.kind === ts.SyntaxKind.StaticKeyword) ?? false;

		// registry statics: get(typeName: string)
		if (isRegistry && isStatic && memberName.text === "get") {
			const first = member.parameters[0];
			if (first?.type?.kind === ts.SyntaxKind.StringKeyword) {
				push({ cls, member: memberName.text, param: 0, static: true });
				continue;
			}
		}

		// union slots: <OpaqueType> | string
		member.parameters.forEach((parameter, index) => {
			if (isIdSlot(parameter.type)) {
				push({ cls, member: memberName.text, param: index, static: isStatic });
			}
		});
	}
}

// --- pass 3: curated extras (only when the member actually exists) ---

for (const extra of [...EXTRAS, ...GETTER_EXTRAS]) {
	const declaration = classes.get(extra.cls);
	if (!declaration) continue;
	const exists = declaration.members.some(
		(member) =>
			(ts.isMethodDeclaration(member) || ts.isPropertyDeclaration(member)) &&
			member.name !== undefined &&
			ts.isIdentifier(member.name) &&
			member.name.text === extra.member,
	);
	if (exists) push(extra);
}

found.sort(
	(a, b) => a.cls.localeCompare(b.cls) || a.member.localeCompare(b.member) || a.param - b.param,
);

// --- emit ---

const body = found
	.map(
		(p) =>
			`\t{ cls: "${p.cls}", member: "${p.member}", param: ${p.param}${p.kind !== undefined ? `, kind: "${p.kind}"` : ""}${p.static === true ? ", static: true" : ""}${p.prop !== undefined ? `, prop: "${p.prop}"` : ""} },`,
	)
	.join("\n");

const output = `/**
 * Generated by \`scripts/generate.ts\` from \`@minecraft/server@${pkg.version}\`. Do not edit.
 *
 * Each patch names a class member whose parameter sits in an id slot:
 * either a union with \`string\` plus an opaque type (EntityType, BlockType, ...)
 * detected in the .d.ts, or a curated plain-string id method.
 */

export interface Patch {
	/** Class declared by @minecraft/server that owns the member. */
	cls: string;
	/** Member name on the class (prototype method, or static method). */
	member: string;
	/** Index of the id parameter (unused for getter patches). */
	param: number;
	/** True when the member is a static method. */
	static?: boolean;
	/** When set, the parameter is an object and the id lives at args[param][prop]. */
	prop?: string;
	/** arg (write path, default) or getter (read path, no param). */
	kind?: "arg" | "getter";
}

export const patches: Patch[] = [
${body}
];
`;

writeFileSync(new URL("../src/patches.ts", import.meta.url), output);

const instanceCount: number = found.filter((p: Patch) => p.static !== true).length;
const staticCount: number = found.filter((p: Patch) => p.static === true).length;
console.log(
	`patches.ts written: ${found.length} patches (${instanceCount} prototype, ${staticCount} static) from @minecraft/server@${pkg.version}`,
);
