# Namespace Types

Every namespace in json needs to be found and replaced to be marketplace compliant.
Everywhere where a namespace is referenced scripts need to be ready sub them out with the correct namespace.

For example if we have a library that has fish items,

```json item.json
{
	"format_version": "1.10",
	"minecraft:item": {
		"description": {
			"identifier": "lib:fish"
		}
	}
}
```

Lets say the library returns a function that gives fish ItemStacks

```ts lib.ts
import { ItemStack } from "@minecraft/server";

export function giveFish(amount: number): ItemStack[] {
	return new ItemStack("lib:fish", amount);
}
```

However to satisfy marketplace requirements at build time `lib:fish` -> `main:lib__fish`

```json item.json
{
	"format_version": "1.10",
	"minecraft:item": {
		"description": {
			"identifier": "main:lib__fish"
		}
	}
}
```

The script lib also has to reflect that,

```ts lib.ts
import { ItemStack } from "@minecraft/server";
import { correctNamespace } from "\0bedrock-link/runtime";

export function giveFish(amount: number): ItemStack[] {
	return new ItemStack(correctNamespace("lib:fish"), amount);
}
```

All function inputs that take an identifier have to be wrapped in a function.
Furthermore, if a library retrieves a namespaced string, it needs to substitute the returned value as well.

```ts lib.ts
import { __bl_Entity_typeId, correctNamespace } from "\0bedrock-link/runtime";
import { ItemStack } from "@minecraft/server";

export function getFishId(): void {
	const item = new ItemStack(correctNamespace("lib:fish"));
	return item.[__bl_Entity_typeId]
}
```
