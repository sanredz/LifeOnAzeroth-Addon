# CurseForge page (kept in sync by hand)

Paste into authors.curseforge.com -> project -> Description (Markdown mode).
Images load from the public GitHub repo (`media/`), so replacing a file there
with the same name updates the page.

**Summary (one line):**

> Auction house prices, trends and sell rates for your own auction house in WoW: Forever, right in your tooltips.

**Description:**

````markdown
# Life on Azeroth: Market

Auction house prices for WoW: Forever, inside the game. Every auction house in every region is read once an hour, so you see what things actually sell for on your own auction house, how prices are moving, and whether something is worth listing at all.

It stays out of your way: a couple of lines in your item tooltips, and a window you open when you want the full picture.

![The Market: indexes on the left, a chart comparing them](https://raw.githubusercontent.com/sanredz/LifeOnAzeroth-Addon/main/media/market-3.png)

## Getting prices into the game

Addons can't go online, so prices come in from outside the game. Get the addon from CurseForge (you're here) so it keeps itself up to date, then pick one of these two. Both do the same job: find your game, download new prices for your region and ruleset, and keep them fresh while WoW runs.

### Option 1: the companion app

1. Download `LifeOnAzerothCompanion.exe` from the [latest release](https://github.com/sanredz/LifeOnAzeroth-Addon/releases/latest) and run it. There's nothing to install.
2. Type `/reload` in game, or Shift-click the coin by your minimap, to load the newest prices.

It can start with Windows and keeps running in the tray. When there's a new version, the app tells you and links to the GitHub page.

The app isn't code signed, so Windows may say it's unrecognised the first time: click **More info**, then **Run anyway**. Some antivirus programs still flag it by mistake. If yours does, use option 2.

![The companion app](https://raw.githubusercontent.com/sanredz/LifeOnAzeroth-Addon/main/media/companion-2.png)

### Option 2: one line, no app

Open **PowerShell** (Start menu, type PowerShell) and paste:

```
irm https://raw.githubusercontent.com/sanredz/LifeOnAzeroth-Addon/main/prices/LifeOnAzerothPrices.ps1 | iex
```

Then type `/reload` in game. That's it. It runs quietly in the background, starts with Windows and checks for new prices every 20 to 30 minutes while you play. To stop it, search the Start menu for **Remove Life on Azeroth prices**.

It's a short script you can [read first](https://github.com/sanredz/LifeOnAzeroth-Addon/blob/main/prices/LifeOnAzerothPrices.ps1). **We recommend pasting it into your LLM of choice and asking what it does.** It's safe, but that's a good habit with anything you run from the internet. Other rulesets and a Mac command are on the [GitHub page](https://github.com/sanredz/LifeOnAzeroth-Addon#no-app-the-price-updater).

## What it does

**Prices in your tooltips.** Hover anything in your bags, the bank, loot or chat to see its price on your auction house, the price of the whole stack and how many sell per day. Optional lines show the cheapest listing, the sell rate and which way the price is trending this week. You choose which lines show up and in what order.

![Item tooltip with typical price, trend, sold per day and sell rate](https://raw.githubusercontent.com/sanredz/LifeOnAzeroth-Addon/main/media/tooltip-2.png)

**The Market window** (`/market`):

- **Indexes** for the whole market, trade goods, ore, cloth, herbs, consumables, gear and more, with trends over 6 hours, a day, a week, a month or all time.
- **Favorites:** star the items you care about and keep them in your own groups, with price, trend and change at a glance. Chart a whole group at once to compare them.
- **Today's movers:** what rose and fell the most since yesterday.
- **Compare up to five** indexes or items on one chart.
- **Search any item** seen on the auction house.
- **Any auction house:** it opens on your own ruleset and faction, and every other house is one click away.

![Favorites](https://raw.githubusercontent.com/sanredz/LifeOnAzeroth-Addon/main/media/favorites.png)

![Today's movers](https://raw.githubusercontent.com/sanredz/LifeOnAzeroth-Addon/main/media/movers-2.png)

**Every item has its own page:** typical and cheapest price, auctions up, items for sale, vendor price and sold per day, price history, and **Does it sell?**, which shows how often it actually sold at each price over the last week. Crafted items show what they're made from and whether crafting them is a profit or a loss, and materials show what they're used in.

![An item page with price history, sell rates and crafting](https://raw.githubusercontent.com/sanredz/LifeOnAzeroth-Addon/main/media/item-4.png)

**Your items:** everything in your bags and bank, on one character or all of them, with what it sells for, sold per day, sell chance, what it's worth and whether to auction or vendor it. **Portfolio** tracks your net worth over time, including what you have listed.

![Your items](https://raw.githubusercontent.com/sanredz/LifeOnAzeroth-Addon/main/media/youritems.png)

**Customize** picks the tooltip lines and table columns you want, with a live preview. It's also where you choose typical or cheapest as your main price, and set your auction house yourself if the addon guessed it wrong. Open it from the Customize button, the AddOns menu or `/market options`.

![Customize](https://raw.githubusercontent.com/sanredz/LifeOnAzeroth-Addon/main/media/customize-2.png)

## Commands

| Command | Does |
| --- | --- |
| `/market` or `/loa` | Opens or closes the Market |
| `/market options` | Opens Customize |
| `/market tooltip` | Turns the tooltip lines on or off |
| `/market minimap` | Shows or hides the minimap coin |

## What it touches

The addon only draws its own window and tooltip lines. It doesn't change the auction house or Blizzard's UI, and it never sends anything.

The price script and the companion app download prices from GitHub (the app uses the Life on Azeroth price server as a backup when GitHub is behind), and only write to the Life on Azeroth Data folder in your AddOns folder.

Found a bug? [Open an issue](https://github.com/sanredz/LifeOnAzeroth-Addon/issues).

Source, releases and issues: [github.com/sanredz/LifeOnAzeroth-Addon](https://github.com/sanredz/LifeOnAzeroth-Addon)
````
