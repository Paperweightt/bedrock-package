# bedrock-package

> [!WARNING]
> This project is NOT ready for use.

---

## Dependencies

- [rclone union](https://rclone.org/)
- [winfsp](https://winfsp.dev/)

---

## Userguide

### Export

Example package.json snippets without bundling depedency packages:

```json package.json
{
  "scripts": {
    "build": "some build script"
    "prepare": "npm run build"
  },
  "files": [
    "packs/rp/"
    "packs/bp/"
  ],
  "exports": {
    ".": {
      "types": "./packs/bp/scripts/main.d.ts",
      "default": "./packs/bp/scripts/main.js"
    }
  }
}
```

Example package.json snippets to export with external dependencies:

```json package.json
{
  "scripts": {
    "build": "some build script"
    "prepare": "npm run build; bdpk libexport -d ./packs/rp/ -d ./packs/bp/ -o ./dist/"
  },
  "files": [
    "dist/packs/rp/"
    "dist/packs/bp/"
  ],
  "exports": {
    ".": {
      "types": "./dist/packs/bp/scripts/main.d.ts",
      "default": "./dist/packs/bp/scripts/main.js"
    }
  }
}
```

### Import

Example command:

```bash
pnpm i @bedrock-package/dependency-test-mcaddon
```

```ts bedrock-package.config.ts
import { build } from "@bedrock-package/build";

await bedrock.build({
	entryPacks: ["./packs/rp/", "./packs/bp/"],
	dependencies: ["@bedrock-package/dependency-test-mcaddon"],
	editNamespace: true, // if set to true namespace is required
	namespace: "your-namepsace",
});
```

---

## Implementation Details

### Building

Imports do not touch the local workspace, they exist in node_modules,
the dev build exist in the com.mojang directory.

Here @bedrock-package/dependency-test-mcaddon consists of a particle and scripts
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

In the dev build each top level folder gets its own node_modules,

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
        │               └── particles/
        │                   └── line.json
        └── manifest.json

```

Here it looks excessively nested but once there is serveral dependencies with their own dependencies
with different versions it makes much more sense, plus a developer _should_ never have to look at it.

The below files either prioritize the main pack or combine together instead of being copied to
node_modules.

- `bp/manifest.json`
- `bp/entity/player.json`
- `rp/biomes_client.json`
- `rp/blocks.json`
- `rp/manifest.json`
- `rp/sounds.json`
- `rp/texts/**/*`
- `rp/textures/item_texture.json`
- `rp/textures/terrain_texture.json`
- `rp/textures/texture_list.json`

### Namespace Editing

Within dependency json files, identifiers are changed
from: <namespace>:<type_id>
to: <main_namespace>:<namespace><version><type_id>

For scripts to work with these, `@bedrock-package/patch-server` is imported,
`@bedrock-package/patch-server` overwrites getters and setters to edit namespaces into the correct ones.

### Treeshaking

Undecided

## Local Development

> [!WARNING]
> Do not use bun (use pnpm, yarn, or npm)

## Features

- [ ] Rename types to use main pack namespace
- [ ] Script namespace calls in external scripts rerout to main pack namspace.
- [ ] Bundling into com.mojang without effecting workspace.
- [ ] Folders per individual imported namespace.
- [ ] Json file merging when required.
