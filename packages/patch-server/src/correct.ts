/**
 * Namespaced-id correction.
 *
 * Forward (write path) rules — applied idempotently:
 * - no prefix          -> "<namespace>:<id>"   (pack-local id)
 * - "<namespace>:..."  -> unchanged            (already corrected)
 * - vanilla namespace  -> unchanged            ("minecraft:...", ...)
 * - other prefix       -> "<namespace>:<id>"   (rerouted from a dependency pack)
 *
 * Reverse (read path): every forward correction is recorded as a
 * corrected -> original pair. `restore()` returns the original for ids the
 * script itself put in; unknown ids (including main-namespace ids the main
 * pack owns) pass through untouched.
 *
 * The wrapper is inert until a namespace is configured, so importing it
 * never changes behavior by accident.
 */

let namespace = "";

const VANILLA_NAMESPACES = new Set(["minecraft"]);

/** corrected id -> original id, populated by forward corrections. */
const originals = new Map<string, string>();

export function configureNamespace(ns: string): void {
	namespace = ns;
}

export function getNamespace(): string {
	return namespace;
}

export function correctNamespace(id: string): string {
	if (namespace === "") return id;

	const i = id.indexOf(":");
	if (i === -1) {
		const corrected = `${namespace}:${id}`;
		originals.set(corrected, id);
		return corrected;
	}

	const prefix = id.slice(0, i);
	if (prefix === namespace || VANILLA_NAMESPACES.has(prefix)) return id;

	const corrected = `${namespace}:${id.slice(i + 1)}`;
	originals.set(corrected, id);
	return corrected;
}

/**
 * Reverse an id that came OUT of the game back to the form the calling
 * script expects. Only exact pairs recorded by forward corrections are
 * reversed — anything unknown (including the main pack's own ids) is
 * returned unchanged.
 */
export function restore(id: string): string {
	return originals.get(id) ?? id;
}
