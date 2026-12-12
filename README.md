# Life on Azeroth: Market

Auction house prices for WoW: Forever, inside the game. Every auction house in every region is read once an hour, so you see what things actually sell for on your own auction house, how prices have moved, and whether something is worth listing at all.

It stays out of your way: a couple of lines in your item tooltips, and a window you open when you want the full picture.

![The Market: indexes on the left, a chart comparing them](media/market-3.png)

## What it does

**Prices in your tooltips.** Hover anything in your bags, the bank, loot or chat to see its typical price on your auction house, the price of the whole stack and how many sell per day. You choose which lines show up and in what order.

![Item tooltip with typical price, sold per day and sell rate](media/tooltip.png)

**The Market window** (`/market`):

- **Indexes** for the whole market, trade goods, ore, cloth, herbs, consumables, gear and more, with trends over 6 hours, a day, a week, a month or all time.
- **Today's movers:** what rose and fell the most since yesterday.
- **Compare up to five** indexes or items on one chart.
- **Search any item** seen on the auction house.
- **Any auction house:** it opens on your own ruleset and faction, and every other house is one click away.

![Today's movers](media/movers-2.png)

**Every item has its own page:** typical and cheapest price, auctions up, items for sale, vendor price and sold per day, price history, and **Does it sell?**, which shows how often it actually sold at each price over the last week. Crafted items show what they're made from and whether crafting them is a profit or a loss, and materials show what they're used in.

![An item page with price history, sell rates and crafting](media/item-3.png)

**Your items:** everything in your bags and bank, on one character or all of them, with what it sells for, sold per day, sell chance, what it's worth and whether to auction or vendor it. **Portfolio** tracks your net worth over time.

![Your items](media/youritems.png)

**Customize** picks the tooltip lines and table columns you want, with a live preview. Open it from the Customize button, the AddOns menu or `/market options`.

![Customize](media/customize.png)

## Getting prices into the game

Addons can't go online, so a small companion app does that part.

1. Get the addon from [CurseForge](https://www.curseforge.com/wow/addons/lifeonazeroth-market) so it keeps itself up to date.
2. Download `LifeOnAzerothCompanion.exe` from the [latest release](https://github.com/sanredz/LifeOnAzeroth-Addon/releases/latest) and run it. There's nothing to install. It finds your game and downloads new prices into a small **Life on Azeroth: Data** addon while WoW is running.
3. Type `/reload` in game, or Shift-click the coin by your minimap, to load the newest prices.

It can start with Windows and keeps running in the tray. When there's a new version, the app tells you and links to this page.

The app isn't code signed, so Windows may say it's unrecognised the first time: click **More info**, then **Run anyway**. Some antivirus programs have flagged older versions by mistake. If that happens to you, get the latest version here.

Companion versions after 1.2.0 come with a build record, signed by GitHub, of the source and workflow that made them. To check that yours came from this repository and wasn't altered, use the [GitHub CLI](https://cli.github.com/):

```
gh attestation verify LifeOnAzerothCompanion.exe --repo sanredz/LifeOnAzeroth-Addon
```

![The companion app](media/companion-2.png)

### No app: the price updater

If your antivirus won't let the app run, skip it. Open **PowerShell** (Start menu, type PowerShell) and paste:

```powershell
irm https://raw.githubusercontent.com/sanredz/LifeOnAzeroth-Addon/main/prices/LifeOnAzerothPrices.ps1 | iex
```

It's a short script you can [read first](prices/LifeOnAzerothPrices.ps1). It finds your game, reads your region and ruleset from it, downloads the prices and keeps them fresh in the background while WoW runs (it starts with Windows). It only writes the Life on Azeroth Data folder in your AddOns folder. The prices are built here on GitHub within minutes of new auction data.

- Another ruleset: paste the same line with ` -Ruleset Normal` (or PvP, Roleplay, "Roleplay PvP") added after `)))`, using this form: `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/sanredz/LifeOnAzeroth-Addon/main/prices/LifeOnAzerothPrices.ps1))) -Ruleset Normal`
- Stop and remove it: search the Start menu for **Remove Life on Azeroth prices**. Or paste: `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/sanredz/LifeOnAzeroth-Addon/main/prices/LifeOnAzerothPrices.ps1))) -Uninstall`
- Use either the app or the updater, not both.

**Mac:** there's no app yet, but you can fetch prices by hand in Terminal. Pick your region (`us`, `eu`, `kr`, `tw`) and ruleset (`0` PvP, `1` Normal, `2` Roleplay, `3` Roleplay PvP), here EU Normal:

```sh
cd "/Applications/World of Warcraft/_forever_/Interface/AddOns" && mkdir -p LifeOnAzeroth_Data && curl -fsSL https://github.com/sanredz/LifeOnAzeroth-Addon/releases/download/prices/LifeOnAzeroth_Data.toc -o LifeOnAzeroth_Data/LifeOnAzeroth_Data.toc && curl -fsSL https://github.com/sanredz/LifeOnAzeroth-Addon/releases/download/prices/Data-eu-1.lua.gz | gunzip > LifeOnAzeroth_Data/Data.lua
```

Run it again whenever you want newer prices, then `/reload`.

## Commands

| Command | Does |
| --- | --- |
| `/market` or `/loa` | Opens or closes the Market |
| `/market options` | Opens Customize |
| `/market tooltip` | Turns the tooltip lines on or off |
| `/market minimap` | Shows or hides the minimap coin |

## What it touches

The addon only draws its own window and tooltip lines. It doesn't change the auction house or Blizzard's UI, and it never sends anything.

The companion app downloads the finished price file from this repository's [prices release](https://github.com/sanredz/LifeOnAzeroth-Addon/releases/tag/prices) (and from the Life on Azeroth server only if that is out of date), and only writes to the Life on Azeroth folders in your AddOns folder.

Found a bug? [Open an issue](https://github.com/sanredz/LifeOnAzeroth-Addon/issues).

## License

All rights reserved. The addon and the companion app are free to use for your own play, and the code is public so you can see what they do, but it is not open source: please don't copy, modify or redistribute it. See [LICENSE](LICENSE).
