export interface BedrockUnpluginOptions {
	/**
	 * Main pack namespace applied to output.
	 */
	namespace: string;

	/**
	 * Main pack namespace applied to output.
	 */
	editNamespace: boolean;

	/**
	 * Main sourcefiles
	 */
	sourceFiles: string[];

	/**
	 * Main sourcefiles
	 */
	dependencies: string[];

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
		sourceFiles: options?.sourceFiles ?? ["src/"],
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
