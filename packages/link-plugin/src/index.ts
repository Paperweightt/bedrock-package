import { readdir, readFile } from "node:fs/promises";
import path from "node:path";
import type { Thenable, UnpluginInstance, UnpluginOptions } from "unplugin";
import { createUnplugin } from "unplugin";
import { Project } from "yuku";
import { applyArgPatches, RUNTIME_MODULE, runtimeSource } from "./patch";
import type { BedrockUnpluginOptions } from "./types";
import { resolveOptions } from "./types";

/**
 * Baseplate for the bedrock-package build pipeline.
 *
 * TODO:
 * - wrap namespace calls from `@minecraft/server` and `@minecraft/server-ui`
 *   with `correctNamespace`
 * TODO:
 * - use globs providided from resolved.sourceFiles
 */

const ALLOWED_EXTENSIONS = /\.(ts|js|d\.ts)$/;

interface TransformResult {
	code: string;
	map?: null;
}

export const unpluginFactory = (
	options: BedrockUnpluginOptions = {} as BedrockUnpluginOptions,
): UnpluginOptions => {
	const resolved = resolveOptions(options);
	const project = new Project();
	let root = resolved.root;

	return {
		name: "link-bedrock-package",
		vite: {
			configResolved(config): void {
				root = config.root;
			},
		},
		webpack(compiler): void {
			if (compiler.options.context) {
				root = compiler.options.context;
			}
		},

		async buildStart(): Promise<void> {
			await Promise.all([
				loadDirectory(root, "node_modules/@minecraft/server", project),
				loadDirectory(root, "src", project),
				...resolved.dependencies.map((dependency) => {
					const fullPath = path.join("node_modules", dependency);
					return loadDirectory(root, fullPath, project);
				}),
			]);
		},

		watchChange(id, { event }): void {
			const normalizedPath = path.resolve(id);

			// Only process files inside your watched scope with allowed extensions
			if (!ALLOWED_EXTENSIONS.test(normalizedPath)) return;

			if (event === "delete") {
				project.delete(normalizedPath);
				return;
			}

			async (): Promise<void> => {
				const contents = await readFile(normalizedPath);
				project.set(normalizedPath, contents);
			};
		},

		resolveId(id: string): string | null {
			if (id === RUNTIME_MODULE) return RUNTIME_MODULE;
			return null;
		},

		load(id: string): string | null {
			if (id === RUNTIME_MODULE) return runtimeSource(resolved.namespace);
			return null;
		},

		transformInclude(id: string): boolean | null | undefined {
			// never touch virtual modules or declaration files
			if (id.startsWith("\0") || id.endsWith(".d.ts")) return false;
			return ALLOWED_EXTENSIONS.test(id);
		},

		transform(code: string, id: string): Thenable<TransformResult> {
			const file = project.set(id, code);
			file.reanalyze();
			const patched = applyArgPatches(file);
			if (patched === null) return { code, map: null };
			return {
				code: `import { correctNamespace } from "${RUNTIME_MODULE}";\n${patched}`,
				map: null,
			};
		},
	};
};

export async function loadDirectory(root: string, dir: string, project: Project): Promise<void> {
	const entries = await readdir(path.resolve(root, dir), { recursive: true, withFileTypes: true });

	await Promise.all(
		entries
			.filter((entry) => entry.isFile() && ALLOWED_EXTENSIONS.test(entry.name))
			.map(async (entry) => {
				const fullPath = path.join(entry.parentPath, entry.name);
				const contents = await readFile(fullPath);
				project.set(fullPath, contents);
			}),
	);
}

type Unplugin = UnpluginInstance<BedrockUnpluginOptions | undefined>;

export const unplugin: Unplugin = /* #__PURE__ */ createUnplugin(unpluginFactory);

// biome-ignore lint: plugin export
export default unplugin;
