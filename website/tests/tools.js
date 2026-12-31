// Stand-ins for the tests: a code as FarmScout makes it, and Cloudflare's database.
import { DatabaseSync } from "node:sqlite";
import { deflateRawSync } from "node:zlib";

// zones: [{ map, sorts: [{ node, kind: 1 or 2, places: [[x, y, times], ...] }] }], all in order
export function pack(zones) {
	const bytes = [];
	const add = (number, count) => {
		for (let i = count - 1; i >= 0; i--) {
			bytes.push(Math.floor(number / 256 ** i) % 256);
		}
	};
	for (const { map, sorts } of zones) {
		add(map, 2);
		add(sorts.length, 1);
		for (const { node, kind, places } of sorts) {
			add(node, 3);
			add(kind, 1);
			add(places.length, 2);
			for (const [x, y, times] of places) {
				add(x * 1000 + y, 3);
				add(times, 1);
			}
		}
	}
	return packBytes(Buffer.from(bytes));
}

export function packBytes(bytes) {
	return "FS1." + deflateRawSync(bytes).toString("base64url");
}

// Made-up finds, always the same for the same numbers
export function makeZones(maps, sorts, places, seed = 1) {
	const random = () => {
		seed = (seed * 48271) % 2147483647;
		return seed / 2147483647;
	};
	return maps.map((map) => ({
		map,
		sorts: Array.from({ length: sorts }, (_, i) => ({
			node: 500000 + i,
			kind: i % 3 === 2 ? 2 : 1,
			places: [...new Set(Array.from({ length: places }, () => Math.floor((0.1 + random() * 0.8) * 1000) * 1000 + Math.floor((0.1 + random() * 0.8) * 1000)))]
				.sort((a, b) => a - b).map((place) => [Math.floor(place / 1000), place % 1000, 1 + Math.floor(random() * 3)]),
		})),
	}));
}

export function database() {
	const db = new DatabaseSync(":memory:");
	const prepare = (sql, values = []) => ({
		bind: (...next) => prepare(sql, next),
		first: async () => db.prepare(sql).get(...values) ?? null,
		run: async () => {
			const statement = db.prepare(sql);
			const results = statement.all(...values);
			return { results, meta: { changes: Number(db.prepare("SELECT changes() AS n").get().n) } };
		},
	});
	return { prepare, batch: async (list) => {
		const results = [];
		for (const statement of list) {
			results.push(await statement.run());
		}
		return results;
	} };
}
