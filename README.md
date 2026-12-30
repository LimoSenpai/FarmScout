# FarmScout

FarmScout is a World of Warcraft addon in the LimoUI Suit. It records what you farm: loot, value and gold per hour for each session.

- `/farmscout start` starts a session.
- `/farmscout stop` stops and saves it.
- `/farmscout show` shows the running session, or the last one.

A session goes on after a relog or `/reload`. Only time in the game counts.

Items count at their vendor price. If MarketKeeper is installed and offers `MarketKeeper.GetPrice(itemID)`, returning copper for one item or nil, FarmScout uses that price instead. MarketKeeper 1.0.0 doesn't offer it yet.

FarmScout also saves where you gathered on each map, so that it can show the best spots later.

## Tests

`lua5.1 tests/run.lua` from this folder tests the tracking outside the game.

## License

MIT
