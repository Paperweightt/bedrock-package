# bedrock-package

> [!WARNING]
> This project is not ready for use.

---

## Dependencies

- [rclone union](https://rclone.org/)
- [winfsp](https://winfsp.dev/)

---

## Ideal Work Pipeline

### Validate

Rules added to this are a last resort caused by how scripts reference folder paths.

| Type        | Rule                                      | Example                             |
| ----------- | ----------------------------------------- | ----------------------------------- |
| textures    | textures must be placed in a namespace    | rp/textures/[namspace]/file.png     |
| loot_tables | loot_tables must be placed in a namespace | bp/loot_tables/[namspace]/file.json |

These rules might be ignored in favor of using a @minecraft/server and @minecraft/server-ui wrapper
where it might be more advantagous to move the files and reroute the location through the wrapper.

### Export

Example package.json:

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

Add namespace folders.
For example: bp/entities/duck.json -> bp/entities/[namspace]/duck.json

Create constants.ts file with every block and entity based off of the json files.

### Import

Change identifier namespaces using patches or copy to a bedrock_modules folder.

Add the namespace to a js file and replace @minecraft/server and @minecraft/server-ui with
@bedrock-package/server and @bedrock-package/server-ui wrappers in the output javascript files
to fix entity and block namespace references.

### Build

Merge packs together in the dist or com.mojang.
Use [rclone union](https://rclone.org/) and [winfsp](https://winfsp.dev/) for copying packs together.
Prioritize the source file but in the below cases merge the lang/json files.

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

### Treeshaking

construct dependency tree
remove unused files

---

## Local Development

> [!WARNING]
> Do not use bun (use pnpm, yarn, or npm)

## Features

- [ ] Rename types to use main pack namespace
- [ ] Script namespace calls in external scripts rerout to main pack namspace.
- [ ] Bundling into com.mojang without effecting workspace.
- [ ] Folders per individual imported namespace.
- [ ] Json file merging when required.
