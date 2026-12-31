import { contact, page } from "../server/page.js";

export function onRequestGet({ env }) {
	return page("Legal notice (Impressum)", `<div><h2>Responsible for this website</h2>${contact(env)}</div>
<div><h2>About this website</h2><p>FarmScout is a free addon for World of Warcraft, made as a hobby. It is not made or supported by Blizzard Entertainment.</p></div>`);
}
