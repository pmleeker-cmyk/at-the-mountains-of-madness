#!/usr/bin/env node
"use strict";

const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.resolve(__dirname, "..");
const GAME_DIR = path.join(ROOT, "src", "game");
const OUT_FILE = path.join(ROOT, "src", "index.html");

const JS_FILES = [
  "constants.js",
  "state.js",
  "audio.js",
  "combat.js",
  "world.js",
  "ui.js",
  "update.js",
  "render.js",
  "main.js",
];

function build() {
  const pkg = JSON.parse(fs.readFileSync(path.join(ROOT, "package.json"), "utf8"));
  const template = fs.readFileSync(path.join(GAME_DIR, "template.html"), "utf8");
  const styles = fs.readFileSync(path.join(GAME_DIR, "styles.css"), "utf8");
  const assetsRaw = fs.readFileSync(path.join(GAME_DIR, "assets.json"), "utf8").trim();

  // Validate assets JSON
  const assetsObj = JSON.parse(assetsRaw);
  const assetCount = Object.keys(assetsObj).length;

  const chunks = [];
  chunks.push(`    const GAME_VERSION = ${JSON.stringify(pkg.version)};`);
  chunks.push(`    const BLENDER_ASSETS = ${assetsRaw};`);

  for (const file of JS_FILES) {
    const filePath = path.join(GAME_DIR, "js", file);
    const code = fs.readFileSync(filePath, "utf8");
    chunks.push(`\n    // === ${file} ===\n${code}`);
  }

  const combinedJs = `(() => {\n  "use strict";\n${chunks.join("\n")}\n})();`;

  // Syntax-check combined JS before writing output
  new vm.Script(combinedJs, { filename: "src/index.html#<script>" });

  let html = template
    .replace("<!-- GAME_VERSION -->", pkg.version)
    .replace("/* INLINE_STYLES */", () => styles)
    .replace("/* INLINE_SCRIPT */", () => combinedJs);

  fs.writeFileSync(OUT_FILE, html, "utf8");
  const kb = (Buffer.byteLength(html, "utf8") / 1024).toFixed(1);
  console.log(`Built src/index.html (${kb} KB, v${pkg.version}, ${assetCount} assets, ${JS_FILES.length} modules)`);
}

if (require.main === module) {
  build();
}

module.exports = { build, JS_FILES };
