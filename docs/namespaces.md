# Scripts

These are the namespace formats that need to be wrapped in scripts.
runCommand should also be wrapped by version 0.1.0.

- namespace:type (get & set)
- animation.* (set only)
- controller.animation.* (set only)

These are ignored because file paths are hard to trace back to their parent pack.
For these the goal is that users accurately namespace their loot tables and textures.

- `texture/**/*.png`
- `loot_tables/**/*.png`

# Behavior and Resource Files

File versions are ignored currently.

## Copy (2)

- `resource/textures/**/*.png`
- `resource/loot_tables/**/*.json`

## Edit (19)

These are placed into their own node_modules directory.

Files starting with * marks them as awaiting further research.

### Behavior pack (10)

| Schema (vendor path)                                     | Namespace | References geometry/animtion/controllers |
| -------------------------------------------------------- | --------- | ---------------------------------------- |
| behavior/animations/animations.json                      | ✔         | defines animation.*                      |
| behavior/animation_controllers/animation_controller.json | ✔         | defines controller.animation.*           |
| behavior/blocks/blocks.json                              | ✔         | geometry (minecraft or custom)           |
| behavior/cameras/presets/cameras.json                    | ✔         |                                          |
| behavior/dialogue/dialogue.json                          | ✔         |                                          |
| behavior/entities/entities.json                          | ✔         | animations, animation_controllers        |
| behavior/items/items.json                                | ✔         |                                          |
| behavior/loot_tables/loot_tables.json                    | ✔         |                                          |
| behavior/recipes/recipes.json                            | ✔         |                                          |
| behavior/trading/trading.json                            | ✔         |                                          |


### Resource pack (9)

| Schema (vendor path)                                     | Namespace | References geometry/animation/controllers |
| -------------------------------------------------------- | --------- | ----------------------------------------- |
| resource/animations/actor_animation.json                 | —         | defines animation.*                       |
| resource/animation_controllers/animation_controller.json | —         | defines controller.animation.*            |
| resource/render_controllers/render_controllers.json      | —         | defines controller.render.*               |
| resource/models/entity/model_entity.json                 | —         | defines geometry.*                        |
| resource/attachables/attachables.json                    | ✔         | all four                                  |
| resource/block_culling/block_culling.json                | ✔         | geometry                                  |
| resource/entity/entity.json                              | ✔         | all four                                  |
| resource/fog/fog.json                                    | ✔         |                                           |
| resource/particles/particles.json                        | ✔         |                                           |


## Merge (5)

- behavior/functions/tick.json
- behavior/item_catalog/crafting_item_catalog.json
- resource/biomes_client.json
- resource/blocks.json
- resource/textures/{flipbook_textures,item_texture,terrain_texture}.json

## Research Pending (10)

| Schema (vendor path)                             | Namespace | References geometry/animation/controllers |
| ------------------------------------------------ | --------- | ----------------------------------------- |
| *behavior/biomes/biomes.json                     | ✔         |                                           |
| *behavior/dimensions/dimensions.json             | ✔         |                                           |
| behavior/features/features.json                  | ✔         |                                           |
| behavior/feature_rules/feature_rules.json        | ✔         |                                           |
| behavior/sounds/server_sound_definitions.json    | ✔         |                                           |
| behavior/spawn_rules/spawn_rules.json            | ✔         |                                           |
| behavior/voxel_shapes/voxel_shape.json           | ✔         | geometry                                  |
| behavior/worldgen/jigsaw_structures/jigsaw.json  | ✔         |                                           |
| behavior/worldgen/processors/processor_list.json | ✔         |                                           |
| resource/biomes/biomes.json                      | ✔         |                                           |
