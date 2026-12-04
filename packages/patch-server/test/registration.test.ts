import { beforeEach, describe, expect, it } from "vitest";
import "../src/index"; // patches the stub prototypes as a side effect
import { configureNamespace } from "../src/correct";
import { BlockComponentRegistry, CustomCommandRegistry, ItemComponentRegistry } from "./stub";

beforeEach(() => configureNamespace("good"));

// Registration APIs are covered via the generated patches — importing
// "../src/index" patches these stub prototypes (same as the real runtime).
describe("registration apis", () => {
	it("corrects custom component names on registration", () => {
		const blocks = new BlockComponentRegistry();
		const items = new ItemComponentRegistry();

		expect(blocks.registerCustomComponent("bad:on_interact", {})).toBe("good:on_interact");
		expect(items.registerCustomComponent("my_component", {})).toBe("good:my_component");
	});

	it("passes vanilla component names through", () => {
		const blocks = new BlockComponentRegistry();
		expect(blocks.registerCustomComponent("minecraft:health", {})).toBe("minecraft:health");
	});

	it("corrects the command name inside the descriptor object", () => {
		const registry = new CustomCommandRegistry();
		const command = { name: "bad:fly", description: "" };

		expect(registry.registerCommand(command, () => undefined)).toBe("good:fly");
		// the descriptor itself was corrected, as the game receives it
		expect(command.name).toBe("good:fly");
	});

	it("corrects command enum names", () => {
		const registry = new CustomCommandRegistry();
		expect(registry.registerEnum("bad:mode", ["a", "b"])).toBe("good:mode");
	});
});
