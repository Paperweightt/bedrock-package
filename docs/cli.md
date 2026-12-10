# bpkg

## Init

| Flag            | Shorthand | Type                | Default  | Description                                             |
| --------------- | --------- | ------------------- | -------- | ------------------------------------------------------- |
| `--bundler`     | `-b`      | `tsdown or esbuild` | `tsdown` | Bundler to use                                          |
| `--tsconfig`    | `-t`      | `bool`              | `true`   | Add a tsconfig                                          |
| `--name`        | `-n`      | `string`            | `auto`   | name used in packge.json and manifest.json files        |
| `--description` | `-d`      | `string`            | `none`   | description used in packge.json and manifest.json files |


## Package

| flag             | Shorthand | Type                 | Default          | Description                    |
| ---------------- | --------- | -------------------- | ---------------- | ------------------------------ |
| `--resource`     | `-r`      | `string[]`           | `./packs/rp`     | Path to resource               |
| `--behavior`     | `-b`      | `string[]`           | `./packs/bp`     | Path to behavior pack          |
| `--output`       | `-o`      | `string`             | `./dist/addon`   | Path to output                 |
| `--node_modules` | `-n`      | `string[] or string` | `./node_modules` | Path to dependencies           |
| `--zip`          | `-z`      | `bool`               | `false`          | Enable packaging as a .mcaddon |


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
