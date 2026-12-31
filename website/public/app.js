import { findCode, readCode } from "./format.js";
import { zoneName } from "./zones.js";

const $ = (id) => document.getElementById(id);
const CODE_ERRORS = {
	none: "There is no code in here. Copy it in FarmScout with Ctrl+C and paste it.",
	broken: "This code is incomplete or damaged. Copy it again in FarmScout and paste the whole text here.",
	newer: "This code is from a newer FarmScout than this page knows. Reload the page and try again.",
	big: "This code is too long for one collection.",
};
const SEND_ERRORS = {
	closed: "This page doesn't take spots yet. Please try again later.",
	often: "That was a lot in a short time. Please try again in an hour.",
	full: "No more collections fit in today. Please try again tomorrow.",
	check: "The check against bots didn't work. Please try again.",
	known: "Exactly these spots were sent before. You can press \"I sent them\" in the game.",
};
const SEND_FAILED = "Your spots could not be sent. Please try again in a few minutes.";

let code; // What is shown and would be sent
let siteKey;

function show(id) {
	for (const section of ["start", "look", "done"]) {
		$(section).hidden = section !== id;
	}
	window.scrollTo(0, 0);
}

function say(id, text) {
	$(id).textContent = text || "";
	$(id).hidden = !text;
}

const count = (number, one, many) => `${number.toLocaleString("en")} ${number === 1 ? one : many}`;
const describe = (total, zones) => `${count(total, "place", "places")} in ${count(zones, "zone", "zones")}`;

function draw(tag, attributes) {
	const element = document.createElementNS("http://www.w3.org/2000/svg", tag);
	for (const name in attributes) {
		element.setAttribute(name, attributes[name]);
	}
	$("map").append(element);
}

function showZone(zone, button) {
	for (const other of $("zones").children) {
		other.setAttribute("aria-pressed", other === button);
	}
	$("map").replaceChildren();
	$("map").setAttribute("aria-label", `Your ${count(zone.places.length, "place", "places")} in ${zoneName(zone.map)}`);
	for (let i = 1; i < 10; i++) {
		draw("path", { class: "grid", d: `M${i * 120} 0V800M0 ${i * 80}H1200` });
	}
	const size = zone.places.length > 500 ? 6 : 11;
	for (const { x, y, kind } of zone.places) {
		const cx = x * 1.2, cy = y * 0.8;
		if (kind === "herb") {
			draw("circle", { class: "herb", cx, cy, r: size });
		} else {
			draw("path", { class: "ore", d: `M${cx} ${cy - size}l${size} ${size}-${size} ${size}-${size}-${size}z` });
		}
	}
}

// Shows what is in a link or code. Nothing leaves the browser here.
async function open(text) {
	let found;
	try {
		const next = findCode(text);
		found = await readCode(next);
		code = next;
	} catch (error) {
		code = undefined;
		show("start");
		say("codeError", CODE_ERRORS[error.problem] || CODE_ERRORS.broken);
		return;
	}
	say("codeError");
	say("sendError");
	$("send").disabled = false;
	$("send").textContent = "Send my spots";
	$("summary").textContent = `Your link holds ${describe(found.total, found.zones.length)}. Nothing has been sent yet.`;
	$("zones").replaceChildren();
	const zones = found.zones.sort((a, b) => b.places.length - a.places.length);
	for (const zone of zones) {
		const herbs = zone.places.filter((place) => place.kind === "herb").length;
		const button = document.createElement("button");
		const name = document.createElement("b");
		const counts = document.createElement("span");
		name.textContent = zoneName(zone.map);
		counts.textContent = `${herbs} herb, ${zone.places.length - herbs} ore`;
		button.append(name, counts);
		button.addEventListener("click", () => showZone(zone, button));
		$("zones").append(button);
	}
	showZone(zones[0], $("zones").firstChild);
	show("look");
	$("look").querySelector("h1").focus();
}

async function call(path, body) {
	const response = await fetch(path, body && {
		method: "POST",
		headers: { "Content-Type": "application/json" },
		body: JSON.stringify(body),
	});
	return response.json();
}

// Cloudflare's check. It is only loaded once the player wants to send.
function loadCheck() {
	return new Promise((resolve, reject) => {
		if (window.turnstile) {
			resolve();
			return;
		}
		const script = document.createElement("script");
		script.src = "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit";
		script.onload = resolve;
		script.onerror = () => {
			script.remove();
			reject(new Error("check"));
		};
		document.head.append(script);
	});
}

async function getToken() {
	await loadCheck();
	$("check").replaceChildren();
	const box = document.createElement("div");
	$("check").append(box);
	return new Promise((resolve, reject) => {
		window.turnstile.render(box, {
			sitekey: siteKey,
			theme: "dark",
			callback: resolve,
			"error-callback": () => reject(new Error("check")),
		});
	});
}

$("send").addEventListener("click", async () => {
	const sending = code;
	$("send").disabled = true;
	$("send").textContent = "Sending…";
	say("sendError");
	try {
		if (!siteKey) {
			siteKey = (await call("/api/settings")).siteKey;
			if (!siteKey) {
				throw new Error("closed");
			}
		}
		const token = await getToken();
		if (sending !== code) {
			return; // Another link was opened meanwhile
		}
		const answer = await call("/api/send", { code: sending, token });
		if (!answer.number) {
			throw new Error(answer.error);
		}
		$("received").textContent = `${describe(answer.places, answer.zones)}.`;
		$("number").textContent = answer.number;
		// So that a reload doesn't offer the same spots again
		history.replaceState(null, "", "/");
		code = undefined;
		show("done");
		$("done").querySelector("h1").focus();
	} catch (error) {
		if (sending === code) {
			say("sendError", SEND_ERRORS[error.message] || SEND_FAILED);
			$("send").disabled = false;
			$("send").textContent = "Send my spots";
		}
	} finally {
		$("check").replaceChildren();
	}
});

$("paste").addEventListener("submit", (event) => {
	event.preventDefault();
	open($("code").value);
});

// A second link pasted into the same tab only changes the part after the #
function start() {
	if (location.hash.length > 1) {
		open(location.hash);
	} else if (!code && $("done").hidden) {
		show("start");
	}
}
window.addEventListener("hashchange", start);
start();
