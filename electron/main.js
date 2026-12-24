const { app, BrowserWindow, Menu } = require("electron");
const fs = require("fs");
const https = require("https");
const path = require("path");

const REMOTE_GAME_URL =
  "https://raw.githubusercontent.com/pmleeker-cmyk/at-the-mountains-of-madness/main/src/index.html";

function fetchLatestGame(url, timeoutMs = 3500) {
  return new Promise((resolve) => {
    const req = https.get(url, { timeout: timeoutMs }, (res) => {
      if (res.statusCode !== 200) {
        res.resume();
        return resolve(null);
      }
      let body = "";
      res.setEncoding("utf8");
      res.on("data", (chunk) => { body += chunk; });
      res.on("end", () => {
        if (body.length > 10000 && body.includes("</html>")) {
          resolve(body);
        } else {
          resolve(null);
        }
      });
    });
    req.on("error", () => resolve(null));
    req.on("timeout", () => { req.destroy(); resolve(null); });
  });
}

async function resolveGameFile() {
  const bundledPath = path.join(__dirname, "..", "src", "index.html");
  const cachePath = path.join(app.getPath("userData"), "latest.html");

  const fresh = await fetchLatestGame(REMOTE_GAME_URL);
  if (fresh) {
    try {
      fs.writeFileSync(cachePath, fresh, "utf8");
      return cachePath;
    } catch {
      // Fall through to cache / bundled copy if disk write fails
    }
  }
  if (fs.existsSync(cachePath)) return cachePath;
  return bundledPath;
}

async function createWindow() {
  const win = new BrowserWindow({
    width: 1280,
    height: 720,
    minWidth: 800,
    minHeight: 500,
    backgroundColor: "#04070a",
    title: "At the Mountains of Madness",
    icon: path.join(__dirname, "..", "build", "icon.png"),
    webPreferences: {
      nodeIntegration: false,
      contextIsolation: true,
    },
  });

  // Hide default menu bar for an immersive game window
  Menu.setApplicationMenu(null);

  const gameFile = await resolveGameFile();
  win.loadFile(gameFile);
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
