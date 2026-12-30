# FarmScout

FarmScout is a World of Warcraft addon in the LimoUI Suit. It records what you farm: loot, value and gold per hour for each session.

Open the window with the minimap button or `/farmscout`. It has four tabs: this session, the best spots, the route and the history. Right-click the minimap button for the options.

- `/farmscout start` starts a session and opens the window.
- `/farmscout pause` pauses it, or lets it go on. Paused, neither time nor loot counts.
- `/farmscout stop` stops and saves it.
- `/farmscout route` shows your route on the zone's map. It is on the world map too: the FarmScout button beside the map has a menu for what you see there.
- `/farmscout options` opens the options.

A session goes on after a relog or `/reload`. Only time in the game counts.

Items count at their vendor price. If MarketKeeper is installed and offers `MarketKeeper.GetPrice(itemID)`, returning copper for one item or nil, FarmScout uses that price instead. MarketKeeper 1.0.0 doesn't offer it yet.

For the best spots, each map is divided into areas of 20% of its width and height. FarmScout saves what you loot in an area and how long you are there. Gold per hour shows after 3 minutes in an area.

## Tests

`lua5.1 tests/run.lua` from this folder tests the tracking outside the game.

## License

MIT
