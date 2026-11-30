import { DebugLines } from "@bedrock-package/dependecy-test-mcaddon";
import { system, world } from "@minecraft/server";

system.runInterval(() => {
	for (const player of world.getAllPlayers()) {
		DebugLines.aabb(player.getAABB(), player.dimension);
	}
});
