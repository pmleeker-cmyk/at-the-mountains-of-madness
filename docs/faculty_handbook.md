# Notes from the Northwing — 1931 Miskatonic Faculty Handbook

*Office of the Dean · History Department (Northwing) · Arkham, Massachusetts · Autumn Term 1931*

---

## 1. Your Role & The Campus Loop
You play as a young **Professor of History at Miskatonic University**. Every journey begins calmly in **Chapter 0**—your oak-paneled study in the Northwing of History Hall—where there are no enemies, no survival drains, and no time pressure.

1. **Explore the Campus Rooms:** Walk your **Professor's Study**, **Orne Memorial Library**, and **the Faculty Lounge** to read incoming wires, inspect curios, check the department pinboard, and gather **Expedition Preparations**.
2. **Consult Your Casebook & Curio Vitrine:** Review unlocked Museum Curios (persistent bonuses carried across runs) and save your Autumn Term progress at your oak desk.
3. **Follow a Lead:**
   - **Step through the Study Door** to charter south aboard the *S.S. Arkham* toward **Ross Island, Antarctica** (*Chapters I–III*).
   - **Unlatch the Humming Antarctic Crate** to face the **Arkham Campus Blackout** (*Chapter IV*).
   - *(Upcoming)* Follow coastal and valley leads to **Innsmouth** and **Dunwich**.

---

## 2. Controls Reference (Keyboard, Mouse & Gamepad)

| Action | Keyboard / Mouse | Gamepad |
|---|---|---|
| **Move Left / Right** | `A` / `D` or `←` / `→` | Left Stick / D-Pad |
| **Jump / Mantle Ledge** | `W` or `↑` | `A` (South) |
| **Crouch / Slide / Drop Platform** | `S` or `Shift` | `B` / Down + `A` |
| **Dash** | `Space` | `B` (East) |
| **Interact / Inspect / Talk** | `E` | `X` (West) |
| **Journal, Casebook & Controls** | `Tab` | `Back` / `Select` |
| **Shortwave Radio (`REC-4`)** | `R` | `LB` |
| **Pause / Settings** | `Esc` | `Start` |

### Expedition Field Tools *(Active in Chapters I–IV; safely stowed in Chapter 0)*
| Tool | Keyboard / Mouse | Gamepad | Purpose |
|---|---|---|---|
| **Headlamp / UV Quartz Filter** | `L` | `Y` | Illuminates dark halls & banishes the Haunter of the Dark; UV mode reveals invisible threats and secret seams. |
| **Aim & Throw Flare** | Hold & Release `F` (aim w/ Mouse or `W/S`) | `RB` + Right Stick | Warms cold zones, reveals silhouettes, and stuns/repels Shoggoths; Ibn-Ghazi Salt Flares materialize invisible horrors. |
| **Plant Blasting Charge** | Hold & Release `C` | `RT` | Breaches cracked ice walls and fractured basalt bulkheads. |
| **1931 Flash Camera** | `V` | `LT` | Magnesium flash cone that blinds stalking predators and captures evidence plates. |
| **Ice Pick Swing** | `X` or Left Click | `X` (in combat) | Breaks ice shelves, parries swooping Night-Gaunts, and pings hidden refractive walls. |
| **Warming Flask / Cooling Ampoule** | `Q` | `D-Pad Up` | Restores Heat in Antarctica or drops thermal signature near vents. |

---

## 3. Expedition Survival Essentials (Chapters I–IV)
- **Heat & Sanity:** In Antarctica, katabatic gales drain Heat—crouch/slide into shelter cairns or return to camp stoves. Witnessing Mythos anomalies drains Sanity; keep your headlamp steady and read field notes to build **Insight**.
- **Shortwave Radio (`[R]`):** Tune the `REC-4` receiver to core expedition bands and hidden **Ghost Frequencies** (`88.8`, `91.8`, `95.4`, `101.2`, `106.0`, `107.0`, `107.8 kHz`) for real mechanical payoffs—from Salt Flare recipes to sonar extensions and inductive battery recharges.
- **2.5D Verticality:** Use upper catwalks (`y = 2.35m`) and low arch culverts (`low_tunnels`) to bypass ground stalkers, but stay alert for Mi-Go scouts above and Brown Jenkin scurriers below.

---

## 4. Launcher & Safety Commands
- **Normal Launch (Auto-Updates from GitHub):** Click your **Notes from the Northwing** desktop app icon (or run `./build/play-latest.sh`). On first launch after the rename, it automatically migrates your saves, settings, and unlocked curios from the legacy *At the Mountains of Madness* folder.
- **Roll Back to Known-Good Baseline:** `./build/play-latest.sh --rollback` (checks out `baseline-study-v1`).
- **Return to Latest `main`:** `./build/play-latest.sh --latest`.
