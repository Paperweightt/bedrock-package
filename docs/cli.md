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

| Argument | Position | Type     | Required | Description      |
| -------- | -------- | -------- | -------- | ---------------- |
| `pack 1` | `1`      | `string` | Yes      | Path to bp or rp |
| `pack 2` | `2`      | `string` | No       | Path to bp or rp |



| flag             | Shorthand | Type                 | Default                                                                                         | Description                |
| ---------------- | --------- | -------------------- | ----------------------------------------------------------------------------------------------- | -------------------------- |
| `--behavior`     | `-b`      | `string`             | `~/AppData/Roaming/Minecraft Bedrock/Users/Shared/games/com.mojang/development_resource_packs/` | Out path for behavior      |
| `--resource`     | `-r`      | `string`             | `~/AppData/Roaming/Minecraft Bedrock/Users/Shared/games/com.mojang/development_resource_packs/` | Out path for resource      |
| `--out`          | `-o`      | `string`             | `./dist/addon/`                                                                                 | Unified path               |
| `--node_modules` | `-n`      | `string[] or string` | `./node_modules/`                                                                               | Path to dependencies       |
| `--zip`          | `-z`      | `bool`               | `false`                                                                                         | Package as a .mcaddon      |
| `--watch`        | `-w`      | `bool`               | `false`                                                                                         | Build as files are changed |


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
