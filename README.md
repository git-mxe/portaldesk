<p align="center"><img src="art/logo.svg" alt="PortalDesk logo" width="128"></p>

<h1 align="center">PortalDesk</h1>

<p align="center"><a href="https://github.com/git-mxe/portaldesk/actions/workflows/tests.yml"><img src="https://github.com/git-mxe/portaldesk/actions/workflows/tests.yml/badge.svg" alt="Tests"></a></p>

A World of Warcraft addon for mages who sell portals. It watches chat for people asking for a portal, invites them, finds out where they're going, checks they've paid, and takes them out of your group once they've gone through. You accept trades and click portals.

Built for **WoW Forever**. It works for both factions and only offers portals you know.

![PortalDesk demo: a customer whispers, is invited, pays and takes a portal](demo/portaldesk-demo.gif)

*The demo is a scripted mock-up of the window, not game footage.*

## What it does

- **Finds customers** in whispers, /say, /yell and city channels like Trade. Typos and short names work ("orgrimar", "tb", "uc"). Someone who whispers just "inv" is asked where to. Requests for water, summons, buffs and dungeon groups, and other mages' adverts, are ignored.
- **Handles the group.** It invites people, queues them when your party is full, asks where they're going, and removes them once they've gone through.
- **Checks payment.** It counts the gold you actually received. The accept button only lights up when someone has offered the full price.
- **Tells you what to do next** with one button, or one key: accept this trade, cast this portal, remove this person.
- **Colour-codes everything.** Amber means unpaid, green means paid, and solid violet means a portal is ready to cast.
- **Advertises** in /yell and Trade chat on a timer you control.
- **Keeps a ledger** of gold earned, gold per hour, and every customer from the last two days.
- **Blacklists people who don't pay**, if you want it to. It also keeps a friends list for free portals.
- **Is configurable** under Escape › Options › AddOns › PortalDesk, including which chat words count as a portal request.

## Install

1. Download the latest zip from [Releases](../../releases), or from CurseForge.
2. Unzip it into `World of Warcraft/_forever_/Interface/AddOns/`, so you end up with `AddOns/PortalDesk/PortalDesk.toc`.
3. Restart the game.

Then set your price with `/pd price 50s`, and bind **Next action** under Options › Keybindings › AddOns › PortalDesk.

The full guide, with every button, setting and command, is in [PortalDesk/README.md](PortalDesk/README.md).

## Development

PortalDesk is plain Lua with no libraries.

| File | What it holds |
| --- | --- |
| `PortalDesk/Destinations.lua` | Portal spells and city names, for both factions |
| `PortalDesk/Match.lua` | Reading chat: is this a portal request, and to where? |
| `PortalDesk/Logic.lua` | Game-free rules: what's next, who has paid, who to remove |
| `PortalDesk/Core.lua` | Events, invites, trades, adverts, saved settings and slash commands |
| `PortalDesk/UI.lua` | The main window and the ledger |
| `PortalDesk/Options.lua` | The settings page in the game's AddOns options |

### Tests

The tests run outside the game. `tests/wow.lua` stands in for the parts of the WoW API the addon uses, and `tests/run.lua` plays through real situations: whispers, trades, short payments, portals, people leaving, the options page. You need [Lua 5.4](https://www.lua.org/download.html).

```
cd PortalDesk
lua ../tests/run.lua
```

It prints any check that fails, then a count such as `541 passed, 0 failed`.

## Support

PortalDesk is free. If it earns you some gold and you'd like to say thanks:

[![Support me on Ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/gitmxe)

## Contributing

Bug reports and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence

[MIT](LICENSE)
