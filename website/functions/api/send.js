import { findCode, readCode, MAX_CODE } from "../../public/format.js";
import { answer, hex, isOpen, isTooOften, prepare, readBody } from "../../server/shared.js";

// Together these keep the free database from filling up if someone floods the page.
const COLLECTIONS_PER_DAY = 1000;
const CHARACTERS_PER_DAY = 10000000;
const DAYS_KEPT = 365;
const LETTERS = "23456789ABCDEFGHJKMNPQRSTUVWXYZ"; // Without those that look alike

const day = (daysAgo = 0) => new Date(Date.now() - daysAgo * 86400000).toISOString().slice(0, 10);

function newNumber() {
	let number = "";
	while (number.length < 8) {
		const [byte] = crypto.getRandomValues(new Uint8Array(1));
		if (byte < 248) { // 8 * 31, so that every letter is equally likely
			number += LETTERS[byte % 31];
		}
	}
	return number;
}

async function isHuman(token, env) {
	const response = await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify", {
		method: "POST",
		headers: { "Content-Type": "application/json" },
		body: JSON.stringify({ secret: env.TURNSTILE_SECRET_KEY, response: token }),
	});
	return (await response.json()).success === true;
}

export async function onRequestPost({ request, env }) {
	if (!isOpen(env)) {
		return answer({ error: "closed" }, 503);
	}
	const body = await readBody(request, MAX_CODE + 5000);
	if (typeof body?.code !== "string" || typeof body.token !== "string") {
		return answer({ error: "broken" }, 400);
	}
	let code, found;
	try {
		code = findCode(body.code);
		found = await readCode(code);
	} catch {
		return answer({ error: "broken" }, 400);
	}
	await prepare(env);
	if (await isTooOften(request, env)) {
		return answer({ error: "often" }, 429);
	}
	if (!(await isHuman(body.token, env))) {
		return answer({ error: "check" }, 403);
	}
	const today = day();
	const used = await env.DB.prepare("SELECT COUNT(*) AS count, COALESCE(SUM(LENGTH(code)), 0) AS size FROM collections WHERE day = ?").bind(today).first();
	if (used.count >= COLLECTIONS_PER_DAY || used.size + code.length > CHARACTERS_PER_DAY) {
		return answer({ error: "full" }, 503);
	}
	const hash = hex(await crypto.subtle.digest("SHA-256", found.bytes));
	const number = newNumber();
	const [, saved] = await env.DB.batch([
		env.DB.prepare("DELETE FROM collections WHERE day < ?").bind(day(DAYS_KEPT)),
		env.DB.prepare("INSERT INTO collections (number, day, hash, places, code) VALUES (?, ?, ?, ?, ?) ON CONFLICT (hash) DO NOTHING").bind(number, today, hash, found.total, code),
	]);
	if (saved.meta.changes === 0) {
		return answer({ error: "known" }, 409);
	}
	return answer({ number: `${number.slice(0, 4)}-${number.slice(4)}`, places: found.total, zones: found.zones.length });
}
