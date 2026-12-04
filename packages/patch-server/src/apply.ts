import type { Patch } from "./patches";

const PATCHED = Symbol("sapi-server:patched");

interface PatchableTarget {
	prototype: Record<string, unknown>;
}

/**
 * Wrap every patched member:
 * - arg patches (default): string arguments in the id slot are corrected
 *   before the original implementation runs.
 * - getter patches: the returned value is restored to the original
 *   namespace the calling script expects.
 *
 * Safe to call multiple times: already-patched members are skipped, and
 * missing classes/members (older runtime versions) are ignored.
 */
export function applyPatches(
	api: Record<string, unknown>,
	patches: readonly Patch[],
	correct: (id: string) => string,
	restore: (id: string) => string,
): void {
	for (const patch of patches) {
		const Ctor = api[patch.cls] as PatchableTarget | undefined;
		if (!Ctor) continue;

		const target = (patch.static ? Ctor : Ctor.prototype) as Record<string, unknown>;

		if (patch.kind === "getter") {
			applyGetterPatch(target, patch, restore);
			continue;
		}

		applyArgPatch(target, patch, correct);
	}
}

function applyArgPatch(
	target: Record<string, unknown>,
	patch: Patch,
	correct: (id: string) => string,
): void {
	const original = target[patch.member];
	if (typeof original !== "function") return;
	if (PATCHED in original) return;

	const { param, prop } = patch;
	const wrapped = function (this: unknown, ...args: unknown[]): unknown {
		const value = args[param];
		if (typeof value === "string") {
			args[param] = correct(value);
		} else if (prop !== undefined && typeof value === "object" && value !== null) {
			const id = (value as Record<string, unknown>)[prop];
			if (typeof id === "string") {
				(value as Record<string, unknown>)[prop] = correct(id);
			}
		}
		return (original as (...a: unknown[]) => unknown).apply(this, args);
	};
	(wrapped as unknown as Record<PropertyKey, unknown>)[PATCHED] = true;

	target[patch.member] = wrapped;
}

/**
 * Getters may be defined on the class itself or inherited — walk the
 * prototype chain for the nearest owning descriptor.
 */
function findPropertyDescriptor(
	target: Record<string, unknown>,
	member: string,
): PropertyDescriptor | undefined {
	let cursor: Record<string, unknown> | null = target;
	while (cursor !== null) {
		const descriptor = Object.getOwnPropertyDescriptor(cursor, member);
		if (descriptor !== undefined) return descriptor;
		cursor = Object.getPrototypeOf(cursor) as Record<string, unknown> | null;
	}
	return undefined;
}

function applyGetterPatch(
	target: Record<string, unknown>,
	patch: Patch,
	restore: (id: string) => string,
): void {
	const descriptor = findPropertyDescriptor(target, patch.member);
	if (descriptor?.get === undefined) return;
	const originalGet = descriptor.get;
	if (PATCHED in originalGet) return;

	const wrappedGet = function (this: unknown): unknown {
		const value = (originalGet as () => unknown).call(this);
		return typeof value === "string" ? restore(value) : value;
	};
	(wrappedGet as unknown as Record<PropertyKey, unknown>)[PATCHED] = true;

	Object.defineProperty(target, patch.member, {
		...descriptor,
		get: wrappedGet,
	});
}
