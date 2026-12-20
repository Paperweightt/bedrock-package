# Namespace Types

## Namespace Formats

- Dot Seperated

`geometry.namespace.*`
`animation.namespace.*`
`controller.animation.namespace.*`
`controller.render.namespace.*`

- TypeId

`namespace:*`

- Localization

`item.namespace:*`
`entity.namespace:*`
`namespace.*`

- Paths

Files that are referenced by path instead of name.
Examples include: textures, loot_tables, mcfunctions, ect.

- Ui

`namespace@*`

- String

Examples include: terrain_texture, flipbook_textures

- None

No external references, excluding ids referenced by the minecrafts engine.

## Namespace Declaration Files

| [Note] Type entries * prefixed require further research.

.json file extensions are written as recommended by [Bedrock Wiki](https://wiki.bedrock.dev/documentation/pack-structure),
buy it should be noted that any .json extension _should_ work.


| Type                 | Id Format     | Path                                                                    | Script Referenced |
| -------------------- | ------------- | ----------------------------------------------------------------------- | ----------------- |
| *Aim Assist          |               | `bp/aim_assist/presets/**/*.json`                                       |                   |
| Animation Controller | Dot Seperated | `{bp,rp}/animation_controllers/**/*.ac.json`                            | Yes               |
| Animation            | Dot Seperated | `{bp,rp}/animation/**/*.animations.json`                                | Yes               |
| *Biome               |               | `bp/biomes/**/*.biome.json`                                             | Yes               |
| Bocks                | TypeId        | `bp/blocks/**/*.json`                                                   | Yes               |
| *Cameras             |               | `bp/cameras/presets/*.json`                                             |                   |
| Dialogue             | TypeId        | `bp/dialogue/**/*.json`                                                 | .runCommand       |
| *Dimension           | TypeId        | `bp/dimension/**/*.dimension.json`                                      | Yes               |
| Entities             | TypeId        | `bp/entities/**/*.se.json`                                              | Yes               |
| *Feature Rules       |               | `bp/feature_rules/**/*.json`                                            |                   |
| Functions            | Path          | `bp/functions/**/*.mcfunction`                                          | .runCommand       |
| Items                | TypeId        | `bp/items/**/*.item.json`                                               | Yes               |
| Loot Table           | Path          | `bp/loot_tables/**/*.loot.json`                                         | Yes               |
| Recipe               | TypeId        | `bp/recipes/**/*.recipe.json`                                           | No                |
| Scripts              | Path          | Determined by `bp/manifest.json`                                        | Yes               |
| Shapes               | TypeId        | `bp/shapes/**/*.json`                                                   | No                |
| Spawn Rules          | TypeId        | `bp/spawn_rules/**/*.json`                                              |                   |
| Structures           | Path          | `bp/structures/<namespace>/**/*.mcstructure`                            | Yes               |
| *Trading             | Path          | `bp/trades/**/*.json`                                                   |                   |
| *Economy Trading     | Path          | `bp/trades/**/*.json ` (recommend `bp/trades/economy_trades/**/*.json`) |                   |
| *Atmospherics        | TypeId        | `rp/atmospherics/**/*.json`                                             |                   |
| Attachable           | TypeId        | `rp/attachables/**/*.attachable.json`                                   | No                |
| *Biomes              | TypeId        | `rp/attachables/**/*.client_biome.json`                                 | No                |
| Block Culling        | TypeId        | `rp/block_culling/**/*.json`                                            | No                |
| Color Grading        | TypeId        | `rp/color_grading/**/*.json`                                            | No                |
| Entity               | TypeId        | `rp/entity/**/*.ce.json`                                                | Yes               |
| Fog                  | TypeId        | `rp/fogs/**/*.json`                                                     | .runCommand       |
| *Lighting            | TypeId        | `rp/lighting/**/*.json`                                                 |                   |
| *Materials           |               | `rp/materials/**/*.material`                                            | No                |
| Models               | Dot Seperated | `rp/{blocks/entity}/**/*.geo.json`                                      | No                |
| Particles            | TypeId        | `rp/particles/**/*.particles.json`                                      | Yes               |
| Render Controller    | Dot Seperated | `rp/render_controllers/**/*.rc.json`                                    | No                |
| Sounds               | Path          | `rp/sounds/**/*.{fsb,mp3,ogg,wav}`                                      | No                |
| Texture              | Path          | `rp/textures/{blocks,entity,items,particle}/**/*.png`                   | Yes               |
| Texture Cubemap      | Path          | `rp/textures/environtment/overworld_cubemap/cubemap_[0-5].png`          | Yes               |
| Ui                   | Ui            | `rp/ui/**/*.json`                                                       | No                |
| Font                 |               | `rp/font/**/*.{png,ttf}`                                                |                   |


## Multi Namespace Declaration Files

| Type                      | Id Format     | Path                                         | Script Referenced |
| ------------------------- | ------------- | -------------------------------------------- | ----------------- |
| Contents                  | None          | `{bp,rp}/contents.json`                      | No                |
| *Item Catalog             |               | `bp/item_catalog/crafting_item_catalog.json` |                   |
| Tick                      |               | `bp/functions/tick.json`                     | No                |
| Sound Definitions         | Dot Seperated | `bp/sounds/sound_definitions.json`           |                   |
| Language Definitions      | None          | `bp/texts/languages.json`                    |                   |
| Language Names            | None          | `bp/texts/language_name.json`                | No                |
| Language Localization Map | Localization  | `bp/texts/*.lang`                            | Yes               |
| *Global Pbr               |               | `rp/pbr/global.json`                         |                   |
| *Global Shadows           |               | `rp/shadows/global.json`                     |                   |
| *Music Definitions        | String        | `rp/sounds/music_definitions.json`           |                   |
| *Sound Definitions        | Dot Seperated | `rp/sounds/sound_definitions.json`           |                   |
| *Flipbook Textures        | String        | `rp/textures/flipbook_textures.json`         | No                |
| Item Textures             | String        | `rp/textures/item_texture.json`              | No                |
| Terrain Texture           | String        | `rp/textures/terrain_texture.json`           | No                |
| Texture List              | None          | `rp/textures/textures_list.json`             | No                |
| Sounds                    | None          | `rp/sounds.json`                             | Yes               |
| *Splashes                 |               | `rp/splashes.json`                           |                   |
| *Font Metadata            |               | `rp/font/font_metadata.json`                 |                   |
| *Ui Global Variables      |               | `rp/ui/_global_variables.json`               | No                |
| *Ui Definitions           |               | `rp/ui/_ui_defs.json`                        | No                |


## Unique Cases

*`bp/worldgen/{processors,structure_sets,structures,template_pools}/**/*.json`

*`rp/water/example_water.json`
*`rp/loading_messages.json`

`{bp,rp}/pack_icon.png`
`{bp,rp}/manifest.json`

## legacy

| Type          | Id Format | Path                    | Script Referenced |
| ------------- | --------- | ----------------------- | ----------------- |
| Biomes Client | TypeId    | `rp/biomes_client.json` | No                |
| Blocks        | None      | `rp/blocks.json`        | No                |
