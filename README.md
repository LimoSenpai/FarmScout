# FarmScout

FarmScout is a World of Warcraft addon in the LimoUI Suit. It records what you farm: loot, value and gold per hour for each session.

Open the window with the minimap button or `/farmscout`. It has five tabs: this session, the best spots, the route, the warband bank and the history. Right-click the minimap button for the map HUD. The cog in the window opens the options, where you can also change what the right-click does.

- `/farmscout start` starts a session and opens the window.
- `/farmscout pause` pauses it, or lets it go on. Paused, neither time nor loot counts.
- `/farmscout stop` stops and saves it.
- `/farmscout hud` opens and closes the map HUD. You can also set a key for it in the game's key bindings, under AddOns.
- `/farmscout route` shows your route on the zone's map. It is on the world map too: the FarmScout button beside the map has a menu for what you see there.
- `/farmscout share` opens the window for sharing your spots.
- `/farmscout bank` opens the Warband bank tab.
- `/farmscout options` opens the options.

A session goes on after a relog or `/reload`. Only time in the game counts. In an instance, such as a dungeon or a delve, it pauses by itself, because the game can hide loot from addons there. It goes on when you leave. If you farm in instances, click Resume there or turn this off in the options.

Items count at their vendor price. If MarketKeeper is installed and offers `MarketKeeper.GetPrice(itemID)`, returning copper for one item or nil, FarmScout uses that price instead. This needs a MarketKeeper version newer than 1.0.0.

For the best spots, each map is divided into areas of 20% of its width and height. FarmScout saves what you loot in an area and how long you are there. Gold per hour shows after 3 minutes in an area.

The Route tab and the world map color the areas where you fight during a session. They go from yellow over orange to red, the more fights you have there and the longer you are in combat. A fight that starts at the moment you gather doesn't count, as herbs and ore can spawn enemies.

The route goes through up to 20 areas where herbs and ore were worth most for the time you spent there, because a picked node often seems to come back at another spot nearby. An area is about 200 yards wide, and two of them are at least 250 yards apart. Smaller maps in a zone, such as Silvermoon City in Eversong Woods, are part of the zone's route. Chests don't count.

If you have the addon GatherMate2_Data, which needs GatherMate2, the route also counts its herb and ore locations. Then there is a route in zones where you never farmed too. The longer you farm in an area, the more your own finds count there. FarmScout only reads that data and saves none of it, and there is a switch for it in the options.

On the Route tab, or in the menu beside the world map, you choose whether it is for herbs, ore or both.

FarmScout also saves when and where you gathered each herb or ore during a session, at most 2000 per map. This stays on your computer unless you share it. It is also meant for finding out how soon nodes come back, which nothing shows yet.

## Share my spots

The Route tab has a button **Share my spots**. An addon can't send anything itself, so it gives you a link to [farmscout.pages.dev](https://farmscout.pages.dev). You open it in your browser, see your spots on a map there, and send them if you like. If the link gets too long, you get a code to paste into the page instead.

It holds where you gathered, which herb or ore, and how often. It doesn't hold your name, realm, times, gold, or anything from GatherMate2. After you click "I sent them", the next link holds only new places. Your own finds, route and best spots stay as they are. If sending didn't work, "Share all again" makes a link with everything. The places are meant for a map that comes with a later version of FarmScout.

## Warband bank

FarmScout can put what you gathered into the warband bank when you open a bank. This is off until you turn on "Store gathered items" on the Warband bank tab or in the options. There you also choose:

- what to store: herbs and ore, only one of them, materials (also cloth, leather, meat, fish and elements), or everything that the game calls a crafting reagent, such as motes.
- how much of it: only what this character looted since it was last stored, or everything of that kind in the bags.
- how many of each item always stay in your bags.
- whether a chat line lists what was stored or taken out.

It fills up stacks that are already in the bank first. After that it uses empty slots, in tabs that you set to reagents before others. Items that can still be refunded stay in your bags. Loot that the game hides from addons, as it can in instances, doesn't count as looted.

FarmScout can also take items out, for example materials for a crafter. Each crafting profession has its own list, for all your characters that have it at the highest level. The lists are on the Warband bank tab. The tab shows the reagents in the warband bank. Click one to add it, or drop one from your bags on the list, and type how many of it to have in the bags. When one of these characters opens a bank, FarmScout takes out what is missing. "Take out now" does the same while the bank is open. An empty list takes nothing out. Storing leaves the amounts on the list in the bags of these characters.

The highest level is the one of the current expansion, such as 100/100 in Midnight Alchemy. A character who only has it at the highest level in an older expansion takes nothing out. If a character has two such professions with the same item, the larger amount counts.

The list shows the warband bank as it was when you last opened a bank, only with what professions need.

## Map HUD

The map HUD is the game's own minimap, moved around your character while the HUD is open and put back when you close it. So the normal minimap and its buttons are gone meanwhile. Herbs and ore show up if you track them, with the game's own icons.

Close it with the X on the strip with the numbers. Click that strip to open the window, or drag it somewhere else.

The white line is your trail while the HUD is open. The two thin rings are at 50 and 100 yards. The colored ring is about where herbs and ore show up; that distance differs per zone, so you can set it in steps of 5 yards. In the options you can turn each ring on or off and change its distance, and also set the size of the icons and how clearly the terrain shows.

The dashed route, with arrows for the direction, goes through your richest areas, once there are three on a map. The HUD doesn't open in instances, and it closes when you enter one. The same colors as on the Route tab show where you often fight; you can turn them off in the options. It can't be open together with FarmHud. If both addons are on, FarmScout asks once whether to turn FarmHud off.

## Tests

`lua5.1 tests/run.lua` from this folder tests the tracking outside the game.

## Website

The folder `website` is the page where players send in their herb and ore spots. It isn't part of the addon, so leave it out of the release zip and the AddOns folder. Its own [README](website/README.md) says how it works.

## License

MIT
