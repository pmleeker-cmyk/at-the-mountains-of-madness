const { app, BrowserWindow, Menu } = require("electron");
const fs = require("fs");
const https = require("https");
const path = require("path");

const REMOTE_GAME_URL =
  "https://raw.githubusercontent.com/pmleeker-cmyk/at-the-mountains-of-madness/main/src/index.html";

function readMeta(metaPath) {
  try {
    return JSON.parse(fs.readFileSync(metaPath, "utf8"));
  } catch {
    return {};
  }
}

function writeAtomic(filePath, content) {
  const tmpPath = `${filePath}.tmp`;
  fs.writeFileSync(tmpPath, content, "utf8");
  fs.renameSync(tmpPath, filePath);
}

function fetchLatestGame(url, etag, timeoutMs = 4500, redirectsLeft = 3) {
  return new Promise((resolve) => {
    const headers = { "User-Agent": "MountainsOfMadness-Electron" };
    if (etag) headers["If-None-Match"] = etag;

    const req = https.get(url, { timeout: timeoutMs, headers }, (res) => {
      if (
        res.statusCode &&
        [301, 302, 307, 308].includes(res.statusCode) &&
        res.headers.location &&
        redirectsLeft > 0
      ) {
        res.resume();
        return resolve(fetchLatestGame(res.headers.location, etag, timeoutMs, redirectsLeft - 1));
      }
      if (res.statusCode === 304) {
        res.resume();
        return resolve({ status: 304 });
      }
      if (res.statusCode !== 200) {
        res.resume();
        return resolve(null);
      }
      let body = "";
      res.setEncoding("utf8");
      res.on("data", (chunk) => { body += chunk; });
      res.on("end", () => {
        if (body.length > 10000 && body.includes("</html>")) {
          resolve({ status: 200, body, etag: res.headers.etag || null });
        } else {
          resolve(null);
        }
      });
    });
    req.on("error", () => resolve(null));
    req.on("timeout", () => { req.destroy(); resolve(null); });
  });
}

function isValidHtmlFile(filePath) {
  try {
    const stat = fs.statSync(filePath);
    if (stat.size < 10000) return false;
    const content = fs.readFileSync(filePath, "utf8");
    return content.includes("</html>");
  } catch {
    return false;
  }
}

function resolveInitialGameFile() {
  const bundledPath = path.join(__dirname, "..", "src", "index.html");
  const cachePath = path.join(app.getPath("userData"), "latest.html");
  if (isValidHtmlFile(cachePath)) {
    try {
      const bundledStat = fs.statSync(bundledPath);
      const cacheStat = fs.statSync(cachePath);
      // Prefer freshly installed bundled build if it's newer than an older cached download
      if (bundledStat.mtimeMs > cacheStat.mtimeMs) return bundledPath;
      return cachePath;
    } catch {
      return cachePath;
    }
  }
  return bundledPath;
}

async function refreshGameCacheInBackground() {
  const userData = app.getPath("userData");
  const cachePath = path.join(userData, "latest.html");
  const metaPath = path.join(userData, "latest.meta.json");
  const meta = readMeta(metaPath);

  const result = await fetchLatestGame(REMOTE_GAME_URL, meta.etag || null);
  if (!result || result.status !== 200 || !result.body) return;

  try {
    writeAtomic(cachePath, result.body);
    writeAtomic(metaPath, JSON.stringify({
      etag: result.etag,
      updatedAt: new Date().toISOString(),
    }));
  } catch {
    // Ignore cache write errors; bundled/cached copy remains intact
  }
}

function createWindow() {
  const win = new BrowserWindow({
    width: 1280,
    height: 720,
    minWidth: 800,
    minHeight: 500,
    backgroundColor: "#040608",
    title: "At the Mountains of Madness",
    icon: path.join(__dirname, "..", "build", "icon.png"),
    webPreferences: {
      nodeIntegration: false,
      contextIsolation: true,
    },
  });

  // Hide default menu bar for an immersive game window
  Menu.setApplicationMenu(null);

  // Instant startup from cache or bundled copy, then ETag-check GitHub in the background
  const gameFile = resolveInitialGameFile();
  win.loadFile(gameFile);
  refreshGameCacheInBackground();
}

app.whenReady().then(() => {
  createWindow();

  app.on("activate", () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on("window-all-closed", () => {
  if (process.platform !== "darwin") app.quit();
});
