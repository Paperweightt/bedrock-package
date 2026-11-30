import { Vector3Utils as Vec3 } from "@minecraft/math";
import { AABB, Dimension, MolangVariableMap, RGBA, Vector3 } from "@minecraft/server";
import { Particles } from "./constants.js";

export class DebugLines {
	private static readonly defaultRGBA = { red: 1, green: 1, blue: 1, alpha: 0.2 };

	public static line(
		start: Vector3,
		end: Vector3,
		dimension: Dimension,
		lifetime: number = 0.11,
		width: number = 0.02,
		rgb: RGBA = this.defaultRGBA,
	): void {
		const diff = Vec3.subtract(start, end);
		const middle = Vec3.add(Vec3.scale(diff, 0.5), end);
		const direction = Vec3.normalize(diff);
		const length = Math.hypot(diff.x / 2, diff.y / 2, diff.z / 2);
		const molang = new MolangVariableMap();

		molang.setColorRGB("color", rgb);

		molang.setFloat("dir_x", direction.x);
		molang.setFloat("dir_y", direction.y);
		molang.setFloat("dir_z", direction.z);
		molang.setFloat("width", width);
		molang.setFloat("length", length);
		molang.setFloat("lifetime", lifetime);

		dimension.spawnParticle(Particles.line, middle, molang);
	}

	public static aabb(aabb: AABB, dimension: Dimension): void {
		const { center, extent } = aabb;

		const min = Vec3.subtract(center, extent);
		const max = Vec3.add(center, extent);

		const p0 = { x: min.x, y: min.y, z: min.z };
		const p1 = { x: max.x, y: min.y, z: min.z };
		const p2 = { x: max.x, y: min.y, z: max.z };
		const p3 = { x: min.x, y: min.y, z: max.z };

		const p4 = { x: min.x, y: max.y, z: min.z };
		const p5 = { x: max.x, y: max.y, z: min.z };
		const p6 = { x: max.x, y: max.y, z: max.z };
		const p7 = { x: min.x, y: max.y, z: max.z };

		const edges = [
			[p0, p1],
			[p1, p2],
			[p2, p3],
			[p3, p0], // bottom
			[p4, p5],
			[p5, p6],
			[p6, p7],
			[p7, p4], // top
			[p0, p4],
			[p1, p5],
			[p2, p6],
			[p3, p7], // verticals
		];

		for (const [a, b] of edges) {
			this.line(a, b, dimension, undefined, 0.01, {
				red: 0,
				green: 0,
				blue: 0,
				alpha: 0.2,
			});
		}
	}
}
