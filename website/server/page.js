// The legal pages. Name, address and email come from the settings in Cloudflare.
const escape = (text) => String(text).replace(/[&<>"']/g, (letter) => `&#${letter.charCodeAt(0)};`);

// The address goes over several lines. In the settings, a line break or "|" separates them.
export function contact(env) {
	if (!(env.LEGAL_NAME && env.LEGAL_ADDRESS && env.LEGAL_EMAIL)) {
		return `<p>This page isn't open yet. The details will be here before it takes any spots.</p>`;
	}
	const address = env.LEGAL_ADDRESS.split(/[|\n]/).map((line) => line.trim()).join("\n");
	const email = escape(env.LEGAL_EMAIL);
	return `<p class="address">${escape(env.LEGAL_NAME)}\n${escape(address)}</p>\n<p>Email: <a href="mailto:${email}">${email}</a></p>`;
}

export function page(title, content) {
	return new Response(`<!DOCTYPE html>
<html lang="en">
<head>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width, initial-scale=1">
	<meta name="robots" content="noindex">
	<title>${title} - FarmScout</title>
	<link rel="icon" href="/icon.png">
	<link rel="stylesheet" href="/style.css">
</head>
<body>
<div class="page">
	<header>
		<a class="brand" href="/"><img src="/icon.png" alt="" width="40" height="40">FarmScout</a>
		<nav><a href="/delete">Delete a collection</a><a class="get" href="https://addons.wago.io/addons/farmscout">Get FarmScout</a></nav>
	</header>
	<main class="stack narrow">
<h1>${title}</h1>
${content}
	</main>
	<footer><a href="/privacy">Privacy</a><a href="/legal">Legal notice (Impressum)</a></footer>
</div>
</body>
</html>`, {
		headers: {
			"Content-Type": "text/html; charset=utf-8",
			"Content-Security-Policy": "default-src 'none'; style-src 'self'; img-src 'self'; font-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
			"Referrer-Policy": "no-referrer",
			"X-Content-Type-Options": "nosniff",
			"X-Robots-Tag": "noindex",
		},
	});
}
