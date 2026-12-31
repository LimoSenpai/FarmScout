// node tests/run.js, needs Node 22.13 or newer
import assert from "node:assert/strict";
import { findCode, readCode, MAX_CODE } from "../public/format.js";
import { onRequestPost as send } from "../functions/api/send.js";
import { onRequestPost as remove } from "../functions/api/delete.js";
import { onRequestGet as settings } from "../functions/api/settings.js";
import { onRequestGet as legal } from "../functions/legal.js";
import { onRequestGet as privacy } from "../functions/privacy.js";
import { database, makeZones, pack, packBytes } from "./tools.js";

const problem = async (run) => {
	try {
		await run();
	} catch (error) {
		return error.problem;
	}
};

// The code
const small = [{ map: 2395, sorts: [{ node: 10, kind: 1, places: [[0, 0, 1], [456, 7, 255]] }, { node: 11, kind: 2, places: [[999, 999, 2]] }] }];
const code = pack(small);
const found = await readCode(code);
assert.equal(found.total, 3);
assert.deepEqual(found.zones[0].places[1], { x: 456, y: 7, kind: "herb", node: 10, times: 255 });
assert.deepEqual(found.zones[0].places[2], { x: 999, y: 999, kind: "ore", node: 11, times: 2 });
assert.equal(findCode(`https://farmscout.pages.dev/#${code}==\n`), code, "a whole link, padded");
assert.equal(findCode(`${code.slice(0, 9)}\r\n ${code.slice(9)}`), code, "line breaks");
assert.equal(await problem(() => findCode("  ")), "none");
assert.equal(await problem(() => findCode("https://farmscout.pages.dev/")), "broken");
assert.equal(await problem(() => findCode("FS2.abc")), "newer");
assert.equal(await problem(() => findCode("FS1." + "a".repeat(MAX_CODE))), "big");
const large = pack(makeZones([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], 12, 167));
assert.ok(large.length < MAX_CODE, "a full collection fits");
assert.ok((await readCode(large)).total > 19000);
for (const length of [6, 20, 5000, large.length - 8]) {
	assert.equal(await problem(() => readCode(large.slice(0, length))), "broken", `cut off after ${length}`);
}
assert.equal(await problem(() => readCode(packBytes(Buffer.alloc(50000000)))), "big", "a small code that unpacks to a lot");
const wrong = (change) => {
	const zones = structuredClone(small);
	change(zones);
	return problem(() => readCode(pack(zones)));
};
assert.equal(await wrong((z) => z.push(z[0])), "broken", "the same zone twice");
assert.equal(await wrong((z) => z[0].sorts.reverse()), "broken", "sorts in the wrong order");
assert.equal(await wrong((z) => z[0].sorts[0].places.reverse()), "broken", "places in the wrong order");
assert.equal(await wrong((z) => { z[0].sorts[0].kind = 3; }), "broken", "unknown kind");
assert.equal(await wrong((z) => { z[0].sorts[0].places[0][2] = 0; }), "broken", "gathered zero times");
assert.equal(await wrong((z) => { z[0].sorts[1].places[0] = [1000, 0, 1]; }), "broken", "outside the map");
assert.equal(await problem(() => readCode(packBytes(Buffer.alloc(0)))), "broken", "nothing in it");

// Sending and deleting
let isHuman = true;
globalThis.fetch = async (url, { body }) => {
	assert.equal(url, "https://challenges.cloudflare.com/turnstile/v0/siteverify");
	assert.equal(JSON.parse(body).secret, "secret");
	return Response.json({ success: isHuman });
};
const env = {
	DB: database(), TURNSTILE_SITE_KEY: "site", TURNSTILE_SECRET_KEY: "secret",
	LEGAL_NAME: "Test <b>Name</b>", LEGAL_ADDRESS: "Street 1|12345 Town", LEGAL_EMAIL: "test@example.com",
};
const post = async (handler, body, ip = "192.0.2.1", settings = env) => {
	const text = typeof body === "string" ? body : JSON.stringify(body);
	const request = new Request("https://example.com/", { method: "POST", body: text, headers: { "Content-Length": text.length, "CF-Connecting-IP": ip } });
	const response = await handler({ request, env: settings });
	return { status: response.status, ...(await response.json()) };
};
const rows = async (table) => (await env.DB.prepare(`SELECT * FROM ${table}`).run()).results;

const closed = { ...env, LEGAL_NAME: "" };
assert.equal((await post(send, { code, token: "t" }, "192.0.2.1", closed)).error, "closed", "takes nothing without the legal notice");
assert.equal((await (await settings({ env: closed })).json()).siteKey, null);
assert.equal((await (await settings({ env })).json()).siteKey, "site");

const sent = await post(send, { code, token: "t" });
assert.match(sent.number, /^[2-9A-HJKMNP-Z]{4}-[2-9A-HJKMNP-Z]{4}$/);
assert.equal(sent.places, 3); assert.equal(sent.zones, 1);
const [row] = await rows("collections");
assert.deepEqual(Object.keys(row), ["number", "day", "hash", "places", "code"], "nothing about the sender");
assert.equal(row.code, code);
assert.ok(!JSON.stringify(await rows("tries")).includes("192.0.2"), "no IP address is saved");
assert.equal((await post(send, { code, token: "t" })).error, "known");
isHuman = false;
assert.equal((await post(send, { code: large, token: "t" })).error, "check");
isHuman = true;
assert.equal((await post(send, { code: "FS1.abc", token: "t" })).error, "broken");
for (const body of ["", "null", "[]", "{", { code }, { code: 1, token: 2 }, "x".repeat(200000)]) {
	assert.equal((await post(send, body)).status, 400);
}
assert.equal((await rows("collections")).length, 1);
assert.equal((await post(remove, { number: "2222-2222" }, "192.0.2.2")).error, "unknown");
assert.equal((await post(remove, { number: ` ${sent.number.toLowerCase()} ` }, "192.0.2.2")).deleted, true);
assert.equal((await rows("collections")).length, 0);

for (let i = 0; i < 10; i++) {
	assert.equal((await post(remove, { number: "2222-2222" }, "192.0.2.3")).error, "unknown");
}
assert.equal((await post(remove, { number: "2222-2222" }, "192.0.2.3")).error, "often");
assert.equal((await post(send, { code, token: "t" }, "192.0.2.3")).error, "often", "one limit for both");
await env.DB.prepare("UPDATE tries SET time = time - 4000").run();
assert.ok((await post(send, { code, token: "t" }, "192.0.2.3")).number, "free again after an hour");
assert.equal((await rows("tries")).length, 1);

await env.DB.prepare("UPDATE collections SET day = '2000-01-01'").run();
assert.ok((await post(send, { code: large, token: "t" }, "192.0.2.4")).number);
assert.equal((await rows("collections")).length, 1, "old collections go");
await env.DB.prepare("WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 1000) INSERT INTO collections SELECT 'n' || i, (SELECT day FROM collections LIMIT 1), 'h' || i, 1, 'c' FROM n").run();
assert.equal((await post(send, { code, token: "t" }, "192.0.2.5")).error, "full");

// Legal pages
const notice = await (await legal({ env })).text();
assert.ok(notice.includes("Test &#60;b&#62;Name") && !notice.includes("<b>Name"), "text from the settings is escaped");
assert.ok(notice.includes("Street 1\n12345 Town"));
assert.ok((await (await privacy({ env })).text()).includes("mailto:test@example.com"));
assert.ok((await (await legal({ env: closed })).text()).includes("isn't open yet"));

console.log("All tests passed");
