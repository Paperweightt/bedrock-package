export interface BedrockUnpluginOptions {
	/**
	 * Main pack namespace applied to output.
	 */
	namespace?: string;

	/**
	 * Enable script namespace editing.
	 */
	editNamespace?: boolean;

	/**
	 * Dependencies from node_modules/
	 */
	dependencies?: string[];

	/**
	 * Project root that `sourceFiles`, `dependencies`, and `@minecraft/server`
	 * resolve against. Framework integrations detect this themselves; raw
	 * bundlers have no such hook.
	 */
	root?: string;
}

export function resolveOptions(
	options: BedrockUnpluginOptions | undefined,
): Required<BedrockUnpluginOptions> {
	return {
		namespace: options?.namespace ?? "main",
		editNamespace: options?.editNamespace ?? true,
		dependencies: options?.dependencies ?? [],
		root: options?.root ?? process.cwd(),
	};
}

/**
 * Correction function the generated wrappers call through,
 * so namespace calls resolve against the main pack namespace.
 */
export function correctNamespace(
	fn: (...args: unknown[]) => unknown,
): (...args: unknown[]) => unknown {
	return fn;
}
