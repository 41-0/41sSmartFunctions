# 41's Smart Functions

**The Essential Macro Script Library for TWoW**

**Settings and snippets** — Left-click the minimap icon. Search across categories or select a tab to reset the search. Browse six labeled snippets per page with the wheel or Prev/Next. The gray tab above the window is active. Hover for details; click and press Ctrl+C to copy. Settings are under Global, Item and Druid.

> [!IMPORTANT]
> [SuperWoW](https://github.com/pepopo978/SuperwowInstallation) is required for this addon to function.<BR>
> This AddOn is compatible with the English Client ONLY. Spell names and aura checks are hardcoded in English.<BR>
<BR>

# Installation

1. Download this repository.
2. Move the `41sFunctions` folder into your `Interface/AddOns/` directory.
3. Restart World of Warcraft.


## Table of Contents

1. [Quick Start Examples](#quick-start-examples)
2. [Targeting Priority](#sts)
3. [Combat Utilities](#combat)
4. [Items & Consumables](#items)
5. [Druid Specific Features](#druid-specific-features)
6. [Hunter Specific Features](#hunter-specific-features)
7. [Paladin Specific Features](#paladin-specific-features)
8. [Full Technical Reference (Advanced)](#full-technical-reference-advanced)

- [Aura Checker (fo_aura)](#-aura-checker-fo_aura)
- [Resource Checker (fo_RS)](#resource-checker)
- [Cooldown Checker](#cd-checker)
- [Status / Equipment Checker](#status-equipment-checkers)

9. [Installation](#installation)

<BR><BR>

# Quick Start Examples

## Core Functions

The engine automatically handles Mouseover, Target, and Self-cast logic.

```lua
-- Smart Casting
/script fo_cast("Renew")

-- Dual Casting (Auto-switches based on friendly / hostile)
-- Casts "Rejuvenation" on friends, "Moonfire" on enemies.
/script fo_castDual("Rejuvenation", "Moonfire")
```

> [!IMPORTANT]
> Always place the Helpful spell first (left) and the Harmful spell second (right).


## <a id="sts"></a>🎯 Smart Target System (STS)

Many function in this addon shares the **STS** logic. This universal targeting engine manages how spells and items are directed, from friendly heals to hostile DoTs.

### 🌊 Priority Logic (The "Smart" Flow)

By default, the system follows a 3-step priority to ensure you never lose a beat in combat:

1. **Mouseover (Friendly)**: Priority #1 for heals/buffs.
2. **Target**: Falls back to your current target.
3. **Self-Cast (Optional)**: Casts on yourself if no other valid target is found.

> [!IMPORTANT]
> **Selective Self-Cast**: You can disable the automatic self-cast fallback **[globally or per macro]** to prevent accidental mana waste.

---

### 🚩 Targeting Flags & Overrides

| Flag / Input       | Mode                    | Description                                                                          |
| ------------------ | ----------------------- | ------------------------------------------------------------------------------------ |
| _(None)_           | **Smart Support**       | `MO(Friend) > Target > Self`                                                         |
| **`"m"`**          | **Smart w/ Hostile MO** | `MO(Friend/Enemy) > Target > Self`.                                                  |
| **`"d"`**          | **Disable Self**        | `MO > Target`.                                                                       |
| **`"s"`**          | **Fixed Self**          | Forces action on **Player** only.                                                    |
| **`"party1" etc`** | **Fixed Unit**          | Directly targets a specific **WoW UnitID**. Note "mouseover" is a wow unitID(fixed). |

---

### 📝 Macro Examples

```lua
-- 1. Standard Smart Heal (MO > Target > Self)
/script fo_cast("Renew")

-- 2. Smart Heal WITHOUT Self-Cast Fallback
-- (If no MO or Target, it does nothing. Prevents accidental self-buffing.)
/script fo_cast("Renew", "d")

-- 3. Dual Cast with Hostile Mouseover Enabled
-- Casts Remove Curse of Friend, Counterspell on Enemy(including mouseover).
/script fo_castDual("Remove Lesser Curse", "Counterspell", "m")

-- 4. Fixed Target
-- Insert "s"(self-cast) or WoW UnitID.
/script fo_cast("Smite", "targettarget")

```

If you can write if ~ then scripts, [Aura Checker](#-aura-checker-fo_aura), [Resource Checker](#resource-checker) and much more are available!!

<BR><BR>

## <a id="combat"></a>⚔️Combat Utilities

### 1. `fo_startAttack(force)`

A non-toggling StartAttack function. It prevents the common Vanilla issue where spamming an attack macro turns the attack off.

- **Stealth Protection**: By default, it will **not** start attacking if you are in Stealth or Shadowmeld.
- **`force`**: (Optional) If set to `1`, starts attacking even if you are Stealthed/Shadowmelded (breaking the effect).

**Example:**

```lua
/script fo_cast("Sinister Strike")
/script fo_startAttack()
```

<BR>

### 2. Smart Ranged Combat (`fo_startShoot`)

Hunters start **Auto Shot**. Repeated calls preserve an active Auto Shot. Auto-repeat start/stop events track shooting even without an action-bar button; active action-bar slots are also checked for Hunters after reload.

A unified shooting function designed for servers with specific weapon skills (like "Shoot Bow", "Shoot Gun", etc.).

- **Universal Support**: Automatically detects whether you should use `Shoot` (Wand), `Shoot Bow`, `Shoot Crossbow`, `Shoot Gun`, or `Throw`.
- **Anti-Toggle**: Specifically for Wands, this function ensures that spamming the macro will **not** stop your shooting animation.

### 📝 Macro Example

```lua
-- Use your ranged weapon without worrying about spell names or toggling off wands
/script fo_startShoot()
```

<BR>

### 3. Smart Stealth Entry (`fo_startStealth`)

A fail-safe stealth function that ensures you enter shadows without the risk of accidentally revealing yourself.

- **Anti-Toggle Protection**: Unlike the default stealth buttons, spamming this function will **never** cancel your stealth. It only activates the ability if you are currently visible.
- **Multi-Class Support**: Automatically detects and uses the appropriate ability for your character, supporting **Stealth** (Rogue), **Prowl** (Druid), and **Shadowmeld** (Night Elf).

<BR>

### 4. Pet attack with CC protection

```lua
/script fo_petAttack()
```

Attacks your current hostile living target only when it has no recognized damage-breakable CC. Repeated commands to the same pet target are skipped. If the pet's existing target has such CC and no safe retargeting command is sent, PetFollow is issued. Works with Hunter and Warlock pets. Returns true only when PetAttack is issued.

`fo_isBreakableCC()` checks your target; `fo_isBreakableCC('pettarget')` or another explicit unit checks that unit. Only debuffs are scanned by exact English names: Polymorph (including pig/turtle names), Hibernate, Sleep, Shackle Undead, Sap, Seduction, Scatter Shot and Freezing Trap. Wyvern Sting also requires sleep/asleep in its tooltip description to distinguish its damage phase. Unknown/custom CC names need additional support. Roots, stuns and fear are not included.

Protection is checked when the function runs; it is not an automatic background pet controller and cannot cancel an attack already in flight.

<BR>

### 5. `fo_break()`

Stops your casting (not channeling), auto attack, shoot.

### 📝 Macro Example

```lua
/script fo_break()
/script fo_cast('counterspell', "m")
```

<BR>

### 5. Smart Healing Engine (Experimental, not optimal)

The `fo_autoRankDual` function acts as an intelligent abstraction layer for your healing rotation. Instead of manually checking health levels and calculating ranks in your main macros, this function dynamically evaluates the current combat state and constructs the appropriate spell command.

#### ### How it works

```lua
/script fo_autoRankDual(helpSpell, harmSpell)
-- Defaults: Ranks 3/5/Max, Thresholds 25%/50% life missing
```

Full syntax:

`fo_autoRankDual(helpSpell, harmSpell, lowHelpRank, midHelpRank, highHelpRank, lowThreshold, midThreshold)`

#### ### Usage Example

```lua
--If target does not have Rejuvenation, cast it depending on its health.
/script if not fo_aura('rejuvenation') then fo_autoRankDual("rejuvenation", "insect swarm")
```

```lua
-- Custom thresholds:
-- Ranks 3/5/Max used at 30% and 60% Life Deficit.
-- NOTE: Accepts strings (e.g., "30%") or raw numbers (e.g., 1000).
/script fo_autoRankDual("Healing Touch", "Wrath", 3, 5, "max", "30%", "60%")
```

<BR><BR>

## <a id="items"></a>🎒 Items & Consumables

This module provides a unified interface for using items, whether they are consumables in your bags or powerful artifacts equipped on your character. It includes smart cooldown detection and prioritized logic to ensure you never waste a click.

### 🛠️ Core Item Functions

| Function            | Description                                                                                                                                                      |
| ------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `fo_item("name")`   | **The Universal Item Tool.** Scans equipment slots first, then bags. It includes a built-in safety check to prevent "Not Ready" spam if the item is on cooldown. |
| `fo_itemCD("name")` | A utility function that returns `true` if the specified item (equipped or in bags) is on Cooldown.                                                               |

`fo_item` mimics the standard "Right-Click" behavior of your inventory

---

### 🧪 Smart Consumables

These functions automate the selection of the best available consumable in your inventory.

#### `fo_healthPot()` / `fo_manaPot()`

Automatically scans your bags and uses the **highest-tier** potion available.

- **Logic**: Priority flows from Major → Superior → Greater → Standard → Lesser → Minor.
- **Efficiency**: Saves macro space by using one command for all tiers of potions.

#### `fo_bandage()`

Prioritizes using the best bandage in your inventory.

- **Smart Target**: Follows Smart Targeting System.
- **Priority**: Heavy Runecloth → Runecloth → Heavy Mageweave, etc.

## Automatic Food and Drink

```lua
/script fo_food()
/script fo_drink()
```

Selects one usable bag item by the current HP or mana deficit. English tooltips are read and cached, so Turtle/Octo items do not need a complete name list. Fixed totals, percentage totals over a duration, and explicit percentage/fixed recovery intervals are compared using the current maximum resource. An ambiguous description such as `3% for 24sec` without an explicit interval or total-duration wording is skipped.

The Item settings area has separate Food (HP) and Drink (Mana) sliders. Both default to 3 (Balanced). Levels 1–5 allow up to 60 / 30 / 15 / 5 / 0 additional seconds compared with the fastest eligible item, choosing the smallest sufficient recovery amount within that limit to preserve stronger items. If none can cover the deficit with one item, the highest total recovery is selected. This is conservation of recovery strength, not vendor price. Estimates exclude natural regeneration and unknown server tick offsets.

- **Always prioritize conjured food / drink** (default on): choose among usable conjured items first, even if ordinary items are stronger.
- **Do not use buff food / drink** (default on): exclude items whose Use description contains recognized additional-buff wording. This exclusion takes precedence over conjured preference.

Dual-resource items use HP settings for `fo_food()` and mana settings for `fo_drink()`. No item is used when the relevant resource is full, in combat, dead/ghost, or when the matching Food/Drink/Refreshment buff is detected. Repeated calls are throttled. `fo_drink()` requires the active resource to be mana; it does not cancel shapeshift forms. Both functions return true when an item-use request is issued and false when nothing is selected; true does not confirm the server accepted the use. Normal movement, form, zone and other client restrictions still apply.

To inspect selection without consuming anything:

```lua
/script fo_recoveryDebug('food')
/script fo_recoveryDebug('drink')
```

The diagnostic prints the selected item and estimated recovery, plus ambiguous seated recovery descriptions. Unrecognized tooltip formats and extra-buff wording may need additional patterns; this is not a guarantee of recognition for every custom item. Tooltip metadata is cached until reload.


### Explicit food/drink priorities

```lua
/script fo_food('Food One', 'Food Two')
/script fo_drink('Drink One', 'Drink Two')
```

Names match exactly, ignoring case. There is no fixed argument limit; empty/non-string arguments are ignored and duplicate names retain their first priority. All names are checked in one bag walk. The first available unlocked, off-cooldown requested item without a red tooltip restriction is used. If none is available, normal automatic selection applies. Explicit names override conjured preference, buff-food exclusion and automatic tooltip classification, so only name items you intend to consume. Full-resource, combat, dead/ghost, active Food/Drink and repeated-use guards remain in effect. Actual server/client use restrictions can still reject an item; this does not trigger another use in the same call.

---

### 🚀 Advanced Usage & Macros

Because these functions handle the "Is it ready?" and "Where is it?" logic internally, your in-game macros become significantly shorter and more readable.

**1. The Panic Button**
Use your most powerful defensive item if available; otherwise, fallback to a standard health potion.

```lua
/script if not fo_item("Limited Invulnerability Potion") then fo_healthPot() end
```

**2. Trinket & Spell Combo**
Activate a specific trinket (like _Zandalarian Hero Charm_) only if it's ready, then proceed to cast your main spell.

```lua
/script fo_item("Zandalarian")
/cast Shadow Bolt
```

**3. Strategic Bandaging**
Use a bandage only if you are out of combat or have a specific window, without worrying about wasting the item on a debuffed target.

```lua
/script if fo_RS("hp < 50%", "s") then fo_bandage() end
```

---

### 📢 User Feedback System

To keep you informed without cluttering your screen, the item system uses two types of notifications:

- **Missing Items**: Displayed in the **Chat Frame** (e.g., `[fo] Item not found: Heavy Runecloth Bandage`).
- **Cooldowns**: Displayed as a **Yellow Warning** in the center of the screen (e.g., `Celestial Orb is not ready yet`), suppressing the default red text spam and system error sounds.

---

<BR><BR>

## Druid Specific Features

### Form-Specific Wrappers

Optimized for one-line macros. Each checks for its specific form before attempting to cast.

- `fo_bear(spellName)`                  -- Cast if in bear form
- `fo_cat(spellName)`                   -- Cast if in Cat form
- `fo_moonkin(helpSpell, harmSpell)`    -- Cast if in moonkin form
- `fo_tree(helpSpell, harmSpell)`       -- Cast if in tree form
- `fo_caster(helpSpell, harmSpell)`     -- Cast if in caster form

Examples

```lua
-- Handles every form,help and harm,also mouseover implemented with this simple macro
/script fo_bear('maul')
/script fo_cat('claw')
/script fo_tree('regrowth(rank 3)', 'faerie fire', "m")
/script fo_caster('healing touch(rank 4)', 'wrath')
```

### Shapeshifting

Spam-safe shapeshifting. Unlike standard buttons, these will NOT cancel the form if pressed while already shifted.

- `fo_castBearForm()`
- `fo_castCatForm()`
- `fo_castAquaForm()`
- `fo_castTravelForm()`
- `fo_castMoonkinForm()`
- `fo_castTreeForm()`
- `fo_cancelForm()`

### Shapeshift Detection

These return true or false. Self Only. Use them for custom `/script if` logic.

- `fo_isBear()` — True if you are in Bear or Dire Bear Form.
- `fo_isCat()` — True if you are in Cat Form.
- `fo_isTravel()` — True if you are in Travel Form.
- `fo_isAqua()` — True if you are in Aquatic Form.
- `fo_isMoonkin()` — True if you are in Moonkin Form.
- `fo_isTree()` — True if you are in Tree of Life Form.
- `fo_isFeral()` — True if you are in Bear or Cat Form.
- `fo_isCaster()` — True if you are in Humanoid Form (no active shapeshift).

### Feature: Auto Cancelform/Shapeshift and Form Protection

This addon provides a seamless shapeshifting experience by managing form states automatically.
All core features can be toggled via the In-game Configuration Panel.

1. **Smart Auto-Shapeshift** When you cast a feral ability (e.g., Maul or Shred), the addon checks your current form. If you are in Humanoid or an incorrect form, it automatically shifts you into the appropriate form.
2. **Intelligent Auto-Cancelform** Eliminates "Can't use that in this form" errors. When casting non-feral spells (e.g., Healing Touch or Rejuvenation), the addon utilizes a hidden Aura Scanner to instantly cancel your current form.
3. **Advanced Form Protection (Form Lock)** To prevent accidental de-shifting during intense combat, you can enable Form Lock via the checkboxes. fo_cancelForm() still works.

> [!IMPORTANT]
> These features only apply to spells triggered via this addon's scripts (e.g., `/script fo_cast()`). Standard action bar buttons remain unaffected to preserve vanilla-like control when needed.

---

<BR><BR><BR>

## Hunter Specific Features

### Call or Dismiss Pet (`fo_petCallDismiss`)

```lua
/script fo_petCallDismiss()
```

Casts **Call Pet** when no pet is present, or **Dismiss Pet** when a pet is present. Hunters only. This does not cast Revive Pet for a dead pet. Returns `true` when a cast is requested, or `false` for a non-Hunter; actual casting restrictions still apply.

### Smart Mend Pet (`fo_castMendPet`)

```lua
/script fo_castMendPet()
```

Chooses the lowest learned rank whose full-channel healing meets the target below, or the highest learned rank if none is sufficient.

| Missing pet HP | Healing target |
| --- | --- |
| Below 25% | Missing HP × 1.3 |
| 25% to below 50% | Missing HP × 1.5 |
| 50% to below 70% | Missing HP × 2.0 |
| 70% or more | Highest learned rank |

English spellbook tooltips are read on each eligible call, including Improved Mend Pet's displayed healing bonus, without a separate talent multiplier. Supports healing totals over a duration and per-tick healing with an explicit channel duration. An unreadable rank falls back to the highest learned rank. Estimates assume a complete channel and do not predict future damage or other healing.

At full pet health, casts the lowest learned rank only when **Improved Mend Pet** has at least one talent point, allowing manual attempts to remove debuffs. Debuff presence is not checked. Without that talent, full-health pets are not healed. Talent ranks are checked when needed, so respecs require no reload.

Does nothing for non-Hunters, missing/dead pets, or while casting/channeling. Requests are throttled for 0.75 seconds. Channel protection uses Vanilla channel events. Returns `true` when a cast is requested, otherwise `false`; mana, range and other server restrictions may still prevent the cast.

### Pet Focus (`fo_hunterPetFocus`)

`fo_hunterPetFocus(">=50")` returns `true` when your active Hunter pet has at least 50 Focus. The condition uses raw Focus points, not a percentage.

Supported operators: `>`, `>=`, `<`, `<=`, `=`, `==`, `~=`, and `!=`. Use a non-negative whole number. The function returns `false` for invalid conditions, non-Hunters, or when the pet is missing, dead, or does not use Focus.

```lua
/script if fo_hunterPetFocus('>=50') then DEFAULT_CHAT_FRAME:AddMessage('Pet has at least 50 Focus') end
```

The Hunter tab contains a copyable condition for use in your macros.

<BR><BR>

### Hunter Aspects

```lua
fo_isAspectActive()             -- Any listed Aspect received by the player
fo_isAspectActive('hawk')       -- A specific Aspect received by the player
/script fo_castAspect('cheetah')
```

Supported short names: `monkey`, `hawk`, `wolf`, `cheetah`, `pack`, `beast`, `wild`, `viper`.

`fo_castAspect(name)` activates the requested Aspect only when it is not already selected. A different active Aspect is replaced. Repeated calls preserve the requested Aspect. The casting function requires a name; omitting it or using an unsupported name does nothing. Detection without a name checks any of the eight listed Aspects. Names are case-insensitive.

Where exposed, casting checks the player's own stance bar so another Hunter's group Aspect does not suppress activation. Otherwise it checks the player's buffs. Spells must be learned in the current client/server version.

## Paladin Specific Features

The Paladin tab provides copyable Blessing and Seal conditions. These functions return actual booleans and check the listed buffs regardless of who cast them.

| Function | Checks |
| --- | --- |
| `fo_isRegularBlessingActive(name, arg2, arg3)` | Regular Blessings only |
| `fo_isGreaterBlessingActive(name, arg2, arg3)` | Greater Blessings only |
| `fo_isBlessingActive(name, arg2, arg3)` | Either version |
| `fo_isSealActive(name)` | Seals on the player only |

All names are optional, case-insensitive short names. Omit the name to match any listed aura.

- Blessings: `might`, `wisdom`, `salvation`, `light`, `sanctuary`, `kings`.
- Seals: `righteousness`, `crusader`, `wisdom`, `justice`, `light`, `command`.
- `crusader` also matches the English buff name **Seal of the Crusader**.
- `fo_isSealactive` is an alias of `fo_isSealActive`.

Blessings follow the existing Smart Targeting System: friendly mouseover, otherwise target, then the configured self fallback. Optional target arguments use the same rules as `fo_cast`. Use `nil` as the name when specifying a target without selecting a Blessing. Seals always check the player.

```lua
fo_isRegularBlessingActive()
fo_isGreaterBlessingActive()
fo_isBlessingActive('might')
fo_isBlessingActive(nil, 's')
fo_isBlessingActive('wisdom', 'party1')
fo_isSealActive()
fo_isSealActive('wisdom')
```

### Paladin Aura detection

```lua
fo_isPaladinAuraActive()
fo_isPaladinAuraActive('devotion')
fo_isPaladinAuraActive('fire resistance')
```

Checks buffs on the player. Without a name, returns `true` if any of these seven Auras is present: `devotion`, `retribution`, `concentration`, `shadow resistance`, `fire resistance`, `frost resistance`, `sanctity`. Names are case-insensitive; omit the `Aura` suffix. Unknown names or missing buffs return `false`.

This checks the Aura received by the player, including Auras from other Paladins. It does not check which Aura the player has selected on the Aura bar. Other effects such as Righteous Fury do not count.

### Activate an Aura without toggling it off

```lua
/script fo_castPaladinAura('devotion')
```

`fo_castPaladinAura(name)` activates the specified Aura only when it is not already selected on your own Aura bar. Another active Aura is replaced. Repeated calls do not toggle the selected Aura off. Supported names are the same seven short names as `fo_isPaladinAuraActive`.

Unlike received-buff detection, the casting check uses your own Aura bar where available, so another Paladin's Aura does not prevent you from selecting yours. If the Aura is not exposed there, it falls back to received-buff detection. A missing or unsupported name does nothing.

### Cast a Seal unless the same Seal is already active

```lua
/script fo_castSeal('light')
```

`fo_castSeal(name)` casts the requested Seal on yourself unless that same Seal is already active. A different active Seal is replaced. The short names are the same as for fo_isSealActive; crusader casts Seal of the Crusader. A missing or unsupported name does nothing. Casting uses fo_cast with the self flag.

A missing aura or unit, or an unsupported name, returns false from the detection functions. Only buffs are scanned. Regular and Greater versions are distinguished by their exact English tooltip names rather than their shared icons. Other Blessings and Seals are not included.

<BR><BR>

# Full Technical Reference (Advanced)

For users who want to build complex custom macros, here is the complete list of available functions.

## 🔍 Aura Checker (`fo_aura`)

Check whether a unit has a buff or debuff, optionally with a stack-count condition. All checker functions return `true` or `false`.

### Key Features

- **Smart Targeting System**: `fo_aura` follows the same targeting rules as `fo_cast`.
- **Stack Conditions**: Compare stack counts using `=`, `==`, `~=`, `>`, `>=`, `<`, or `<=`.
- **Flexible Argument Order**: Target arguments and stack conditions can appear in either order after the spell name.
- **Rank Filtering**: Rank suffixes are removed automatically. `"Regrowth(Rank 5)"` is treated as `"Regrowth"`.
- **Texture Support**: Match by localized aura name or by an icon texture path segment.

### 🛠️ API Reference

| Function | Description | Example |
| --- | --- | --- |
| `fo_aura("name", ...)` | Checks a unit resolved by the Smart Targeting System. | `fo_aura("Renew", "s")` |
| `fo_auraUnit("name", ...)` | Checks an explicit unit ID. Defaults to `"target"`. | `fo_auraUnit("Renew", "party1")` |
| `fo_auraSelf("name", condition)` | Checks the player. The stack condition is optional. | `fo_auraSelf("Inner Fire")` |
| `fo_playerAuraTimeLeft("name", seconds)` | Checks whether a player aura has the specified number of seconds or less remaining. | `fo_playerAuraTimeLeft("Rejuvenation", 3)` |

### Arguments

The **spell name must always be the first argument**.

- **Aura name**: Use the localized display name, such as `"Moonfire"`.
- **Texture path segment**: Use an internal icon name, such as `"Spell_Nature_Starfall"`. Texture matching uses a case-insensitive substring search.
- **Target**: For `fo_aura`, use the same targeting arguments as `fo_cast`, such as `"s"` or `"m"`. For `fo_auraUnit`, use an explicit unit ID such as `"target"`, `"party1"`, or `"targettarget"`.
- **Stack condition**: An optional comparison string, such as `"=3"` or `">=3"`.

Name matching is case-insensitive.

> [!TIP]
> Use `/script fo_showTargetTexture()` to print the current target's buff and debuff texture paths to chat.

### Stack Conditions

| Condition | Returns `true` when |
| --- | --- |
| `"=3"` or `"==3"` | The aura has exactly 3 stacks. |
| `"~=3"` | The aura has a stack count other than 3. |
| `">3"` | The aura has more than 3 stacks. |
| `">=3"` | The aura has at least 3 stacks. |
| `"<3"` | The aura has fewer than 3 stacks. |
| `"<=3"` | The aura has at most 3 stacks. |

Use a non-negative integer for the stack count. Spaces are allowed, for example `">= 3"`.

The following calls are equivalent:

```lua
fo_aura("Sunder Armor", "<5")
fo_aura("Inner Fire", "<=3", "s")

```

- Without a stack condition, only aura presence is checked.
- A missing aura always returns `false`, including for conditions such as `"<3"` or `"~=3"`.
- A present aura reporting zero stacks is treated as having one stack.
- Invalid comparison conditions return `false`.
- Specify only one stack condition per call.

### ⏱️ Player Aura Remaining Time

```lua
fo_playerAuraTimeLeft("Tiger's Fury", 2)
```

Returns `true` when a matching buff or debuff on the player has **more than 0 and at most 2(for example) seconds remaining**.


Returns `false` when:

- The aura is missing.
- The remaining time exceeds the specified threshold.
- The aura has no time limit or reports a zero timer.
- The threshold is not a number or is negative.

This function checks only auras **on the player**, regardless of who applied them. It does not accept target arguments or stack conditions.

### 📝 Macro Examples

```lua
-- Cast Rejuvenation only when the resolved target lacks it.
/script if not fo_aura("Rejuvenation") then fo_cast("Rejuvenation") end

-- Check Moonfire using hostile mouseover targeting.
/script if not fo_aura("Moonfire", "m") then fo_cast("Moonfire", "m") end

-- Cast Inner Fire only when it is missing from the player.
/script if not fo_auraSelf("Inner Fire") then fo_cast("Inner Fire", "s") end

-- Cast Lifebloom on yourself when missing or below 3 stacks.
/script if not fo_aura("Lifebloom", "s", ">=3") then fo_cast("Lifebloom", "s") end

-- Refresh your Rejuvenation when missing or within 3 seconds of expiry.
/script if not fo_auraSelf("Rejuvenation") or fo_playerAuraTimeLeft("Rejuvenation", 3) then fo_cast("Rejuvenation", "s") end
```

---

<BR><BR>

## <a id="resource-checker"></a>📊 Resource Scanner (`fo_RS`)

The `fo_RS` function allows you to create intelligent macros that change behavior based on Health or Power (Mana/Rage/Energy) levels. It supports both **percentage-based** checks and **absolute deficit** checks.

### 🔑 Key Syntax

`fo_RS("condition", "target_flag")`

- **Smart Targeting System**: Follows STS. "s", "m", "WoWUnitID" works.
- **Condition**: A string containing the stat, operator, and value (e.g., `"hp < 50%"`, `"pd > 1000"`).

---

### 💡 Stat Aliases & Deficit Mode

| Alias    | Description                       | Type           |
| -------- | --------------------------------- | -------------- |
| **`l`**  | Current Life / Health             | Current Value  |
| **`p`**  | Current Power / Mana              | Current Value  |
| **`ld`** | **Life Deficit** (Max - Current)  | Missing Amount |
| **`pd`** | **Power Deficit** (Max - Current) | Missing Amount |

---

### 🚀 Usage Examples

#### 1. Preventing Overheal (Life Deficit)

Automatically choose a spell rank based on exactly how much HP the target is missing.

```lua
-- Cast Rank 4 if target is missing 1000+ HP, otherwise Rank 2
/script if fo_RS("ld > 1000") then fo_cast("Heal(Rank 4)") else fo_cast("Heal(Rank 2)") end
```

#### 2. Panic Button (Percentage)

Standard percentage check for survival skills.

```lua
-- Cast Shield if your health drops below 30%
/script if fo_RS("l<30%", "s") then fo_cast("Power Word: Shield", "s") end
```

---

### 🛠️ Advanced Public API

For developers who want raw numbers for their own custom logic:

- `fo_lifeDeficit("unit")`: Returns the absolute number of missing HP.
- `fo_powerDeficit("unit")`: Returns the absolute number of missing Power/Mana.

---

<BR><BR>

## <a id="cd-checker"></a>⏳ Cooldown Checker (`fo_CD`)

The `fo_CD` function returns `true` if a spell is currently on cooldown. It is designed to ignore the Global Cooldown (GCD), so it only returns `true` for actual ability cooldowns (like the 15s on _Swiftmend_).

### 🛠️ API Reference

| Function          | Description                                                | Example Usage |
| ----------------- | ---------------------------------------------------------- | ------------- |
| **`fo_CD(name)`** | Returns `true` if the spell is on cooldown (ignoring GCD). | `"Swiftmend"` |

### 📝 Macro Example

#### Fallback Logic

If _Swiftmend_ is on cooldown, cast _Regrowth_ instead. Otherwise, cast _Swiftmend_:

```lua
/script if fo_CD("Swiftmend") then fo_cast("Regrowth") else fo_cast("Swiftmend") end
```

---

<BR><BR>

## <a id="status-equipment-checkers"></a>🔍 Status / Equipment Checker

These functions return either `true` or `false`. They are essential for creating conditional macros that adapt to your current gear, talents, and combat state.

### 🛡️ Equipment State (`has` series)

Identify your currently equipped gear. These functions use tooltip scanning to ensure accuracy even during weapon swaps.

| Function             | Returns `true` if...                                   |
| -------------------- | ------------------------------------------------------ |
| **`fo_has1H()`**     | A **One-Handed** weapon is equipped in your main-hand. |
| **`fo_hasShield()`** | A **Shield** is equipped in your off-hand.             |
| **`fo_has2H()`**     | A **Two-Handed** weapon is equipped in your main-hand. |
| **`fo_hasDW()`**     | You are **Dual-Wielding** (Weapons in both MH and OH). |

### 📝 Macro Example

```lua
/script if fo_hasShield() then fo_cast("Shield Block") else fo_cast('Retaliation') end
```

### Manual Check

These utility functions are used to verify equipment slot occupancy and item details.

| Function                                  | Returns `true` if...                                                                                |
| ----------------------------------------- | --------------------------------------------------------------------------------------------------- |
| **`fo_occupied(slotID)`**                 | Returns true if the specified slot is occupied by any item.                                         |
| **`fo_occupiedBy(slotID, "keyword")`**    | Returns true if the slot is occupied by an item that contains the specified keyword in its tooltip. |
| **`fo_occupiedNotBy(slotID, "keyword")`** | Returns true if the slot is occupied by an item that does not contain the specified keyword.        |

### Equipment Slot IDs

Use these `slotID` numbers with the functions above:

| Slot | ID | Slot | ID |
| --- | --- | --- | --- |
| **Head** | 1 | **Hands** | 10 |
| **Neck** | 2 | **Finger 1-2** | 11-12 |
| **Shoulder** | 3 | **Trinket 1-2** | 13-14 |
| **Chest** | 5 | **Back** | 15 |
| **Waist** | 6 | **Main Hand** | 16 |
| **Legs** | 7 | **Off Hand** | 17 |
| **Feet** | 8 | **Ranged / Relic** | 18 |
| **Wrist** | 9 |  |  |

<BR>

### 📘 Knowledge State

| Function                  | Returns `true` if...                                |
| ------------------------- | --------------------------------------------------- |
| **`fo_hasSpell("Name")`** | The specified spell or talent is in your spellbook. |

- **`spellName`**: The exact name of the spell (Case-insensitive).

#### 💡 Use Case: Spec-Specific Macros

If you frequently switch between specs (e.g., Feral and Restoration), you can use one macro that detects your active talents:

```lua
-- Cast Ice Barrier / Frostbolt,Fireball if Fire spec. [respec without changing hotbar]
/script if fo_hasSpell("Ice Barrier") and not fo_CD('Ice Barrier') and not fo_aura('Ice Barrier') then fo_cast("Ice Barrier") elseif fo_hasSpell('Ice Barrier') then fo_cast("Frostbolt") elseif fo_hasSpell('Combustion') then fo_cast('Fireball') end

```

### ⚔️ Combat & Action State

Useful for fine-tuning macro behavior based on your character's current activity.

`fo_playerInCombat()` checks only the player, regardless of the selected target or pet combat state. It returns a boolean and takes no arguments. `fo_isCombat(arg2, arg3)` now follows the same Smart Targeting System as `fo_cast`: friendly mouseover first, then target, then self if the self-cast fallback is enabled. The `m` flag also allows hostile mouseover, `s` forces self, and an explicit unit ID selects that unit. A missing or unresolved unit returns `false`. Both functions return booleans.

```lua
fo_isCombat()           -- Smart target
fo_isCombat('m')        -- Also allow hostile mouseover
fo_isCombat('s')        -- Force self
fo_isCombat('target')   -- Explicit target
fo_isCombat('party1')   -- Explicit party member
fo_isCombat('pet')      -- Pet
fo_playerInCombat()     -- Always self
```

**Compatibility note:** `fo_isCombat()` without arguments previously checked only the player. Existing macros needing that behavior should use `fo_playerInCombat()` or `fo_isCombat('s')`.

```lua
/script if fo_playerInCombat() then DEFAULT_CHAT_FRAME:AddMessage("In combat") end
```

| Function               | Returns `true` if...                                    |
| ---------------------- | ------------------------------------------------------- |
| **`fo_playerInCombat()`** | You are currently in combat (`true`); otherwise `false`. |
| **`fo_isCombat(...)`** | The resolved smart target is in combat. |
| **`fo_isStealth()`**   | You are currently Stealthed, Prowling, or Shadowmelded. |
| **`fo_isShooting()`**  | You are currently using a Wand or Ranged Auto-shot.     |
| **`fo_isAttacking()`** | You are currently in Melee Auto-attack mode.            |

---

<BR><BR>

Self Cast, class options and Food/Drink preferences are independent per character, stored under realm and character names in the account-level `fo_CharacterSettings` table. Existing account settings are copied on each character's first load. The preceding per-character Food/Drink settings are imported once and cleared; their SavedVariablesPerCharacter declaration remains only for reading that older data. Launcher position remains account-wide in `fo_Settings`.


## Cycle Find Tracking

```lua
/script fo_toggleFind()
```

Cycles through learned tracking spells in this order: **Find Herbs → Find Minerals → Find Trees → Find Treasure**, then back to the beginning. Unlearned spells are skipped. If no listed tracking is active, it starts with the first learned spell. The entire spellbook is checked, including entries beyond slot 60. If the only learned tracking is already active, it is preserved. Returns `true` when a cast is requested, otherwise `false`.


## Pet Autocast

```lua
/script fo_petAutoCast('Growl', 'on')
/script fo_petAutoCast('Growl', 'off')
/script fo_petAutoCast('Growl', 'toggle')
```

`fo_petAutoCast(spellName, mode)` controls an autocast-capable spell on the pet action bar. Spell names match exactly, including case. The required mode is `on`, `off`, or `toggle`. Repeating `on` or `off` preserves the requested state; `toggle` reverses it each time. Returns `true` when a matching autocast-capable action is found, including when already in the requested state. Returns `false` for an invalid mode or when no matching action is found. The spell must be placed on the pet action bar.


## Item Tab

The **Item** tab groups item cooldown checks, Food/Drink, bandages, health/mana potions, item use by name, and one-handed/two-handed/shield/dual-wield equipment checks. These snippets have moved from Global; their function names and behavior are unchanged. Food/Drink preference controls are also in Item.


### Weapon Oils

```lua
/script fo_wizardOil()
/script fo_manaOil()
```

Applies the highest usable listed oil in your bags to the main-hand weapon (slot 16), confirming replacement of an existing temporary enchant with `ReplaceEnchant()`. Wizard Oil priority: **Brilliant Wizard Oil → Wizard Oil → Lesser Wizard Oil → Minor Wizard Oil**. Mana Oil priority: **Brilliant Mana Oil → Lesser Mana Oil → Minor Mana Oil**. English item names match exactly, ignoring case. Locked items, active cooldowns and explicit level requirements are checked. Item cooldown enable flags and arbitrary red tooltip text do not exclude oils. Target selection is retried for up to two seconds if the client enters item targeting after the use request. Unknown custom oil names need to be added to the rank tables. No action is taken without a main-hand item or usable oil. Returns `true` when application is requested, not confirmation of server success.


## Dismount (`fo_dismount`)

```lua
/script fo_dismount()
```

Reads learned spell names from the English **Mounts** spellbook tab on each call and cancels the first helpful player buff whose name matches exactly, ignoring case. For Druids, **Travel Form** and **Aquatic Form** are also included; for Shamans, **Ghost Wolf** is included. The Global tab provides three independent checkboxes to include/exclude these forms from `fo_dismount`. All default to enabled and are saved per character in the account-level profile. Disabling one preserves that form even if it appears in Mounts. Hunter **Aspect of the Cheetah** and **Aspect of the Pack** are not included. Buffs are scanned up to 64 entries (or `FO_MAX_UNIT_AURAS`, if higher), stopping at the end of the helpful list. No icon or duration guessing is used. Missing tooltip names are skipped. If the Mounts tab is absent, only the explicit Druid/Shaman travel forms are supported. A mount whose spell and buff names differ is not detected. Other forms and movement buffs are preserved unless their exact name occurs in Mounts. Returns `true` when cancellation is requested, otherwise `false`; it does not confirm server success.


For oil troubleshooting, use `/script fo_wizardOil(true)` or `/script fo_manaOil(true)`. This attempts normal application and prints detected oil names, eligibility checks, selected bag slot and targeting/application progress. Ordinary calls remain quiet. Selection does not require a positive stack count; some charged-item representations may report zero. Actual game errors remain relevant when an item-use request is rejected.


`fo_cancelForm()` is Druid-only. It never recasts Paladin Auras, Hunter Aspects, or other classes' stances. Only a recognized, active Druid form is cancelled. With up to `FO_MAX_UNIT_AURAS` helpful buffs (default 32), it first cancels the buff matching that active form by exact name; otherwise, or if the buff cannot be found, it recasts the verified form spell. Direct buff cancellation can work when casting is prevented; the fallback is subject to normal casting restrictions.


## Rogue Poisons

```lua
/script fo_poison('instant')
```

Applies the highest usable rank of the requested poison in your bags. Short names: `instant`, `deadly`, `crippling`, `mind-numbing`, `wound`, `dissolvent`, `corrosive`, `agitating`. English item names are matched exactly, ignoring case; unnumbered rank 1 and Roman ranks I–X are recognized. An input other than these eight short names is treated as a complete item name, matched exactly while ignoring case and trimming surrounding whitespace. For example: `fo_poison('Custom Poison Name')` or `fo_poison('Custom Poison Name', 'off')`. Include any rank suffix in the exact name; custom names do not automatically select other ranks. If the named item is missing or ineligible, nothing is used. Only specify items intended for weapon application; custom input does not verify that the item is a poison. Rogues only.

Left click uses main hand (16), right click uses off hand (17), and keyboard activation defaults to main hand. Automatic selection captures the original OnClick button on default action buttons and Bongos buttons before macro execution can replace `arg1` with macro text. The original handler is preserved and the captured value is cleared after execution. Right-click registration is not changed: the bar/macro runner must actually execute the macro on right click. If the runner does not preserve click context, explicitly pass the hand: `fo_poison('instant', 'main')` or `fo_poison('instant', 'off')`. A passed `arg1` also works when the caller has the click context. Missing weapons and recognized shields/off-hand held items are rejected.

Poison and Oil share the weapon-coating engine, including cooldown/level checks, temporary-enchant replacement and delayed item targeting. The chosen hand is retained until application. This does not certify successful application on the server; Oil application remains under investigation on the user's client. For diagnostics use `fo_poison('instant', nil, true)`.
