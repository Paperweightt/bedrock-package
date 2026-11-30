import { AABB, Dimension, RGBA, Vector3 } from "@minecraft/server";
export declare class DebugLines {
  private static readonly defaultRGBA;
  static line(start: Vector3, end: Vector3, dimension: Dimension, lifetime?: number, width?: number, rgb?: RGBA): void;
  static aabb(aabb: AABB, dimension: Dimension): void;
}