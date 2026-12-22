# bpkg

## Init

| Flag            | Shorthand | Type                | Default  | Description                                                                           |
| --------------- | --------- | ------------------- | -------- | ------------------------------------------------------------------------------------- |
| `--bundler`     | `-b`      | `tsdown or esbuild` | `tsdown` | Bundler to use                                                                        |
| `--name`        | `-n`      | `string`            | `auto`   | Name used in packge.json and manifest.json files                                      |
| `--description` | `-d`      | `string`            | `none`   | Description used in packge.json and manifest.json files                               |
| `--extras`      | `-e`      | `bool`              | `false`  | Include extras (@mincraft/vanilla-data, @minecraft/math, @paperweightt/bedrock-types) |
| `--tsconfig`    | `-d`      | `bool`              | `true`   | Create a tsconfig                                                                     |
| `--clear`       | `-c`      | `bool`              | `false`  | Clear target directory before adding files (used for testing)                         |


## Build

| Argument | Position | Type     | Required | Description     |
| -------- | -------- | -------- | -------- | --------------- |
| `Source` | `1`      | `string` | No       | Path to project |



| flag             | Shorthand | Type     | Default                                                                                         | Description                |
| ---------------- | --------- | -------- | ----------------------------------------------------------------------------------------------- | -------------------------- |
| `--namespace`    | `-ns`     | `string` | `src`                                                                                           | Namespace of project       |
| `--behavior_out` | `-b`      | `string` | `~/AppData/Roaming/Minecraft Bedrock/Users/Shared/games/com.mojang/development_resource_packs/` | Out path for behavior      |
| `--resource_out` | `-r`      | `string` | `~/AppData/Roaming/Minecraft Bedrock/Users/Shared/games/com.mojang/development_resource_packs/` | Out path for resource      |
| `--id`           | `-i`      | `string` | `auto`                                                                                          | Name of project            |
| `--out`          | `-o`      | `string` | `./dist/addon/`                                                                                 | Unified path               |
| `--zip`          | `-z`      | `bool`   | `false`                                                                                         | Package as a .mcaddon      |
| `--watch`        | `-w`      | `bool`   | `false`                                                                                         | Build as files are changed |


## Clear

Scan folders for packs.

| Argument | Position | Type     | Required | Description                   |
| -------- | -------- | -------- | -------- | ----------------------------- |
| `path`   | `1`      | `string` | No       | Path to dependencies or packs |



| flag             | Shorthand | Type     | Default                                                                                         | Description           |
| ---------------- | --------- | -------- | ----------------------------------------------------------------------------------------------- | --------------------- |
| `--behavior_out` | `-b`      | `string` | `~/AppData/Roaming/Minecraft Bedrock/Users/Shared/games/com.mojang/development_resource_packs/` | Out path for behavior |
| `--resource_out` | `-r`      | `string` | `~/AppData/Roaming/Minecraft Bedrock/Users/Shared/games/com.mojang/development_resource_packs/` | Out path for resource |
| `--name`         | `-n`      | `string` | `auto`                                                                                          | Name of Project       |
## Scan

Scan folders for packs.

| Argument | Position | Type     | Required | Description                   |
| -------- | -------- | -------- | -------- | ----------------------------- |
| `path`   | `1`      | `string` | No       | Path to dependencies or packs |


## Inspect

Inspect a pack for details about json files, namespaces ect.

| Argument  | Position | Type       | Required | Description  |
| --------- | -------- | ---------- | -------- | ------------ |
| `--input` | `1`      | `string[]` | No       | Path to pack |
