// What the functions have in common. Everything secret or personal comes from the settings
// in Cloudflare (env) and never belongs into this repository.
const HOUR = 3600;
const TRIES_PER_HOUR = 10;
const REQUIRED = ["DB", "TURNSTILE_SITE_KEY", "TURNSTILE_SECRET_KEY", "LEGAL_NAME", "LEGAL_ADDRESS", "LEGAL_EMAIL"];

// Without the legal notice and all settings the page takes nothing.
export function isOpen(env) {
	return REQUIRED.every((name) => env[name]);
}

export function answer(data, status = 200) {
	return Response.json(data, { status, headers: { "Cache-Control": "no-store", "X-Content-Type-Options": "nosniff" } });
}

// The JSON of a request, or nothing if it is too long or no JSON.
export async function readBody(request, limit) {
	if (!(Number(request.headers.get("Content-Length")) <= limit)) {
		return;
	}
	const text = await request.text();
	if (text.length > limit) {
		return;
	}
	try {
		const body = JSON.parse(text);
		return body && typeof body === "object" ? body : undefined;
	} catch {
		return;
	}
}

export async function prepare(env) {
	await env.DB.batch([
		env.DB.prepare("CREATE TABLE IF NOT EXISTS collections (number TEXT PRIMARY KEY, day TEXT NOT NULL, hash TEXT NOT NULL UNIQUE, places INTEGER NOT NULL, code TEXT NOT NULL)"),
		env.DB.prepare("CREATE INDEX IF NOT EXISTS collections_day ON collections (day)"),
		env.DB.prepare("CREATE TABLE IF NOT EXISTS tries (sender TEXT NOT NULL, time INTEGER NOT NULL)"),
		env.DB.prepare("CREATE INDEX IF NOT EXISTS tries_time ON tries (time)"),
	]);
}

export const hex = (buffer) => Array.from(new Uint8Array(buffer), (byte) => byte.toString(16).padStart(2, "0")).join("");

// Counts this try, and says whether the connection had too many in the last hour. The IP address
// itself isn't saved, only a value made from it that can't be reversed without the secret key.
export async function isTooOften(request, env) {
	const text = new TextEncoder();
	const key = await crypto.subtle.importKey("raw", text.encode(env.TURNSTILE_SECRET_KEY), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
	const sender = hex(await crypto.subtle.sign("HMAC", key, text.encode(request.headers.get("CF-Connecting-IP") || "")));
	const now = Math.floor(Date.now() / 1000);
	const results = await env.DB.batch([
		env.DB.prepare("DELETE FROM tries WHERE time < ?").bind(now - HOUR),
		env.DB.prepare("INSERT INTO tries (sender, time) VALUES (?, ?)").bind(sender, now),
		env.DB.prepare("SELECT COUNT(*) AS count FROM tries WHERE sender = ?").bind(sender),
	]);
	return results[2].results[0].count > TRIES_PER_HOUR;
}
