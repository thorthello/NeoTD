# NeoTD

> **Release `v1.0.0` (Stable):** **NeoTD** is now available in stable `v1.0.0`! Download ready-to-play **Android (`.apk`)** and **Linux (`.flatpak`)** builds from the [GitHub Releases](https://github.com/thorthello/NeoTD/releases) page.

---

**Command the perimeter. Hold the line.**
<img width="961" height="567" alt="Work-start-screen" src="https://github.com/user-attachments/assets/e5283b12-5b30-4f2c-a82e-e9a5581cb52d" />
<img width="962" height="569" alt="Work-menu-04" src="https://github.com/user-attachments/assets/8249e281-c684-4a24-876a-b1a266fc94f5" />

**NeoTD** is an open-source, tactical 2D pixel-art **Tower Defense** for **Linux** and **Android**, inspired by classic 1990s mecha-industrial anime and handheld strategy games. Built in **Godot 4**, it is designed to be quick to pick up for a five-minute match while offering deep strategic freedom: customize every turret class with opposing trade-off mods, adapt to dynamic terrain, generate endless procedural battlefields, and defend your base against relentless armored mecha waves and colossal bosses.

## Key Features

### Tactical Turret Arsenal & Progression
- **5 Specialized Turret Classes (Lv 1–5 + Lv 5B Sidegrades):**
  - **Vulcan:** High-rate rotary gatling for rapid suppression (`Lv 5B: Flak` multi-target bursts).
  - **Railgun:** Long-range electromagnetic cannon that pierces heavy armor (`Lv 5B: Seismic` stun shockwave).
  - **Mortar:** Siege artillery delivering explosive area-of-effect shells and napalm zones.
  - **Frost:** Cryogenic emitter that slows, strips armor, and freezes advancing squads (`Lv 5B: Permafrost`).
  - **Tesla:** High-voltage arc pylon that chains between enemies and bypasses energy shields completely.
- **Clear At-a-Glance Upgrades & Sell Refund:** Color-coded 5-tier perimeter frames (`White → Green → Yellow → Orange → Red`) let you read tower tiers immediately on desktop or mobile, with a `60%` Coin refund when selling turrets.

### R&D Hangar: Skills & Custom Turret Mods
- **Browser-Style `SKILL` & `MOD` Hangar:** Earn **Data Cores (`DC`)** from mission milestones (zero pay-to-win) and invest them into permanent tactical tools—with a full **`[ RESET ]`** option to refund 100% of spent `DC` and experiment freely.
- **4-Slot Per-Turret Loadouts & Opposing Trade-Off Mods:** Purchase stackable mods in `SKILL` and equip up to **4 modules per turret class** in `MOD` (including 4x identical stacks) with a live stat preview:
  - *Core Tuning:* **Heavy Calibration** (`+20% DMG / -15% RoF`) vs **Rapid Cycler** (`+20% RoF / -15% DMG`)
  - *Optics & Coils:* **Long Barrel Optics** (`+15% Range / -10% DMG`) vs **Overcharged Coils** (`+10% DMG / -15% Range`)
  - *Payload:* **Armor Piercer** (`+20% Armor Pen / -15% Shield DMG`) vs **Shield Breaker** (`+30% Shield DMG / -10% Armor DMG`)
- **Targeting AI Chips & Global Range Calibration:** Unlock specialized targeting priorities (`Breaker`, `Shatter`, `Cluster`, `No-Chill`) and set each turret's default AI chip on deploy.

### Maps, Procedural Generation & Terrain Synergies
- **20 Hand-Crafted Campaign Sectors:** Progress across 4 escalating acts with expanding grid dimensions (`20x11` up to `34x18`), multi-spawn routes, and `CORE-00` Boss encounters.
- **Procedural Seed & Infinite Modes:** Enter or roll any **Procedural Seed** to generate varied layouts across 5 distinct topological architectures (horizontal sweeps, perimeter spirals, organic waypoint mazes, twin-lane conduits, and stepped terraces), or test your builds in **Infinite** mode.
- **Interactive Terrain Tiles:** Build on `Elevated Platforms` (`+10% Range`) and `Energy Cores` (`+10% Damage`), or exploit `Water` channels (slows enemies & amplifies Tesla) and `Slope` speed ramps.

### Active Special Abilities & Quality of Life
- **Chargeable Air & Tactical Support:** Convert enemy damage into energy for **Airstrike** (line napalm bombing), **Overboost 5x** (`5.0x` fire rate + `+50%` damage), and **Plasma Bomb** (full-screen shield strip & stun).
- **Deterministic `1x / 2x / 3x` Speed & Auto-Wave:** Pause anytime, toggle **Auto-Wave** for seamless wave chaining, or run combat at `3x` speed with identical deterministic math.
- **100% Original 16-Bit Retro Audio:** Pre-baked chiptune BGM and punchy SFX with independent volume/mute controls and zero runtime CPU overhead.
- **Cross-Device Save Backup (`.json`):** Export and import your progress directly as a `.json` file inside **Settings**—move your saves between Linux and Android with no account or cloud lock-in required.

## Download & Platforms

Pre-built **v1.0.0** packages are available on the [GitHub Releases](https://github.com/thorthello/NeoTD/releases) page:
- **Android (`.apk`):** Download `NeoTD-v1.0.0-android.apk` and install on your device.
- **Linux (`.flatpak`):** Download `NeoTD-v1.0.0-linux-x86_64.flatpak` and install with:
  ```bash
  flatpak install --user NeoTD-v1.0.0-linux-x86_64.flatpak
  flatpak run org.neotd.game
  ```
- **Source:** Clone the repository and open with **Godot 4.7+**.

## License

**NeoTD** is Free & Open Source Software released under the **GNU Affero General Public License v3.0 (`AGPL-3.0-or-later`)**. See [LICENSE](LICENSE) for full terms.
