import { mkdir, mkdtemp, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { Project } from "ts-morph";
import { afterEach, beforeEach, describe, expect, it } from "vitest";
import { loadDirectory } from "../src/index";

let root: string;

beforeEach(async () => {
	root = await mkdtemp(path.join(tmpdir(), "link-plugin-"));
});

afterEach(async () => {
	// rm with a temp root; recursive handles nested fixtures
	await import("node:fs/promises").then((fs) => fs.rm(root, { recursive: true, force: true }));
});

async function write(relative: string, contents: string): Promise<void> {
	const fullPath = path.join(root, relative);
	await mkdir(path.dirname(fullPath), { recursive: true });
	await writeFile(fullPath, contents);
}

describe("loadDirectory", () => {
	it("loads allowed script files recursively into the project", async () => {
		await write("src/main.js", 'import "@minecraft/server";');
		await write("src/nested/deep.ts", "export const x = 1;");
		await write("src/nested/deeper/util.ts", "export const y = 2;");

		const project = new Project();
		await loadDirectory(root, "src", project);

		const paths = [...project.getSourceFiles().map((f) => f.getFilePath())]
			.map((p) => path.relative(root, p))
			.sort();

		expect(paths).toEqual(
			[
				path.join("src", "main.js"),
				path.join("src", "nested", "deeper", "util.ts"),
				path.join("src", "nested", "deep.ts"),
			].sort(),
		);
	});

	it("skips files with disallowed extensions", async () => {
		await write("src/main.js", "export {};");
		await write("src/manifest.json", "{}");
		await write("src/texture.png", "not a real png");
		await write("src/README.txt", "docs");

		const project = new Project();
		await loadDirectory(root, "src", project);

		const paths = [...project.getSourceFiles().map((f) => f.getFilePath())].map((p) =>
			path.relative(root, p),
		);

		expect(paths).toEqual([path.join("src", "main.js")]);
	});

	it("stores file contents", async () => {
		const contents = 'import { world } from "@minecraft/server";';
		await write("src/main.js", contents);

		const project = new Project();
		await loadDirectory(root, "src", project);

		const file = project.getSourceFile(path.join(root, "src", "main.js"));
		expect(file).toBeDefined();
		expect(file?.getFullText()).toBe(contents);
	});

	it("resolves directories relative to the given root", async () => {
		await write("packs/bp/scripts/main.js", "export {};");

		const project = new Project();
		await loadDirectory(root, "packs/bp/scripts", project);

		const paths = [...project.getSourceFiles().map((f) => f.getFilePath())];
		expect(paths).toHaveLength(1);
		// ts-morph normalizes separators to `/` even on Windows
		expect(paths[0]).toBe(
			path.join(root, "packs", "bp", "scripts", "main.js").replaceAll("\\", "/"),
		);
	});

	it("rejects when the directory does not exist", async () => {
		const project = new Project();

		await expect(loadDirectory(root, "does-not-exist", project)).rejects.toThrow();
		expect(project.getSourceFiles().length).toBe(0);
	});
});
