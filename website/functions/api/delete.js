import { answer, isOpen, isTooOften, prepare, readBody } from "../../server/shared.js";

export async function onRequestPost({ request, env }) {
	if (!isOpen(env)) {
		return answer({ error: "closed" }, 503);
	}
	const body = await readBody(request, 1000);
	if (typeof body?.number !== "string") {
		return answer({ error: "unknown" }, 400);
	}
	await prepare(env);
	if (await isTooOften(request, env)) {
		return answer({ error: "often" }, 429);
	}
	const number = body.number.toUpperCase().replace(/[^A-Z0-9]/g, "");
	const deleted = await env.DB.prepare("DELETE FROM collections WHERE number = ?").bind(number).run();
	return deleted.meta.changes > 0 ? answer({ deleted: true }) : answer({ error: "unknown" }, 404);
}
