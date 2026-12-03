import {
	BlockPermutation,
	configureNamespace,
	ItemStack,
	system,
	world,
} from "@bedrock-package/server";
import type { StartupEvent } from "@minecraft/server";
import { assert, test } from "./test_framework";

configureNamespace("good");

world.afterEvents.worldLoad.subscribe(() => {
	const overworld = world.getDimension("overworld");
	const origin = { x: 0, y: -60, z: 0 };

	test("dimension spawn entity", () => {
		const entity = overworld.spawnEntity("bad:test_entity", origin);
		const found = entity.runCommand("testfor @s[type=good:test_entity]").successCount;

		assert(found, 1);

		entity.remove();
	});

	test("entity write+read", () => {
		const entity = overworld.spawnEntity("bad:test_entity", origin);

		assert(entity.typeId, "bad:test_entity");

		entity.remove();
	});

	test("entity idempotent write", () => {
		const entity = overworld.spawnEntity("good:test_entity", origin);

		assert(entity.typeId, "good:test_entity");
		entity.remove();
	});

	test("entity vanilla passthrough", () => {
		const entity = overworld.spawnEntity("minecraft:pig", origin);

		assert(entity.typeId, "minecraft:pig");
		entity.remove();
	});

	test("entity vanilla effect passthrough", () => {
		const entity = overworld.spawnEntity("minecraft:pig", origin);
		let err = false;

		try {
			entity.addEffect("minecraft:speed", 100);
		} catch (_) {
			err = true;
		}

		assert(err, false);
		entity.remove();
	});

	test("block write+read", () => {
		const block = overworld.getBlock(origin);
		let err = false;

		try {
			block.setType("bad:test_block");
			assert(block.typeId, "bad:test_block");
		} catch (_) {
			err = true;
		}

		assert(err, false);

		block?.setType("minecraft:air");
	});

	test("block permutation resolve", () => {
		let err = false;
		try {
			BlockPermutation.resolve("bad:test_block");
		} catch (_) {
			err = true;
		}
		assert(err, false);
	});

	test("item write+read", () => {
		let err = false;
		try {
			const item = new ItemStack("bad:test_item", 1);
			assert(item.typeId, "bad:test_item");
		} catch (_) {
			err = true;
		}
		assert(err, false);
	});
});
