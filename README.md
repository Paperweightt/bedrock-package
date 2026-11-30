# bedrock-package

> [!WARNING]
> This project is not ready for use.

---

## External Dependencies

- [rclone union](https://rclone.org/)
- [winfsp](https://winfsp.dev/)

---

## Ideal Pipeline

### Validate

Rules added to this are a last resort caused by how scripts reference folder paths.

| Type        | Rule                                      | Example                             |
| ----------- | ----------------------------------------- | ----------------------------------- |
| textures    | textures must be placed in a namespace    | rp/textures/[namspace]/file.png     |
| loot_tables | loot_tables must be placed in a namespace | bp/loot_tables/[namspace]/file.json |

These rules might be ignored in favor of using a @minecraft/server and @minecraft/server-ui wrapper
where it might be more advantagous to move the files and reroute the location through the wrapper.

### Export

```json package.json
"scripts": {
  "build": "some build script"
  "prepare": "npm run build; bedp prepare -b packs/bp -r packs/rp -s dist/scripts/main.js"
}
```
In the future switch out the command for bundler plugin based integration.

Add namespace folders.
For example: bp/entities/duck.json -> bp/entities/[namspace]/duck.json

### Import

Change identifier namespaces using patches or cooy to a bedrock_modules folder.

Add the namespace to a js file and replace @minecraft/server and @minecraft/server-ui with
@bedrock-package/server and @bedrock-package/server-ui wrappers in the output javascript files
to fix entity and block namespace references.

### Build

Merge packs together in the dist or com.mojang.
Use [rclone union](https://rclone.org/) and [winfsp](https://winfsp.dev/) for copying packs together.
Prioritize the source file but in the below cases merge the json files.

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
