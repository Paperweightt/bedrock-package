import { world } from "@minecraft/server";

world.afterEvents.worldLoad.subscribe(() => {
	const overworld = world.getDimension("overworld");
	const location = { x: 0, y: 0, z: 0 };

	overworld.spawnEntity("minecraft:pig", location);

	const block = overworld.getBlock(location);
	console.log(block.typeId);
});
