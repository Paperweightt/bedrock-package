# bedrock-package

> [!WARNING]
> This project is NOT ready for use.

---

## User Guide

### Download

```bash
pnpm i -G @bedrock-package/cli
```

### Importing Dependencies

Example command:

```bash
pnpm i @bedrock-package/dependency-test-mcaddon
```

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
            entryPacks: ["./packs/rp/", "./packs/bp/"],
            dependencies: ["@bedrock-package/dependency-test-mcaddon"],
            editNamespace: true, // if set to true namespace is required
            namespace: "your-namepsace",
        }),
    ],
});
```

### Exporting as Dependency

Example `package.json` snippets without bundling depedency packages:

```json package.json
{
    "scripts": {
        "build": "some build script",
        "prepare": "npm run build"
    },
    "files": ["packs/rp/", "packs/bp/"],
    "exports": {
        ".": {
            "types": "./packs/bp/scripts/main.d.ts",
            "default": "./packs/bp/scripts/main.js"
        }
    }
}
```

Example `package.json` snippets to export with external dependencies:

```json package.json
{
    "scripts": {
        "build": "some build script",
        "prepare": "npm run build; bpkg libexport ./bedrock-package.config.ts"
    },
    "files": ["dist/packs/rp/", "dist/packs/bp/"],
    "exports": {
        ".": {
            "types": "./dist/packs/bp/scripts/main.d.ts",
            "default": "./dist/packs/bp/scripts/main.js"
        }
    }
}
```


### Validate Export

Rules added to this are a last resort caused by how scripts reference folder paths.

| Type        | Rule                                      | Example                             |
| ----------- | ----------------------------------------- | ----------------------------------- |
| textures    | textures must be placed in a namespace    | rp/textures/[namspace]/file.png     |
| loot_tables | loot_tables must be placed in a namespace | bp/loot_tables/[namspace]/file.json |

---

## Implementation Details

### Building

Imports do not touch the local workspace, they exist in node_modules,
the dev build exist in the com.mojang directory.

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

The below files/folders have their own special rules.

Merge Files:

- `BP/entity/player.json`
- `BP/functions/tick.json`
- `RP/biomes_client.json`
- `RP/blocks.json`
- `RP/entity/player.entity.json`
- `RP/sounds.json`
- `RP/sounds/sound_definitions.json`
- `RP/texts/**/*`
- `RP/texts/languages.json`
- `RP/textures/item_texture.json`
- `RP/textures/terrain_texture.json`
- `RP/textures/texture_list.json`

Merge Directories without extra nesting:

- `RP/textures/**/*{.texture_set.json, .png}`
- `RP/loot_tables/**/*.json`

Desicion pending:

- `RP/ui/_global_variables.json`
- `RP/ui/_ui_defs.json`

### Namespace Editing

During build to com.mojang json file dependency identifiers are changed
from `<namespace>:<type_id>` to `<main_namespace>:<namespace>__<type_id>`.

Duplicate dependency namespaces have a `_<index>` added onto the namespace.
`<main_namespace>:<namespace>_<index>__<type_id>`

The `@bedrock-package/link` plugin wraps getters and setters for scripts to work with
the original correct dependency namespaces.

### Treeshaking

Undecided

## Local Development

> [!WARNING]
> Do not use bun (use pnpm, yarn, or npm)

### Timeline

- [ ] namespace wrapping plugin
- [ ] project linking to com.mojang
- [ ] exporting projects with dependencies
- [ ] export validation
