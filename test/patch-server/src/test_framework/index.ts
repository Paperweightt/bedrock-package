import { system, world } from "@bedrock-package/server";
import { Mutex } from "./mutex";

type TestCallback = () => void | Promise<void>;

interface Status {
	test: string;
	pass: boolean;
}

const mutex = new Mutex();
let status: Partial<Status> = {};
let first = true;

export function test(name: string, callback: TestCallback): void {
	void mutex.runExclusive(async () => {
		status.test = name;

		if (isPromise(callback)) {
			await callback();
		} else if (isNotPromise(callback)) {
			(callback as () => void)();
		}

		logTest();
		void (await system.waitTicks(1));
	});
}

export function assert<T>(a: T, b: NoInfer<T>): void {
	const isEqual = deepEquals(a, b);

	if (status.pass === undefined) {
		status.pass = isEqual;
	} else if (status.pass === true) {
		status.pass = isEqual;
	}
}

function logTest(): void {
	if (status.pass === undefined || status.test === undefined) {
		throw new Error("Assert called outside of a test");
	}
	if (first) {
		world.sendMessage("====================");
		first = false;
	}

	const pass = status.pass === true ? "§2success" : "§merror";
	world.sendMessage(`${status.test} - ${pass}`);
	status = {};
}

function deepEquals<T>(a: T, b: NoInfer<T>): boolean {
	if (Object.is(a, b)) return true;

	if (typeof a !== "object" || a === null || typeof b !== "object" || b === null) {
		return false;
	}

	if (Array.isArray(a) !== Array.isArray(b)) return false;

	const keysA = Object.keys(a) as Array<keyof T>;
	const keysB = Object.keys(b) as Array<keyof T>;

	if (keysA.length !== keysB.length) return false;

	for (const key of keysA) {
		if (!Object.prototype.hasOwnProperty.call(b, key)) return false;
		if (!deepEquals(a[key], b[key])) return false;
	}

	return true;
}

function isPromise<T = unknown>(value: unknown): value is PromiseLike<T> {
	return (
		value !== null &&
		(typeof value === "object" || typeof value === "function") &&
		typeof (value as PromiseLike<T>).then === "function"
	);
}

function isNotPromise<T>(value: T | PromiseLike<T>): value is T {
	return !(
		value !== null &&
		(typeof value === "object" || typeof value === "function") &&
		typeof (value as PromiseLike<T>).then === "function"
	);
}
