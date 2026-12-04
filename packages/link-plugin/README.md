# @bedrock-package/unplugin

> [!WARNING]
> This project is not ready for use.

A universal build plugin ([unplugin](https://github.com/unjs/unplugin)) for the
`bedrock-package` pipeline. Works with **Vite, Rollup, Rolldown, webpack,
Rspack, and esbuild** from a single implementation.

## What it does (planned)

- Wrap namespace calls from `@minecraft/server` and `@minecraft/server-ui` with a correction function.
- Emit `constants.ts` from entity/block JSON.

## Usage

```ts vite.config.ts
import { defineConfig } from "vite";
import link from "@bedrock-package/link/vite";

export default defineConfig({
	plugins: [
		link({
			namespace: "my_pack",
			bpRoot: "packs/bp",
			rpRoot: "packs/rp",
		}),
	],
});
```

```js rollup.config.js
import link from "@bedrock-package/link/rollup";

export default {
	input: "packs/bp/scripts/main.js",
	output: { dir: "dist", format: "esm" },
	plugins: [
		link({
			editNamespace: true, // if set to true namespace is required
			namespace: "your-namepsace",
		}),
	],
};
```

Other bundlers import from a matching subpath:

| Bundler  | Import                           |
| -------- | -------------------------------- |
| Rolldown | `@bedrock-package/link/rolldown` |
| webpack  | `@bedrock-package/link/webpack`  |
| Rspack   | `@bedrock-package/link/rspack`   |
| esbuild  | `@bedrock-package/link/esbuild`  |

## Options

| Option          | Default  | Description                            |
| --------------- | -------- | -------------------------------------- |
| `namespace`     | `"main"` | Main pack namespace applied to output. |
| `editNamespace` | `true`   | Whether namespaces will be wrapped.    |

## Development

```sh
pnpm install
pnpm build   # emits ESM + CJS + d.ts into dist/
pnpm dev     # watch mode
pnpm test    # vitest: unit tests + rolldown e2e over test/fixture/
```
