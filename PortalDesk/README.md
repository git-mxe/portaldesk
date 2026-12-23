# PortalDesk

Sell mage portals from a city without the busywork. PortalDesk finds buyers in chat, invites them, asks where they're going, checks they've paid, and takes them out of your group once they've gone through. You accept trades and click portals.

It works for both factions and only offers portals you know.

## Install

Copy the `PortalDesk` folder into `World of Warcraft/_forever_/Interface/AddOns/` and restart the game.

## Quick start

1. Set your price: `/pd price 50s` (the default is 50s).
2. Bind **Next action** under Options › Keybindings › AddOns › PortalDesk. One key then does whatever is next: accept a trade, cast a portal, or remove someone. You can also click the big button instead.
3. Optionally bind **Advertise** in the same place.
4. Visit a reagent vendor once, so PortalDesk learns what a Rune of Portals costs. `/pd rune 10s` sets it by hand instead.

Stand in a city and wait. Customers appear on their own.

## The window

**Header.**

- The badge next to the title shows whether the shop is **Open** (green dot) or **Paused** (grey dot). It's a status, not a button.
- **Advertise** sends your advert. While the next one is coming up it says **Advert in 42s** and fills with a violet bar. When one is due it turns orange and says **Advertise now**.
- **Pause** (amber) stops inviting and advertising. While paused, the main button turns green and says **Open shop**.
- **-** shrinks the window to the header and the main button, handy in a rush. **+** brings the list back.
- **x** hides the window. Type `/pd` to bring it back.

**Main button.** The one thing to do next. Its colour says what kind of thing it is: green to accept a trade or reopen the shop, violet to cast a portal (with the spell's icon), red to remove someone. When there's nothing to do it says **Waiting for customers**.

**Destinations.** Customers are grouped under the city they're going to. Each city has a box with the portal's icon, and a count such as **2 of 3 paid** that goes up with every payment. The box tells you what that portal needs:

| Box | Meaning |
| --- | --- |
| Solid violet, **Cast: Undercity** | Someone has paid. Click it, or press your key, to cast. |
| Violet outline with a countdown | The portal is up. Nobody needs a recast while it lasts. |
| Grey, **Portal: Undercity** | Waiting for someone to pay. |
| **Where to?** | Customers who haven't named a city yet. Their message is shown on the row. |

Cities with someone ready to go move to the top. People waiting for a party spot show as one "waiting in line" count at the bottom.

**Customers.** Each row has a label on the left saying whether they've paid, their name, and two buttons on the right. Hover a name to see the message they sent.

| Label | Meaning |
| --- | --- |
| **INVITED** (blue) | Invite sent, not joined yet |
| **UNPAID** (amber) | In your group, hasn't paid |
| **PART PAID** (amber) | Paid some of the price |
| **PAID** (green) | Paid in full |
| **PAID, AWAY** (amber) | Paid, but has wandered out of the city. Their portal waits for them. |
| **IDLE** (orange) | Joined but hasn't paid for a while |

The first button says what to do with that customer:

| Button | When |
| --- | --- |
| **Invite** (blue) | They're not in your group yet. Click to send the invite again. |
| **Trade** (bright green) | They owe you gold and are close enough. Click to open the trade. |
| **Too far to trade** (grey) | They owe you gold but are out of range. It turns into Trade as they walk up. |
| **Trading** | Their trade window is open. |
| **Paid** (green outline) | They've paid. Nothing to do. |

**x** takes someone out of the group and off the list. Right-click it to blacklist them as well.

**Earnings panel.** At the bottom: gold earned this session in green, when the session started, portals sold, portals cast, and the Rune of Portals left in your bags (orange under 5). Hover it for this session and all time. Under it are two buttons, **Open ledger** and **Reset session**.

## How a sale goes

1. Someone whispers you ("port to org?", "uc pls") or asks in city chat ("WTB portal to UC"). PortalDesk invites them and whispers your price. If your group is full, they're told their place in line and invited when a spot opens.
2. If they didn't say where they're going, PortalDesk asks in party chat. Typos and short names work: "orgrimar", "tb", "thunder bluf", "dazar alor". If it's unclear, such as "dal" when you know both Dalarans, it asks which one.
3. They open a trade, or you click their **Trade** button. Accept it in the trade window or with the main button, which only lights up once they've offered the full price and you're giving nothing. If they pay short, they're asked for the rest. Payment counts the gold you actually received, tips included.
4. The city's box turns violet and says **Cast**. Click it or press your key.
5. When they go through, they drop off the list straight away and are taken out of your group on your next click.

Anyone who pays while that city's portal is still up (8 seconds or more left) is told it's up and sent through it, with no recast. A customer still standing there when it closes gets one free recast.

A normal sale sends two messages: the invite whisper with the destination and price, and "Portal to X is up. Thanks for your business!". Every message PortalDesk sends starts with "[PortalDesk]".

### A whisper that only says "inv"

Someone who whispers just "inv", "invite" or "can I get an inv" wants a portal but hasn't said where. PortalDesk whispers back with your cities and price and asks where to. When they answer with a city, they're invited like anyone else. The list shows how many people were asked. Anyone who doesn't answer within 5 minutes is dropped. A bare "inv" in public chat is ignored, and so is "inv for water" or "inv to guild".

### Who isn't treated as a customer

- People asking for water, food, tables, summons, buffs or dungeon groups.
- Other mages advertising: anyone linking a portal spell, or listing three or more cities.
- Anyone not in your city. "wtb port uc > og" while you're in Orgrimmar means they're in Undercity. Asking for a portal to the city you're in means they're elsewhere.
- Anyone on your blacklist.

You can change which words count in the options.

### Problems PortalDesk handles for you

- **Declined, already in a group, or invited you instead.** They're taken off the list and their spot goes to the next person. Someone already in a group is told once to leave it and whisper you again.
- **Joined from another zone without paying.** They're told why and removed.
- **Never pays.** Anyone in your group for 3 minutes without paying is told and removed.
- **Takes a portal without paying.** They're removed.
- In both of the last two cases they're also blacklisted and ignored from then on, unless you switch that off in the options.
- **WoW Forever's gold-trade (RMT) warning.** The main button says **Trade warning: wait** while the warning's Accept is locked, then **Confirm trade warning**. Only a popup about trade, gold or money, during a trade, is confirmed this way. Anything else is left for you.
- **A trade doesn't open.** PortalDesk says so in chat and writes WoW's reason, such as "Target is busy", to `/pd log`.

## Why some things need a click

Casting a portal always needs your click or key press. That's Blizzard's rule for addons. WoW Forever also needs a click or key press to take someone out of your group or to send an advert. So those happen on your next click of any PortalDesk button, the trade window's Accept button or the game world, or on your next key press. In a rush you're clicking constantly, so this happens as you work.

## Advertising

Your advert is your price and every portal you can make, minus the city you're in. Each advert is a /yell and, in a city, a post in Trade chat (/2).

While the shop is open, the **Advertise** button counts down to the next advert (every 60 seconds by default). When it's due, the button turns orange and your next click or key press sends it. You can also click it at any time, at most once a minute.

PortalDesk checks that each advert appears in chat. `/pd log` shows whether it did.

To change the text, the timing, or whether adverts go to Trade chat, use the options or the commands below.

## Earnings and the ledger

Gold is recorded when a trade completes, tips included. Every trade that brings in gold counts as a sale. Totals survive `/reload` and logging out.

**Open ledger** opens a window next to PortalDesk:

- Gold earned this session, gold per hour, customers (paid out of total) and how many were blacklisted.
- Every customer from the last two days, newest first: time, name, destination and what they paid. Blacklisted customers are in red.
- Hover a row for their message and why they left. Scroll with the mouse wheel.

Entries older than two days are deleted when you log in, and the ledger never keeps more than 400, so it stays small.

**Reset session** starts a new session. Click it once and it turns red and says **Click again to reset**. Click again within 3 seconds. The old session is kept in history, and all-time totals don't change.

## Options

Press Escape, then Options, then AddOns, then **PortalDesk**. `/pd options` opens the same page. It has three tabs:

- **General.** Your price. Where to listen for portal requests: whispers, /say and /yell, and Trade and General chat, each on or off. Advert reminders, how often, Trade chat posts and the advert text. Whether people who don't pay are blacklisted automatically.
- **Chat words.** The words that make a message a portal request ("port", "portal", "tp" and common typos), and the words that mean it isn't one ("water", "summon", "buff" and so on). Click a built-in word to switch it off, and again to switch it back on. Type your own word or phrase, such as "mage port", and click Add. Click your word to remove it.
- **Blacklist & friends.** Everyone you've blacklisted, with the reason, and an Unblock button. Type a name to block someone. **Friends** get free portals and are never blacklisted. They're marked paid as soon as they join, so the main button goes straight to the portal.

## Commands

| Command | Does |
| --- | --- |
| `/pd` | Show or hide the window |
| `/pd options` | Open the options |
| `/pd on` / `/pd off` | Open or pause the shop |
| `/pd price 50s` | Portal price |
| `/pd rune 10s` | Rune of Portals price, if you don't want to visit a vendor |
| `/pd ad` | Send your advert now |
| `/pd adtext <text>` / `/pd adtext reset` | Your own advert text, or back to the automatic one |
| `/pd autoad on` / `off` | Advert reminders on a timer, or only when you click Advertise |
| `/pd adevery <seconds>` | How often the advert comes round (default 60, at least 60) |
| `/pd trade on` / `off` / `<seconds>` | Also post adverts in Trade chat in cities, and at most how often (default 60) |
| `/pd ledger` | Session and all-time sales, portals, runes, rune cost and profit |
| `/pd runes` | Runes in your bags, what they cost and what they'll earn |
| `/pd reset` | Start a new session (the old one is kept in history) |
| `/pd remove <name>` | Take someone out of the group and off the list |
| `/pd blocked` | Who's blacklisted and why |
| `/pd block <name>` / `/pd unblock <name>` | Blacklist someone, or take them off it |
| `/pd friend <name>` / `/pd unfriend <name>` | Free portals for someone, never blacklisted |
| `/pd list` | Portals PortalDesk found in your spellbook |
| `/pd clear` | Forget the current customer list |
| `/pd log` | The last 20 things PortalDesk did (`/pd log 50` for more). Useful when something looks wrong |
| `/pd frame` | Log the name of the window under your mouse |
