// The code that FarmScout puts into the link, or shows as text if the link gets too long.
// The page and the server both read it with this file.
//
// "FS1." and then, as base64 for web addresses, raw deflate of these bytes, highest byte first:
//   for each zone, by rising map ID:
//     2 bytes  map ID of the game
//     1 byte   how many sorts of herbs and ore follow
//     for each sort, by rising node number:
//       3 bytes  the game's number for the node
//       1 byte   1 = herb, 2 = ore
//       2 bytes  how many places follow
//       for each place, by rising number:
//         3 bytes  x * 1000 + y, both from 0 to 999
//         1 byte   how often it was gathered there, at most 255
// Everything has one fixed order, so the same finds always give the same bytes.

export const MAX_CODE = 120000; // Characters. A full collection of ten zones has about 84,000
const MAX_BYTES = 600000;
const MAX_PLACES = 100000;
const KINDS = { 1: "herb", 2: "ore" };

// problem is "none", "broken", "newer" or "big"
export class CodeError extends Error {
	constructor(problem) {
		super(problem);
		this.problem = problem;
	}
}

// Takes a whole link or just the code, also with line breaks from a mail or chat.
export function findCode(text) {
	const code = String(text).replace(/\s+/g, "").replace(/^.*#/, "").replace(/=+$/, "");
	if (code === "") {
		throw new CodeError("none");
	}
	if (code.length > MAX_CODE) {
		throw new CodeError("big");
	}
	if (/^FS1\.[\w-]+$/.test(code)) {
		return code;
	}
	throw new CodeError(/^FS\d+\./.test(code) ? "newer" : "broken");
}

async function unpack(code) {
	const packed = Uint8Array.from(atob(code.slice(4).replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
	const reader = new Blob([packed]).stream().pipeThrough(new DecompressionStream("deflate-raw")).getReader();
	const parts = [];
	let size = 0;
	for (;;) {
		const { done, value } = await reader.read();
		if (done) {
			break;
		}
		size += value.length;
		// A few bytes can unpack into gigabytes, so stop early
		if (size > MAX_BYTES) {
			await reader.cancel();
			throw new CodeError("big");
		}
		parts.push(value);
	}
	const bytes = new Uint8Array(size);
	let at = 0;
	for (const part of parts) {
		bytes.set(part, at);
		at += part.length;
	}
	return bytes;
}

function parse(bytes) {
	let at = 0;
	const read = (count) => {
		if (at + count > bytes.length) {
			throw new CodeError("broken");
		}
		let number = 0;
		for (let i = 0; i < count; i++) {
			number = number * 256 + bytes[at++];
		}
		return number;
	};
	const check = (isRight) => {
		if (!isRight) {
			throw new CodeError("broken");
		}
	};
	const zones = [];
	let total = 0;
	let lastMap = 0;
	while (at < bytes.length) {
		const zone = { map: read(2), places: [] };
		check(zone.map > lastMap);
		lastMap = zone.map;
		const sorts = read(1);
		check(sorts > 0);
		for (let i = 0, lastNode = 0; i < sorts; i++) {
			const node = read(3);
			const kind = KINDS[read(1)];
			const count = read(2);
			check(node > lastNode && kind && count > 0);
			lastNode = node;
			for (let j = 0, last = -1; j < count; j++) {
				const place = read(3);
				const times = read(1);
				check(place > last && place < 1000000 && times > 0);
				last = place;
				zone.places.push({ x: Math.floor(place / 1000), y: place % 1000, kind, node, times });
			}
			total += count;
		}
		zones.push(zone);
	}
	check(total > 0);
	if (total > MAX_PLACES) {
		throw new CodeError("big");
	}
	return { zones, total };
}

// Returns zones, the total of places, and the bytes. Throws a CodeError.
export async function readCode(code) {
	let bytes;
	try {
		bytes = await unpack(code);
	} catch (error) {
		throw error instanceof CodeError ? error : new CodeError("broken");
	}
	return { ...parse(bytes), bytes };
}
