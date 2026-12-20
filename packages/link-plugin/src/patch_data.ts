export interface GetterPatch {
	/** Class declared by @minecraft/server that owns the member. */
	cls: string;
	/** Prototype member names whose getter returns a namespaced id. */
	member: string[];
	/** True when the member is a static method. */
	static?: boolean;
}

export interface ArgPatch {
	/** Class declared by @minecraft/server that owns the member. */
	cls: string;
	/** Member name on the class (prototype method, or static method). */
	member: string;
	/** Index of the id parameter (unused for getter patches). */
	param: number;
	/** True when the member is a static method. */
	static?: boolean;
	/** When set, the parameter is an object and the id lives at args[param][prop]. */
	prop?: string[];
}

export const argPatches: ArgPatch[] = [
	{ cls: "BiomeTypes", member: "get", param: 0, static: true },
	{ cls: "Block", member: "setType", param: 0 },
	{ cls: "BlockComponentRegistry", member: "registerCustomComponent", param: 0 },
	{ cls: "BlockRecordPlayerComponent", member: "setRecord", param: 0 },
	{ cls: "BlockPermutation", member: "resolve", param: 0, static: true },
	{ cls: "BlockTypes", member: "get", param: 0, static: true },
	{ cls: "CustomCommandRegistry", member: "registerCommand", param: 0, prop: ["name"] },
	{ cls: "CustomCommandRegistry", member: "registerEnum", param: 0 },
	{ cls: "Dimension", member: "calculateClosestBiomeFromSeed", param: 1 },
	{ cls: "Dimension", member: "fillBlocks", param: 1 },
	{ cls: "Dimension", member: "setBlockType", param: 1 },
	{ cls: "Dimension", member: "spawnEntity", param: 0 },
	{ cls: "Dimension", member: "spawnParticle", param: 0 },
	{ cls: "DimensionTypes", member: "get", param: 0, static: true },
	{ cls: "EffectTypes", member: "get", param: 0, static: true },
	{ cls: "EnchantmentTypes", member: "get", param: 0, static: true },
	{ cls: "Entity", member: "addEffect", param: 0 },
	{ cls: "Entity", member: "getEffect", param: 0 },
	{ cls: "Entity", member: "playAnimation", param: 0 },
	{ cls: "Entity", member: "removeEffect", param: 0 },
	{ cls: "Entity", member: "triggerEvent", param: 0 },
	{ cls: "EntityTypes", member: "get", param: 0, static: true },
	{ cls: "ItemComponentRegistry", member: "registerCustomComponent", param: 0 },
	{ cls: "ItemEnchantableComponent", member: "getEnchantment", param: 0 },
	{ cls: "ItemEnchantableComponent", member: "hasEnchantment", param: 0 },
	{ cls: "ItemEnchantableComponent", member: "removeEnchantment", param: 0 },
	{ cls: "ItemTypes", member: "get", param: 0, static: true },
	{ cls: "ItemStack", member: "constructor", param: 0, static: true },
	{ cls: "Player", member: "playSound", param: 0 },
	{ cls: "Potions", member: "resolve", param: 0, static: true },
	{ cls: "Potions", member: "resolve", param: 1, static: true },
	{ cls: "StructureManager", member: "delete", param: 0 },
	{ cls: "StructureManager", member: "place", param: 0 },
];

export const getterPatches: GetterPatch[] = [
	{ cls: "BiomeType", member: ["id"] },
	{ cls: "Block", member: ["type", "id"] },
	{ cls: "Block", member: ["typeId"] },
	{ cls: "BlockType", member: ["id"] },
	{ cls: "EnchantmentType", member: ["id"] },
	{ cls: "Entity", member: ["typeId"] },
	{ cls: "EntityType", member: ["id"] },
	{ cls: "ItemStack", member: ["typeId"] },
	{ cls: "ItemType", member: ["id"] },
	{ cls: "Permutation", member: ["type", "id"] },
];
