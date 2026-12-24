# At the Mountains of Madness *(v2.1.0)*

A stark Antarctic cosmic horror survival game inspired by H.P. Lovecraft's 1931 novella. *(Replaced the initial `Innsmouth Vigil` vertical slice.)*

Rendered in **glacial monochrome with emergency flare crimson**, you lead Prof. Dyer and Danforth across three connected zones: **Lake's Forward Camp**, the **Glacial Breach**, and the **Elder Thing Cyclopean Hall**.

---

## Key Gameplay Mechanics

- **Multi-Voice Alien Piping & Cavernous Acoustics (`v2.1.0`):** Breath-driven flute-pipe synthesizer with vibrato, formant sweeps, and dual damped stone-echo delays—featuring distant *beckoning* motifs, mimicked *"Tekeli-li!"* calls, and disharmonic *swarm* choruses that radiate faint sound arcs from the darkness.
- **Body Heat vs. Headlamp & Noise:** Manage freezing wind chill at Lake's stove while toggling your headlamp (`L`) to conserve battery.
- **Emergency Flares (`F`):** Ignite blinding crimson flares to reveal towering murals and lurking **Shoggoths**—followed by brief night-blindness.
- **Analog Base-Camp Radio (`R`):** Tune a live shortwave frequency dial (`94.2`, `99.8`, `104.6 kHz`) with static noise, expedition clues, and eerie subterranean *"Tekeli-li!"* cries.
- **Mural Deciphering & Insight vs. Sanity:** Recover the Ice Pick from the wrecked sled, chip frost from three **Elder Thing** bas-reliefs, and balance rising **Insight** against crumbling **Sanity**.
- **Echo / Sound Stealth:** Hold `Shift` to sneak quietly inside the stone halls; heavy footsteps, chiseling, and flares emit red echo rings that draw what waits in the dark.
- **Non-Euclidean Compass Drift:** Your live HUD compass points back toward camp outside—and spins wildly inside the Elder Thing city.
- **Companion Morale:** **Danforth** trails behind you; reassure him at camp and keep him steady.
- **Multiple Endings:** Freeze in silence, be consumed by *Tekeli-li!*, seal the gate and flee with Danforth, or step beyond the Black Threshold.

---

## Download Desktop Apps *(Auto-Updating!)*

Pre-built **Windows**, **macOS**, and **Linux** downloads are published automatically on the **[Releases page](https://github.com/pmleeker-cmyk/at-the-mountains-of-madness/releases)**.

**Starting with `v2.3.0`**, the desktop app automatically checks GitHub for the latest `src/index.html` every time you reopen it (with instant offline fallback)—so after installing once, new game updates appear the moment you reopen the app.

### One-Line Terminal Launch *(always pulls the latest version)*
- **macOS / Linux:**
  ```bash
  curl -fsSL https://raw.githubusercontent.com/pmleeker-cmyk/at-the-mountains-of-madness/main/scripts/play.sh | bash
  ```
- **Windows (PowerShell):**
  ```powershell
  irm https://raw.githubusercontent.com/pmleeker-cmyk/at-the-mountains-of-madness/main/scripts/play.ps1 | iex
  ```

## Controls

| Action | Key |
|---|---|
| Walk | `A` / `D` or `←` / `→` |
| Sneak (quiet) | Hold `Shift` |
| Inspect / Interact | `E`, `Space`, or click |
| Toggle Headlamp | `L` |
| Fire Emergency Flare | `F` |
| Analog Shortwave Radio | `R` |
| Mute / Unmute Audio | `M` |

## Run from Source

```bash
npm install
npm start
```
