/**
 * Minimal stand-in for @minecraft/server's declarations — just enough types
 * for the receiver shapes the tests exercise.
 */
export const MC_SERVER_DTS = [
	"export declare class Entity {",
	"\ttypeId: string;",
	"}",
	"export declare class BlockType {",
	"\tid: string;",
	"}",
	"export declare class Dimension {",
	"\tgetDimension(id: string): Dimension;",
	"\tgetBlock(location: unknown): Block;",
	"\tspawnEntity(id: string, location: unknown): Entity;",
	"\tsetBlockType(location: unknown, id: string): void;",
	"}",
	"export declare class Block {",
	"\ttype: BlockType;",
	"\ttypeId: string;",
	"\tsetBlockType(id: string): void;",
	"}",
	"export declare const world: Dimension;",
].join("\n");
