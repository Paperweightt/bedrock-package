// biome-ignore lint/performance/noNamespaceImport: classes are looked up by string name from the generated manifest
import * as api from "@minecraft/server";
import { applyPatches } from "./apply";
import { configureNamespace, correctNamespace, getNamespace, restore } from "./correct";
import { patches } from "./patches";

// Patch prototypes once on import, then hand out the corrected API.
applyPatches(api, patches, correctNamespace, restore);

export * from "@minecraft/server";
export { applyPatches } from "./apply";
export { configureNamespace, correctNamespace, getNamespace, restore } from "./correct";
export type { Patch } from "./patches";
