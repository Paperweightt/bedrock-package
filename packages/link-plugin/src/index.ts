import { readdir, readFile } from "node:fs/promises";
import path from "node:path";
import { Project } from "ts-morph";
import type { Thenable, UnpluginInstance, UnpluginOptions } from "unplugin";
import { createUnplugin } from "unplugin";
import { applyArgPatches, applyGetterPatches, RUNTIME_MODULE, runtimeSource } from "./patch";import type { BedrockUnpluginOptions } from "./types";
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
	// A real-filesystem project so the checker resolves `@minecraft/server`
	// declarations from node_modules for type-based receiver matching.
	const project = new Project({ compilerOptions: { allowJs: true } });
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
				const file = project.getSourceFile(normalizedPath);
				if (file) project.removeSourceFile(file);
				return;
			}

			void readFile(normalizedPath, "utf8").then((contents) => {
				project.createSourceFile(normalizedPath, contents, { overwrite: true });
			});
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
			const file = project.createSourceFile(id, code, { overwrite: true });
			// getters first so arg wraps wrap the already-rerouted reads
			const usedSymbols: string[] = [];
			const getterPatched = applyGetterPatches(file, usedSymbols);
			const argPatched = applyArgPatches(file);
			// the runtime module installs the symbol accessors, so every file
			// importing @minecraft/server pulls it in — prepending puts its
			// execution before user code reads any getter
			const importsServer =
				file.getImportDeclaration((d) => d.getModuleSpecifierValue() === "@minecraft/server") !==
				undefined;
			if (argPatched === null && getterPatched === null && !importsServer) {
				return { code, map: null };
			}
			const names = ["correctNamespace", ...usedSymbols].join(", ");
			return {
				code: `import { ${names} } from "${RUNTIME_MODULE}";\n${argPatched ?? getterPatched ?? code}`,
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
				const contents = await readFile(fullPath, "utf8");
				project.createSourceFile(fullPath, contents, { overwrite: true });
			}),
	);
}

type Unplugin = UnpluginInstance<BedrockUnpluginOptions | undefined>;

export const unplugin: Unplugin = /* #__PURE__ */ createUnplugin(unpluginFactory);

// biome-ignore lint: plugin export
export default unplugin;
