#!/usr/bin/env node
"use strict";

const assert = require("assert");
const fs = require("fs");
const path = require("path");
const vm = require("vm");
const { build, JS_FILES } = require("./build");

const ROOT = path.resolve(__dirname, "..");
const GAME_DIR = path.join(ROOT, "src", "game");

function createMockDom(templateHtml) {
  const elements = new Map();
  const makeEl = (tag = "div", id = "") => {
    const classes = new Set();
    const listeners = {};
    const el = {
      tagName: tag.toUpperCase(),
      id,
      textContent: "",
      innerHTML: "",
      value: "924",
      style: {},
      dataset: {},
      children: [],
      attributes: {},
      classList: {
        add: (...c) => c.forEach(x => classes.add(x)),
        remove: (...c) => c.forEach(x => classes.delete(x)),
        toggle: (c, force) => {
          if (force === undefined) {
            if (classes.has(c)) classes.delete(c);
            else classes.add(c);
          } else if (force) classes.add(c);
          else classes.delete(c);
        },
        contains: (c) => classes.has(c),
      },
      get className() { return [...classes].join(" "); },
      set className(v) { classes.clear(); String(v || "").split(/\s+/).filter(Boolean).forEach(x => classes.add(x)); },
      addEventListener: (ev, fn) => { (listeners[ev] ||= []).push(fn); },
      dispatchEvent: (ev, payload = {}) => { (listeners[ev] || []).forEach(fn => fn(payload)); },
      appendChild: (child) => { el.children.push(child); return child; },
      setAttribute: (k, v) => { el.attributes[k] = v; },
      querySelector: () => makeEl("span"),
      querySelectorAll: () => [],
      getBoundingClientRect: () => ({ left: 0, top: 0, width: 1280, height: 720 }),
      blur: () => {},
      closest: () => null,
      getContext: () => ({
        save() {}, restore() {}, scale() {}, translate() {}, fillRect() {}, clearRect() {},
        beginPath() {}, closePath() {}, moveTo() {}, lineTo() {}, arc() {}, ellipse() {},
        quadraticCurveTo() {}, fill() {}, stroke() {}, strokeRect() {}, drawImage() {},
        setLineDash() {}, strokeText() {}, fillText() {},
        measureText: (t) => ({ width: String(t).length * 5 }),
        createLinearGradient: () => ({ addColorStop() {} }),
        createRadialGradient: () => ({ addColorStop() {} }),
      }),
    };
    return el;
  };

  const idRe = /id=["']([^"']+)["']/g;
  let m;
  while ((m = idRe.exec(templateHtml)) !== null) {
    elements.set(m[1], makeEl(m[1] === "scene" ? "canvas" : "div", m[1]));
  }

  const storage = new Map();
  const windowListeners = {};
  const sandbox = {
    console,
    Math,
    Date,
    Number,
    String,
    Boolean,
    Array,
    Object,
    Set,
    Map,
    JSON,
    RegExp,
    Error,
    performance: { now: () => 1000 },
    setTimeout: () => 1,
    clearTimeout: () => {},
    requestAnimationFrame: () => 1,
    Image: class MockImage { constructor() { this.complete = true; this.naturalWidth = 64; this.naturalHeight = 64; } },
    localStorage: {
      getItem: (k) => (storage.has(k) ? storage.get(k) : null),
      setItem: (k, v) => storage.set(k, String(v)),
    },
    document: {
      body: makeEl("body"),
      activeElement: null,
      fullscreenElement: null,
      documentElement: { requestFullscreen: () => Promise.resolve() },
      exitFullscreen: () => Promise.resolve(),
      getElementById: (id) => {
        if (!elements.has(id)) elements.set(id, makeEl("div", id));
        return elements.get(id);
      },
      createElement: (tag) => makeEl(tag),
      createTextNode: (txt) => ({ nodeType: 3, textContent: txt }),
      querySelectorAll: () => [],
    },
    window: null,
  };
  sandbox.window = sandbox;
  sandbox.addEventListener = (ev, fn) => { (windowListeners[ev] ||= []).push(fn); };
  sandbox._elements = elements;
  sandbox._windowListeners = windowListeners;
  return sandbox;
}

function runChecks() {
  let passed = 0;
  function check(name, fn) {
    fn();
    passed++;
    console.log(`  [PASS] ${name}`);
  }

  console.log("Running At the Mountains of Madness verification suite...\n");

  let builtHtml = "";
  check("Build produces valid src/index.html", () => {
    build();
    builtHtml = fs.readFileSync(path.join(ROOT, "src", "index.html"), "utf8");
    assert(builtHtml.includes("<!DOCTYPE html>"), "Missing DOCTYPE");
    assert(builtHtml.includes("</html>"), "Missing closing </html>");
    assert(builtHtml.includes("const BLENDER_ASSETS = {"), "Missing embedded BLENDER_ASSETS");
    assert(!builtHtml.includes("/* INLINE_STYLES */"), "Unreplaced INLINE_STYLES placeholder");
    assert(!builtHtml.includes("/* INLINE_SCRIPT */"), "Unreplaced INLINE_SCRIPT placeholder");
    assert(!builtHtml.includes("<!-- GAME_VERSION -->"), "Unreplaced GAME_VERSION placeholder");
  });

  check("electron/main.js parses with zero syntax errors", () => {
    const code = fs.readFileSync(path.join(ROOT, "electron", "main.js"), "utf8");
    new vm.Script(code, { filename: "electron/main.js" });
    assert(code.includes("If-None-Match"), "Expected ETag conditional request in electron/main.js");
    assert(code.includes("refreshGameCacheInBackground"), "Expected non-blocking background refresh");
  });

  const template = fs.readFileSync(path.join(GAME_DIR, "template.html"), "utf8");
  const allJs = JS_FILES.map(f => fs.readFileSync(path.join(GAME_DIR, "js", f), "utf8")).join("\n");
  const assets = JSON.parse(fs.readFileSync(path.join(GAME_DIR, "assets.json"), "utf8"));

  check("Every document.getElementById(...) target exists in template.html", () => {
    const missing = [];
    const re = /getElementById\(\s*["']([^"']+)["']\s*\)/g;
    let m;
    while ((m = re.exec(allJs)) !== null) {
      const id = m[1];
      if (!new RegExp(`id=["']${id}["']`).test(template)) {
        missing.push(id);
      }
    }
    assert.deepStrictEqual(missing, [], `Missing DOM IDs in template.html: ${missing.join(", ")}`);
  });

  check("Every static bImgs.<key> reference exists in assets.json", () => {
    const missing = [];
    const re = /\bbImgs\.([a-zA-Z0-9_]+)/g;
    let m;
    while ((m = re.exec(allJs)) !== null) {
      if (!Object.prototype.hasOwnProperty.call(assets, m[1])) {
        missing.push(m[1]);
      }
    }
    assert.deepStrictEqual(missing, [], `Missing Blender asset keys: ${missing.join(", ")}`);
  });

  check("No stale innsmouth-vigil references in workflow or README", () => {
    const yml = fs.readFileSync(path.join(ROOT, ".github", "workflows", "release.yml"), "utf8");
    const readme = fs.readFileSync(path.join(ROOT, "README.md"), "utf8");
    assert(!/innsmouth/i.test(yml), "Stale innsmouth reference in release.yml");
    assert(!/innsmouth/i.test(readme), "Stale innsmouth reference in README.md");
  });

  // Execute the built bundle's script inside a mocked DOM sandbox for runtime integration tests
  const scriptMatch = builtHtml.match(/<script>([\s\S]*?)<\/script>/);
  assert(scriptMatch, "Could not locate <script> in built src/index.html");
  // Expose update() in test copy so we can tick simulation deterministically
  const instrumentedScript = scriptMatch[1].replace(
    "window.__MOM_DEBUG__ = {",
    "window.__MOM_DEBUG__ = { update, startClimax, triggerEnding, renderArchive, updateHud,"
  );
  const sandbox = createMockDom(template);
  vm.runInNewContext(instrumentedScript, sandbox, { filename: "src/index.html#<runtime-test>" });
  const dbg = sandbox.__MOM_DEBUG__;
  assert(dbg && dbg.state, "__MOM_DEBUG__ hook missing");

  check("Deterministic expedition generation & difficulty scaling", () => {
    dbg.buildExpedition("81S-777", "standard");
    const code1 = [...dbg.state.gateCode];
    const freqs1 = { ...dbg.state.radioFreqs };
    assert.strictEqual(dbg.state.flares, 3);

    dbg.buildExpedition("81s-777!!", "hard");
    assert.strictEqual(dbg.state.seed, "81S-777");
    assert.deepStrictEqual(Array.from(dbg.state.gateCode), code1);
    assert.strictEqual(JSON.stringify(dbg.state.radioFreqs), JSON.stringify(freqs1));
    assert.strictEqual(dbg.state.flares, 2);
  });

  check("Menu pause freezes Shoggoth, heat, battery, and Danforth morale", () => {
    dbg.buildExpedition("81S-777", "standard");
    dbg.startGame();
    dbg.state.playerX = dbg.state.ruinsStartX + 120;
    dbg.state.shoggothX = dbg.state.playerX + 80;
    dbg.toggleJournal(true);

    const h0 = dbg.state.heat, b0 = dbg.state.battery, sx0 = dbg.state.shoggothX, m0 = dbg.state.danforthMorale;
    for (let i = 0; i < 60; i++) dbg.update(0.05);
    assert.strictEqual(dbg.state.heat, h0, "Heat drained while journal open");
    assert.strictEqual(dbg.state.battery, b0, "Battery drained while journal open");
    assert.strictEqual(dbg.state.shoggothX, sx0, "Shoggoth moved while journal open");
    assert.strictEqual(dbg.state.danforthMorale, m0, "Danforth morale changed while journal open");
    dbg.toggleJournal(false);
  });

  check("Shortwave Radio tactical payoffs (Arkham, Lake, Abyss)", () => {
    dbg.state.danforthPanicked = true;
    dbg.state.danforthMorale = 30;
    dbg.toggleRadio(true);
    const slider = sandbox._elements.get("radio-slider");

    slider.value = String(Math.round(dbg.state.radioFreqs.ship * 10));
    dbg.updateRadioSignal();
    assert.strictEqual(dbg.state.radioUsed.ship, true);
    assert.strictEqual(dbg.state.danforthPanicked, false, "Arkham broadcast should steady Danforth");

    slider.value = String(Math.round(dbg.state.radioFreqs.lake * 10));
    dbg.updateRadioSignal();
    assert.strictEqual(dbg.state.radioUsed.lake, true);
    assert(dbg.state.knownGlyphs.some(Boolean), "Lake broadcast should decode a Star Seal glyph");

    slider.value = String(Math.round(dbg.state.radioFreqs.abyss * 10));
    dbg.updateRadioSignal();
    assert.strictEqual(dbg.state.radioUsed.abyss, true);
    assert(dbg.state.sonarPingTimer > 0, "Abyss broadcast should trigger sonar ping");
    dbg.toggleRadio(false);
  });

  check("Star Lock dial has Step Back and Escape exits cleanly", () => {
    dbg.state.muralsDecoded.add("mural_1");
    dbg.state.muralsDecoded.add("mural_2");
    const gate = dbg.state.hotspots.find(h => h.id === "gate");
    dbg.interact(gate);
    assert.strictEqual(dbg.state.dialogueOpen, true);
    const choices = sandbox._elements.get("log-choices").children;
    assert(choices.some(c => c.children.some(ch => ch.textContent === "Step Back")), "Star Lock missing Step Back choice");
    dbg.closeLog();
    assert.strictEqual(dbg.state.dialogueOpen, false);
  });

  check("Opened Five-Pointed Gate transitions automatically into 4-zone Chapter II", () => {
    dbg.startClimax("open");
    dbg.state.gateOpened = true;
    dbg.state.playerX = dbg.state.gateX;
    dbg.update(0.05);

    assert.strictEqual(dbg.state.chapter, 2, "Expected transition into Chapter 2");
    assert.strictEqual(dbg.state.zones.length, 4, "Expected 4 zones in Chapter 2");
    assert.strictEqual(dbg.state.beacons.length, 3, "Expected 3 Elder Beacons");
    assert.strictEqual(dbg.state.alcoves.length, 2, "Expected 2 hiding alcoves in Chapter 2");

    // Advance past chapter transition card
    for (let i = 0; i < 60; i++) dbg.update(0.05);
    assert.strictEqual(dbg.state.chapterTransitionTimer, 0);
    dbg.updateHud();
    assert.strictEqual(sandbox._elements.get("mini-obj-label").textContent, "Beacons");
    assert.strictEqual(sandbox._elements.get("mini-murals").textContent, "0/3");
    assert(sandbox._elements.get("chase-banner").textContent.includes("CHAPTER II"), "Chapter II banner must persist after updateHud()");

    // Verify warm subterranean sea restores heat rather than freezing
    dbg.state.heat = 70;
    dbg.state.playerX = 400; // far from x=82
    dbg.update(0.05);
    assert(dbg.state.heat > 70, "Chapter II subterranean sea should gently warm core temperature");
  });

  check("Chapter II Elder Beacons & full-Insight 5th ending choice", () => {
    dbg.state.insight = 100;
    const bHotspots = dbg.state.hotspots.filter(h => h.kind === "beacon");
    assert.strictEqual(bHotspots.length, 3);

    dbg.interact(bHotspots[0]);
    assert.strictEqual(sandbox._elements.get("mini-murals").textContent, "1/3");
    dbg.interact(bHotspots[1]);
    assert.strictEqual(sandbox._elements.get("mini-murals").textContent, "2/3");
    dbg.interact(bHotspots[2]);

    // With 100% insight, lighting the 3rd beacon presents both Chapter II endings
    assert.strictEqual(dbg.state.dialogueOpen, true, "Expected dual ending choice at full Insight");
    dbg.selectLogChoice(1); // Choose "Beyond the Mountains" (insight ending)
    assert.strictEqual(dbg.state.ended, true);
    assert.strictEqual(sandbox._elements.get("end-title").textContent, "BEYOND THE MOUNTAINS");
    assert.strictEqual(sandbox._elements.get("arch-endings").textContent, "1 / 5");
  });

  console.log(`\nAll ${passed} checks passed.`);
}

runChecks();
