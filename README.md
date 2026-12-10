# Enchanted Gear Finder (`EnchantedGearFinder`) — v1.1.0

A lightweight, dedicated **Auction House** addon for **World of Warcraft: Forever (`1.60.1` / `Interface: 16001`)** that scans and displays **exclusively enchanted weapons and armor** (`enchantId > 0`), discarding all unenchanted items.

## Target Environment (Verified on `D:\World of Warcraft\_forever_`)

- **Client / Flavor:** World of Warcraft: Forever (`wowf` / `WOW_PROJECT_CAMELOT`, build `1.60.1`)
- **`## Interface:`** `16001`
- **Auction House API:** Modern `C_AuctionHouse` (`AuctionHouseFrame`, `ReplicateItems`, `SendBrowseQuery`, `SendSearchQuery`, `GetItemSearchResultInfo`, `PlaceBid`, `IsThrottledMessageSystemReady`)
- **Tooltip Scanning:** `C_TooltipInfo.GetHyperlink` with reusable hidden `GameTooltip` fallback and `issecretvalue` guards

## Key Features

- **Two Scan Speed Modes:**
  - **Turbo Snapshot (`C_AuctionHouse.ReplicateItems()`):** Scans the **entire Auction House** (10,000+ auctions) in **~2–4 seconds**, automatically reusing the cached client buffer during Blizzard's 15-minute cooldown or falling back seamlessly to Fast Live Scan.
  - **Live Filtered Scan (`SendBrowseQuery` + `SendSearchQuery`):** Works anytime with zero 15-minute cooldown, accelerated with upcoming key pre-warming, server-side class/slot/level/rarity filtering, max-buyout group pruning, and skipping un-enchantable slots (while keeping Necklaces for WoW Forever Neck enchants).
- **186+ Built-In Classic & WoW Forever Enchants + Auto-Learning:**
  - Pre-loaded with Classic Vanilla, Molten Core, AQ, Librams, Scopes, Armor Kits, Shield Spikes, and **WoW Forever custom enchants** (`+65 Spell Power`, `Spell Power +55`, `Healing Spells +100 / Damage Spells +34`, `Revelation`, `Recovery`, `Insight`, `Lotus Claw`, `Law of Nature`, `Dismantle`, `Retricutioner`, Necklace enchants, Off-Hand enchants, Mystic/Forceful Armor Kits, etc.).
  - Automatically discovers and saves any new custom enchant via tooltip scanning (`SavedVariables`), tagging newly discovered enchants with `[NEW]`.
- **Responsive Auction House Integration & 4 Switchable UI Themes:**
  - Cleanly anchored inside `AuctionHouseFrame` (clearing the top-left portrait, right border, and bottom MoneyFrame) with dynamic column sizing so prices never clip.
  - Small **Settings Gear icon** in the header bar opens the Settings modal with instant live theme switching:
    1. **Classic Auction House** (authentic WoW Classic wood/stone panels, gold borders & crimson-gold buttons)
    2. **Emerald Obsidian** (modern dark slate & emerald accents)
    3. **Arcane Sanctum** (midnight indigo & enchanting violet/cyan)
    4. **Warm Parchment** (classic quest-ledger parchment & dark ink)
- **Instant Local Filtering, Presets & Safe Buyout Confirmation:**
  - Searchable multi-select enchant picker (with favorites `*`), free-text search (matches enchant text, recipe name, slot, or ID), category/subtype/slot filters, level range, minimum rarity, max buyout gold, and `Buyout Only`.
  - Recycled virtualized sortable table with full tooltips, `Shift+Click` (chat link), `Ctrl+Click` (Dressing Room), **Open in AH**, and **Buyout** with live server verification before `C_AuctionHouse.PlaceBid`.

## Slash Commands (`/egf` or `/enchantfinder`)

- `/egf` — Open/toggle the **Enchanted** tab in the Auction House.
- `/egf config [sound|matchsound|autolearn|onlybuyout|debug] [on|off]` — Open Settings modal or toggle options.
- `/egf theme [classic|obsidian|arcane|parchment]` — Switch UI theme live.
- `/egf mode [turbo|live]` — Switch default scan mode.
- `/egf preset [name]` — List or load a saved search preset.
- `/egf scan [turbo|live|weapons|armor]` | `/egf pause` | `/egf resume` | `/egf stop` | `/egf results [limit]`
- `/egf test <Shift+Click item>` | `/egf testid <enchantId>` | `/egf catalog [query]` | `/egf status` | `/egf reset confirm`

## Installation

Copy `EnchantedGearFinder/` to:
```text
D:\World of Warcraft\_forever_\Interface\AddOns\EnchantedGearFinder
```

## Automated Tests

All 5 Lua 5.1 unit test suites (`tests/test_phase1.lua` through `tests/test_phase4.lua` and `tests/test_v11_upgrades.lua`) pass (**44 / 44 passing**).
