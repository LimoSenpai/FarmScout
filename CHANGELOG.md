# Changelog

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
