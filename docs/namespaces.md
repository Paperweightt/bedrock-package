# Namespace Locations

File versions are ignored currently.

## Copy

- `resource/textures/**/*.png`
- `resource/loot_tables/**/*.json`

## Edit

These are placed into their own node_modules directory.

### Behavior pack (19)

| Schema (vendor path)                                     | Namespace | References geometry/animtion/controllers |
| -------------------------------------------------------- | --------- | ---------------------------------------- |
| behavior/animations/animations.json                      | ✔         | defines animation.*                      |
| behavior/animation_controllers/animation_controller.json | ✔         | defines controller.animation.*           |
| behavior/biomes/biomes.json                              | ✔         |                                          |
| behavior/blocks/blocks.json                              | ✔         | geometry (minecraft or custom)           |
| behavior/cameras/presets/cameras.json                    | ✔         |                                          |
| behavior/dialogue/dialogue.json                          | ✔         |                                          |
| behavior/dimensions/dimensions.json                      | ✔         |                                          |
| behavior/entities/entities.json                          | ✔         | animations, animation_controllers        |
| behavior/features/features.json                          | ✔         |                                          |
| behavior/feature_rules/feature_rules.json                | ✔         |                                          |
| behavior/items/items.json                                | ✔         |                                          |
| behavior/loot_tables/loot_tables.json                    | ✔         |                                          |
| behavior/recipes/recipes.json                            | ✔         |                                          |
| behavior/sounds/server_sound_definitions.json            | ✔         |                                          |
| behavior/spawn_rules/spawn_rules.json                    | ✔         |                                          |
| behavior/trading/trading.json                            | ✔         |                                          |
| behavior/voxel_shapes/voxel_shape.json                   | ✔         | geometry                                 |
| behavior/worldgen/jigsaw_structures/jigsaw.json          | ✔         |                                          |
| behavior/worldgen/processors/processor_list.json         | ✔         |                                          |


### Resource pack (9)

| Schema (vendor path)                                     | Namespace | References geometry/animation/controllers |
| -------------------------------------------------------- | --------- | ----------------------------------------- |
| resource/animations/actor_animation.json                 | —         | defines animation.*                       |
| resource/animation_controllers/animation_controller.json | —         | defines controller.animation.*            |
| resource/render_controllers/render_controllers.json      | —         | defines controller.render.*               |
| resource/models/entity/model_entity.json                 | —         | defines geometry.*                        |
| resource/attachables/attachables.json                    | ✔         | all four                                  |
| resource/biomes/biomes.json                              | ✔         |                                           |
| resource/block_culling/block_culling.json                | ✔         | geometry                                  |
| resource/entity/entity.json                              | ✔         | all four                                  |
| resource/fog/fog.json                                    | ✔         |                                           |
| resource/items/items.json                                | ✔         |                                           |
| resource/particles/particles.json                        | ✔         |                                           |


# Merge

- behavior/functions/tick.json
- behavior/item_catalog/crafting_item_catalog.json
- resource/biomes_client.json
- resource/blocks.json
- resource/textures/{flipbook_textures,item_texture,terrain_texture}.json
