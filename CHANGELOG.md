# Changelog

## 1.4.1

### Fixed

- The lists for crafters no longer run for characters who have the profession at the highest level only in an older expansion.

## 1.4.0

### New

- **Store gathered items in the warband bank.** When you open a bank, FarmScout can put away what you gathered. It is off until you turn it on, on the new Warband bank tab. You choose what to store, from only herbs or ore to all crafting reagents, whether it is only what you looted or everything in your bags, and how many of each item to keep.
- **Take items out for your crafters.** Give each profession a list of items and how many to carry. When a character with that profession at the highest level opens a bank, FarmScout fills the bags up from the warband bank. You find the lists on the new Warband bank tab.
- **Share my spots.** Help other players start with a good route. The button on the Route tab gives you a link to [farmscout.pages.dev](https://farmscout.pages.dev). There you see your spots on a map and decide whether to send them. The link holds where you gathered, which herb or ore, and how often. It doesn't hold your name, realm, times or gold.
- **Routes for herbs, ore or both.** Choose it on the Route tab or in the menu beside the world map.
- **Routes in zones where you never farmed,** if you have the addons GatherMate2 and GatherMate2_Data. Both are optional. The longer you farm in an area, the more your own finds count.
- **Enemy areas on the map HUD,** in the same colors as on the Route tab. You can turn them off.
- **Sessions pause in instances** and go on when you leave. If you farm in instances, turn this off in the options.

### Improved

- Your route now takes you through your most profitable areas, not just to single spots.
- Smaller maps in a zone, such as Silvermoon City in Eversong Woods, are part of the zone's route.
- The Route tab follows you to another zone, and shows how often you gathered on this route and in the whole zone.
- Every distance ring on the map HUD has its own switch and distance. There are two thin rings now instead of three.
- If FarmHud is on too, FarmScout asks once whether to turn it off, as both move the minimap.

### Fixed

- Chests no longer count as stops of the route.
- Best spots count weapons and armor at what a vendor pays for the version you looted. Older finds keep the basic price.
- A map HUD option now also applies if you change it back to its value from before you closed the HUD.

## 1.0.0

The first release. FarmScout records what you farm: your loot, its value and your gold per hour, with a map HUD for gathering.

### Farming sessions

- Start, pause and stop a session in the window or with `/farmscout start`, `pause` and `stop`.
- A session counts your loot, the gold you loot, the Knowledge items and your gold per hour. It goes on after a relog, and offline time doesn't count.
- History keeps your finished sessions. Click one for its loot.

### Where to farm

- Best spots ranks the areas where you loot by gold per hour. Click one to see what you get there and to set a waypoint.
- Your route goes through the places where you gathered, once there are three in a zone. See it on the Route tab and on the world map. Areas where you fight are colored from yellow to red, by number of fights and time in combat. Enemies that spawn when you gather don't count.

### Map HUD

- Puts your minimap around your character, see-through, with herbs, ore, your route and your trail. Your session's numbers and latest loot are below it.
- Open it with the button in the window, a right-click on the minimap button, `/farmscout hud` or a key of your choice.
- The game has only one minimap, so your normal one is gone while the HUD is open. The HUD doesn't open in instances or together with FarmHud.

### Good to know

- Items count at what a vendor pays. Auction House prices need the addon MarketKeeper in a version newer than 1.0.0.
- Works with and without EllesmereUI, and uses your class color. FarmScout also shows in data broker displays, such as EllesmereUI DataBars.
