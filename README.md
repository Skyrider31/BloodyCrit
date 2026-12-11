<p align="center">
  <img src="CurseForge_Assets/curseforge_logo.png" alt="Bloody Crit Logo" width="160" />
</p>

<h1 align="center">Bloody Crit</h1>

<p align="center">
  <strong>100% useless, 100% fun (+0 DPS, pure dopamine)</strong><br />
  Dynamic blood splatters, acid-lime poison splashes, directional gravity drips, and class-colored optical spell flares on every critical strike in World of Warcraft.
</p>

---

## Previews

| Blood Mode | Poison Mode |
| :---: | :---: |
| ![Blood Mode Preview](CurseForge_Assets/preview_blood.png) | ![Poison Mode Preview](CurseForge_Assets/preview_poison.png) |

| Cast Mode (Class-Colored Flares) |
| :---: |
| ![Cast Mode Preview](CurseForge_Assets/preview_cast.png) |

---

## Visual Modes (4 Styles)

* **Blood Mode** — Realistic translucent crimson glass-lens splatters with directional gravity drips sliding outward and downward along your screen edges.
* **Poison Mode** — Vibrant acid-lime venom splashes and glowing drips, tailor-made for Rogues (and anyone who loves toxic green crits).
* **Hybrid Mode (Blood + Poison)** — Automatically splashes **Poison** on Nature crits (such as *Instant Poison* / *Deadly Poison*) and alternates between **Blood** and **Poison** on physical crits.
* **Cast Mode (Class-Colored Flares)** — Additive optical lens flares and prism sparks that automatically adapt to your **class and spell school**:
  * **Paladin & Priest:** Radiant golden Holy Light
  * **Warlock & Fire Mage:** Molten demonic orange-ember
  * **Frost Mage & Shaman:** Crystalline ice & storm cyan-blue
  * **Arcane Mage & Shadow Priest:** Ethereal violet-lavender
  * **Druid:** Solar gold, emerald nature & lunar starlight

---

## Features

* **Zero Combat Obstruction (Safe Center Zone):** Elliptical dead-zone keeps your character, target, castbars, and nameplates 100% readable at all times (configurable from `0%` to `60%`).
* **Directional Drip Physics:** Heavy impacts spawn wet liquid trails and teardrop beads that realistically slide down and slightly outward with screen perspective.
* **Crit-Power Scaling:** Bigger crits (*Ambush*, *Eviscerate*, *Pyroblast*, *Soul Fire*, etc.) dynamically scale larger based on your rolling recent crit average.
* **Zero FPS Loss & Click-Through Overlay:** Pre-allocated object pools (zero frame creation in combat, zero idle CPU when inactive) on a non-blocking overlay (`EnableMouse(false)`).
* **Modern Custom Control Panel + Minimap Button:** Clean dark-slate configuration UI with live **Test Crit** button, visual style preview cards, opacity/size/duration/safe-zone sliders, and a draggable Minimap button.
* **Fully Bilingual (EN / FR):** Automatically detects your client language on first launch, with instant `EN / FR` toggle in the UI or via slash command.
* **Optional Settings:** Include periodic crits (DoTs), include pet crits, toggle drips on/off, optional dry impact SFX.

---

## Slash Commands

| Command | Action |
| :--- | :--- |
| `/bc` or `/bloodycrit` | Open / close the settings window |
| `/bc test` | Trigger a test critical strike on screen |
| `/bc toggle` | Enable / disable the addon |
| `/bc blood` / `/bc poison` / `/bc mix` / `/bc cast` | Switch visual style instantly (great for macros) |
| `/bc minimap` | Show / hide the Minimap button |
| `/bc lang en` or `/bc lang fr` | Switch interface language |
| `/bc reset` | Reset all settings to defaults |

---

## Compatibility

* **World of Warcraft Classic Era** (`1.15.x`)
* **TBC Classic Anniversary** (`2.5.x`)
* **WoW: Forever** (`16001` — automatic smart combat fallback included)

---

*Zero extra DPS. Zero raid utility. Maximum crit satisfaction.*
