# FarmScout website

The page where players send in their herb and ore spots, so that a checked and merged map can come with FarmScout. It is online at [farmscout.pages.dev](https://farmscout.pages.dev), on Cloudflare Pages, and every merge to `main` updates it. The button "Share my spots" on FarmScout's Route tab makes the link (`Share.lua`).

## How it works

1. FarmScout packs the finds into a code and shows it as a link: `https://farmscout.pages.dev/#FS1...`. If the link gets too long, it shows only the code, and the player pastes that into the page. Both ways lead to the same view.
2. The page unpacks the code in the browser and shows the spots on a map. The part after the # isn't sent to the server.
3. "Send my spots" loads Cloudflare Turnstile and sends the code to `functions/api/send.js`. It checks the code again, saves it, and answers with a number that can delete it.

`public/format.js` describes the code byte by byte. The addon has to make it exactly like that: in raw deflate, then base64 for web addresses. A code holds no names, times or gold.

What gets refused: a damaged code, exactly the same finds a second time, more than 10 tries per hour from one connection, and everything above 1,000 collections or 10 million characters a day. Whether a map or node number really exists isn't checked here, only later, before a map ships.

## Settings in Cloudflare

The page takes nothing until all of these are set. They never belong into this repository, which anyone can read.

| Name | What it is |
| --- | --- |
| `DB` | Binding to a D1 database. The tables are made with the first request |
| `TURNSTILE_SITE_KEY` | From the Turnstile widget |
| `TURNSTILE_SECRET_KEY` | From the Turnstile widget, saved as a secret |
| `LEGAL_NAME` | Name for the legal notice, saved as a secret |
| `LEGAL_ADDRESS` | Address, with `\|` between the lines, saved as a secret |
| `LEGAL_EMAIL` | Email address, saved as a secret |

In the Pages project: root directory `website`, no build command, output directory `public`.

## Tests

`node tests/run.js` from this folder tests the code format, sending, deleting and the legal pages, without Cloudflare. It needs Node 22.13 or newer.

To open the page on your computer: `npx wrangler pages dev public --d1 DB=test`, with the settings above in a file `.dev.vars`.

## License

MIT, like the addon. The font Barlow in `public/fonts` has its own [license](public/fonts/LICENSE.txt), the SIL Open Font License.
