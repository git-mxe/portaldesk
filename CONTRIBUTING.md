# Contributing to PortalDesk

Thanks for helping. A few things make a change easy to accept.

## Reporting a bug

Open an issue and include:

- What you did, what you expected, and what happened instead.
- The output of `/pd log 50`, copied from chat, from just after it happened. It lists what PortalDesk did and why.
- Your game version and faction.

## Making a change

1. Fork the repo and make a branch for your change.
2. Keep one change per pull request. A bug fix and a new feature are two pull requests.
3. Add or update a check in `tests/run.lua` that shows the change works. If the addon calls a WoW function the test stub doesn't have yet, add it to `tests/wow.lua`.
4. Run the tests from the `PortalDesk` folder and make sure they all pass:

   ```
   cd PortalDesk
   lua ../tests/run.lua
   ```

5. Try it in game if you can. In the pull request, say what you saw.
6. Update `PortalDesk/README.md` if the change alters something a player can see or do.

## Style

- Plain Lua, no libraries.
- Rules that don't need the game, such as who has paid or what happens next, go in `Logic.lua` or `Match.lua`, so they're easy to test.
- Player-facing text should be short and plain: "Too far to trade", not "Target out of interaction range".
- Comments explain why, not what.

## Ideas

Issues labelled `good first issue` are a good place to start.
