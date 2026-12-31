import { answer, isOpen } from "../../server/shared.js";

export function onRequestGet({ env }) {
	return answer({ siteKey: isOpen(env) ? env.TURNSTILE_SITE_KEY : null });
}
