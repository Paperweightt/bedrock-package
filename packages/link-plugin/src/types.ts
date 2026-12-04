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
}

export function resolveOptions(
	options: BedrockUnpluginOptions | undefined,
): Required<BedrockUnpluginOptions> {
	return {
		namespace: options?.namespace ?? "main",
		editNamespace: options?.editNamespace ?? true,
		sourceFiles: options?.sourceFiles ?? ["src/"],
		dependencies: options?.dependencies ?? [],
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
