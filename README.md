# FarmScout

FarmScout is a World of Warcraft addon in the LimoUI Suit. It records what you farm: loot, value and gold per hour for each session.

Open the window with the minimap button or `/farmscout`. It has four tabs: this session, the best spots, the route and the history. Right-click the minimap button for the map HUD. The cog in the window opens the options, where you can also change what the right-click does.

- `/farmscout start` starts a session and opens the window.
- `/farmscout pause` pauses it, or lets it go on. Paused, neither time nor loot counts.
- `/farmscout stop` stops and saves it.
- `/farmscout hud` opens and closes the map HUD. You can also set a key for it in the game's key bindings, under AddOns.
- `/farmscout route` shows your route on the zone's map. It is on the world map too: the FarmScout button beside the map has a menu for what you see there.
- `/farmscout options` opens the options.

A session goes on after a relog or `/reload`. Only time in the game counts.

Items count at their vendor price. If MarketKeeper is installed and offers `MarketKeeper.GetPrice(itemID)`, returning copper for one item or nil, FarmScout uses that price instead. This needs a MarketKeeper version newer than 1.0.0.

For the best spots, each map is divided into areas of 20% of its width and height. FarmScout saves what you loot in an area and how long you are there. Gold per hour shows after 3 minutes in an area.

The Route tab and the world map color the areas where you fight during a session. They go from yellow over orange to red, the more fights you have there and the longer you are in combat. A fight that starts at the moment you gather doesn't count, as herbs and ore can spawn enemies.

## Map HUD

The map HUD is the game's own minimap, moved around your character while the HUD is open and put back when you close it. So the normal minimap and its buttons are gone meanwhile. Herbs and ore show up if you track them, with the game's own icons.

Close it with the X on the strip with the numbers. Click that strip to open the window, or drag it somewhere else.

The white line is your trail while the HUD is open. The thin rings are at 50, 100 and 200 yards. The colored ring is about where herbs and ore show up; that distance differs per zone, so you can change it in the options, together with the size of the icons and how clearly the terrain shows.

The dashed route, with arrows for the direction, goes round the places where you gathered with FarmScout, once there are three on a map. The HUD doesn't open in instances, and it closes when you enter one. It can't be open together with FarmHud.

## Tests

`lua5.1 tests/run.lua` from this folder tests the tracking outside the game.

## Website

The folder `website` is the page where players will send in their herb and ore spots. It isn't part of the addon, so leave it out of the release zip and the AddOns folder. Its own [README](website/README.md) says how it works.

## License

MIT
