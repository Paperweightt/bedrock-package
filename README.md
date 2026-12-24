# bedrock-package

> [!WARNING]
> This project is NOT ready for use, nor is it actually downloadable.

---

## User Guide

### Download

```bash
pnpm i -d @bedrock-package/link
```

### Importing Dependencies

Example dependency:

```bash
pnpm i @bedrock-package/dependency-test-mcaddon
```

Example esbuild config:

<!-- biome-ignore format: <personal tab size preference> -->
```ts esbuild.mjs
import * as esbuild from "esbuild";
import link from "@bedrock-package/link/esbuild";

await esbuild.build({
    entryPoints: ["src/main.ts"],
    outfile: "bp/scripts/main.js",
    bundle: true,
    minify: true,
    platform: "node",
    format: "esm",
    plugins: [
        link({
            editNamespace: true,
            namespace: "your-namepsace",
        }),
    ],
});
```

### Exporting as Dependency

Example `package.json` snippets:

Remember to exclude any dist files.
Bedrock Package expects typescript files and a path to each resource and behavior folder.

<!-- biome-ignore format: <personal tab size preference> -->
```json package.json
{
    "exports": {
        ".": "./src/main.ts"
    },
    "files": [
        "packs/rp/",
        "packs/bp/",
        "src",
        "!packs/bp/src"
    ]
}
```

### Validate Export

Rules added to this are a last resort caused by how scripts reference folder paths.

| Type        | Rule                                      | Example                             |
| ----------- | ----------------------------------------- | ----------------------------------- |
| textures    | textures must be placed in a namespace    | rp/textures/[namspace]/file.png     |
| loot_tables | loot_tables must be placed in a namespace | bp/loot_tables/[namspace]/file.json |


Ideally path resolving will take place with per dependency
path modification wrappers so export validation wont be necessary.

---

## Implementation Details

### Building

Imports do not touch the local workspace

Here `@bedrock-package/dependency-test-mcaddon` consists of a particle and scripts
to manipulate the particle.

```
project/
├── packs/
│   ├── BP/
│   │   │── scripts/
│   │   │   └── main.js
│   │   └── manifest.json
│   └── RP/
│       └── manifest.json
├── src/
│   └── main.ts
├── esbuild.config.mjs
└── node_modules/
    └── @bedrock-package/
        └── dependecy-test-mcaddon/
            └── packs/
                ├── BP/
                │   ├── scripts/
                │   │   └── main.js
                │   └── manifest.json
                ├── RP/
                │   ├── particles/
                │   │   └── line.json
                │   └── manifest.json
                ├── package.json
                └── README.md
```

In the dev build each top level folder gets its own node_modules.
This would exist in the com.mojang.

```
com.mojang/
├── development_resource_packs/
│   └── your-bp-pack/
│       ├── scripts/
│       │   └── main.js
│       └── manifest.json
└── development_behavior_packs/
    └── your-rp-pack/
        ├── particles/
        │   └── node_modules/
        │       └── @bedrock-package/
        │           └── dependecy-test-mcaddon/
        │               └── line.json
        └── manifest.json

```

Here it looks excessively nested but once there is serveral dependencies with their own dependencies
with different versions it makes much more sense, plus a developer _should_ never have to look at it.

### Namespace Resolving

During build to com.mojang json file dependency identifiers are changed
from `<namespace>:<type_id>` to `<main_namespace>:<namespace>__<type_id>`.

Duplicate dependency namespaces have a `_<index>` added onto the namespace.
`<main_namespace>:<namespace>_<index>__<type_id>`

The `@bedrock-package/link` plugin wraps getters and function parameters for scripts to work with
the original correct dependency namespaces.

## Timeline

### MVP

Only some json files, only some api references.

- [ ] json
  - [x] dependency json namespace resolver framework
  - [ ] dependency json merger
  - [ ] importing dependencies with dependencies

- [x] scripts
  - [x] plugin to wrap namespaces at runtime (partially working)

- [ ] dist
  - [x] project output to com.mojang
  - [ ] project out as zip
  - [ ] out to any folder


### Full support for all namespaces.

- [ ] strict marketplace compliancy

- [ ] json namespace resolver (zig)
  - [ ] dependency namespace resolver batch testing
  - [ ] molang lexer for replacing q.property
  - [ ] command lexer for type references, sounds, localization names, animations, ect.
  - [ ] rawtext parser for localization names
  - [ ] runtime namespace wrapper per dependency to allow for texture and loot_table paths
  - [ ] json walker fallback with warning

- [ ] script namespace resolver (typescript)
  - [ ] runtime tester
  - [ ] quick molang lexer for replacing q.property
  - [ ] quick command lexer for type references, sounds, localization names, animations, ect.
  - [ ] quick rawtext parser for localization names

### Finishing touches

- [ ] json treeshaking
- [ ] exclude json configuration
- [ ] regolith filters support

## Similar Projects

- [Rubedo](https://git.pokebedrock.com/pokebedrock/rubedo) A fast, lightweight, versatile MCBE addon linker.
