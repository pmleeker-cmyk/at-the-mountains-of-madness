# Innsmouth Vigil

A playable 2D cosmic horror vertical slice inspired by H.P. Lovecraft's public-domain Mythos (*The Shadow Over Innsmouth*, *The Call of Cthulhu*).

Set inside **Room 428 of the Gilman House Hotel** during a howling November 1927 nor'easter, you explore by flickering brass lantern, investigate forbidden relics, manage your **Sanity**, and race to find a way out before the door gives way—or your mind breaks.

---

## Download the Desktop App

Pre-built downloadable apps for **Windows**, **macOS**, and **Linux** are built automatically via GitHub Actions and published on the **[Releases page](https://github.com/pmleeker-cmyk/innsmouth-vigil/releases)**:

- **Windows:** Download the `.exe` (portable or installer)
- **macOS:** Download the `.zip` and extract `Innsmouth Vigil.app`
- **Linux:** Download the `.AppImage` (`chmod +x` and run) or `.tar.gz`

> You can also play instantly without installing by downloading or opening [`src/index.html`](src/index.html) in any modern web browser.

---

## Controls

| Action | Control |
|---|---|
| Move | `A` / `D` or `←` / `→` (or click anywhere on the floor) |
| Interact / Inspect | `E` / `Space` (or click a highlighted object) |
| Open Field Journal | `J` |
| Mute / Unmute Audio | `M` |
| Fullscreen | `F` |

*Headphones are recommended for the procedural rain, foghorn, clock ticking, and sanity-reactive soundscape.*

---

## Project Structure (Beginner-Friendly)

Everything is kept intentionally small, readable, and dependency-free inside the game itself:

- `src/index.html` — The complete playable 2D game (HTML5 Canvas + procedural Web Audio + dialogue/sanity system)
- `electron/main.js` — Wraps the game inside a native desktop window (Windows, macOS, Linux)
- `build/icon.png` — Custom brass lantern app icon
- `.github/workflows/release.yml` — Automatically builds and publishes downloadable desktop apps whenever a version tag like `v1.0.0` is pushed

---

## Run Locally (Optional)

```bash
npm install
npm start
```

To build a desktop package locally:

```bash
npm run dist:linux   # or dist:win / dist:mac
```

---

## License

MIT. Lovecraft Mythos references draw from H.P. Lovecraft's original public-domain works.
