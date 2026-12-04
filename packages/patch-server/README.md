# @bedrock-package/server

> [!WARNING]
> This project is not ready for use.

Runtime wrapper around `@minecraft/server`. Import this instead of the real
module and every namespaced id (entities, blocks, items, effects, sounds, ...)
is corrected into the main pack's namespace before the game sees it.

## How it works

- **`src/correct.ts`** — idempotent id correction. Unprefixed ids get the
  namespace, ids from dependency packs are rerouted into it, `minecraft:*`
  is passed through untouched. Inert until a namespace is configured.
- **`src/patches.ts`** — *generated* manifest of every class member with an
  id-slot parameter, derived from `@minecraft/server`'s `.d.ts`
  (`spawnEntity`, `setBlockType`, `EntityTypes.get`, `triggerEvent`, ...).
- **`src/apply.ts`** — wraps those members on the prototypes at import time,
  so call-site shapes the build can't see (aliases, `.bind`, re-exports) are
  all covered.
- **`src/index.ts`** — applies the patches, then re-exports the whole API.

## Usage

```ts
import { configureNamespace, world } from "@bedrock-package/server";

configureNamespace("my_pack");

world.getDimension("overworld").spawnEntity("bad:pig", location);
// -> spawns my_pack:pig
```

Pair with `@bedrock-package/unplugin`, which rewrites
`@minecraft/server` imports to this package in dependency pack scripts.

## Development

```sh
pnpm install
pnpm generate   # regenerate patches.ts from @minecraft/server's .d.ts
pnpm build      # emits ESM + CJS + d.ts into dist/
pnpm test       # vitest, runs against test/stub.ts
```

`test/stub.ts` stands in for `@minecraft/server` (the npm package is
types-only; the real implementation only exists in the game runtime).
