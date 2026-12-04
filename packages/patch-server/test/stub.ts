/**
 * Minimal stand-in for @minecraft/server (types-only npm package — the real
 * implementation only exists inside the game runtime). Used via vitest alias.
 */

export class Dimension {
	public spawnEntity(identifier: unknown, location?: unknown): unknown {
		void location;
		return { spawned: identifier };
	}
}

export class Entity {
	public triggerEvent(eventName: string): string {
		return eventName;
	}

	public playAnimation(animationName: string): string {
		return animationName;
	}
}

export class EntityType {
	public static get(typeName: string): { id: string } | undefined {
		return { id: typeName };
	}
}

export class EntityTypes {
	public static get(typeName: string): { id: string } | undefined {
		return { id: typeName };
	}
}

export class BlockType {}

export class BlockTypes {
	public static get(typeName: string): { id: string } | undefined {
		return { id: typeName };
	}
}

export class BlockComponentRegistry {
	public registerCustomComponent(name: string, component: unknown): string {
		void component;
		return name;
	}
}

export class ItemComponentRegistry {
	public registerCustomComponent(name: string, component: unknown): string {
		void component;
		return name;
	}
}

export class CustomCommandRegistry {
	public registerCommand(command: { name: string }, callback: unknown): string {
		void callback;
		return command.name;
	}

	public registerEnum(name: string, values: string[]): string {
		void values;
		return name;
	}
}
