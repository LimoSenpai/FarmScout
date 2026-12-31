import { contact, page } from "../server/page.js";

export function onRequestGet({ env }) {
	return page("Privacy", `<p>In short: you send places on a map, not who you are. There are no accounts, no ads and no statistics about visitors.</p>
<div><h2>Who is responsible</h2>${contact(env)}</div>
<div><h2>When you open your link</h2><p>Your spots are in the part of the link after the #. Your browser doesn't send that part to the website. The page reads it on your own device, and nothing is saved until you press "Send my spots".</p></div>
<div><h2>What is saved when you send</h2><ul>
<li>The places, which herb or ore it was, and how often you gathered it there.</li>
<li>The day it arrived and a random number, with which you can delete it.</li>
</ul><p>There is no character name, realm or IP address with it. The purpose is a shared map that comes with FarmScout. The legal basis is your consent when you press the button (Art. 6(1)(a) GDPR). You can take it back at any time by <a href="/delete">deleting your collection</a>. Places that are already in a released version of FarmScout can't be called back, but they don't show whose they were.</p>
<p>A collection is kept for up to 12 months. Older ones are removed when the next collection arrives.</p></div>
<div><h2>Protection against abuse</h2><p>When you send or delete a collection, a code made from your IP address is saved together with the time, so that one connection can't flood the page. The IP address itself isn't saved. Codes older than an hour are removed the next time someone sends or deletes something. They are not linked to your spots.</p>
<p>When you press "Send my spots", the page loads Turnstile from Cloudflare, which checks that you are not a bot. Cloudflare receives your IP address and technical details of your browser for this, and also uses them to improve Turnstile. More about it is in <a href="https://www.cloudflare.com/turnstile-privacy-policy/">Cloudflare's Turnstile privacy text</a>. The legal basis for both is the interest in keeping the website and its data free of abuse (Art. 6(1)(f) GDPR).</p></div>
<div><h2>Hosting</h2><p>This website runs at Cloudflare, Inc., 101 Townsend St, San Francisco, CA 94107, USA. To show you a page, Cloudflare has to process your IP address and the usual details that a browser sends. This can happen outside the EU. Cloudflare's <a href="https://www.cloudflare.com/cloudflare-customer-dpa/">data processing addendum</a> describes how it protects this data. The legal basis is the interest in running this website (Art. 6(1)(f) GDPR).</p></div>
<div><h2>Your rights</h2><p>You can ask what is saved about you, and have it corrected, deleted, limited or handed over. You can object to processing that is based on an interest. As collections aren't linked to a person, yours can only be found with its number. You can also complain to a data protection authority, for example the one where you live.</p></div>`);
}
