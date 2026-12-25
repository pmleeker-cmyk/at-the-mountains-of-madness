    function buildExpedition(seedStr, difficultyKey) {
      if (difficultyKey && DIFFICULTIES[difficultyKey]) {
        state.difficulty = difficultyKey;
        saveSettings();
      }
      state.seed = normalizeSeed(seedStr);
      const diff = getDifficulty();
      const rng = makeRng(state.seed);

      const pickFreq = (base, span) => Math.round((base + rng() * span) * 5) / 5;
      state.radioFreqs = { ship: pickFreq(90.2, 4.6), lake: pickFreq(96.4, 4.6), abyss: pickFreq(102.4, 4.8) };
      state.radioUsed = { ship: false, lake: false, abyss: false };
      state.sonarPingTimer = 0;

      const middle = ["ridge", "wreck", "specimen", "mural", "mural", "anomaly", "mural"];
      for (let i = middle.length - 1; i > 0; i--) {
        const j = Math.floor(rng() * (i + 1));
        [middle[i], middle[j]] = [middle[j], middle[i]];
      }
      const wIdx = middle.indexOf("wreck");
      if (wIdx > 2) [middle[1], middle[wIdx]] = [middle[wIdx], middle[1]];

      // Keep outdoor zones grouped before indoor ruins for a crisp natural breach transition
      const outdoor = middle.filter(t => ["ridge", "wreck", "specimen"].includes(t));
      const indoor = middle.filter(t => !["ridge", "wreck", "specimen"].includes(t));
      const zoneTypes = ["camp", ...outdoor, ...indoor, "gate"];

      state.zones = []; state.hotspots = []; state.stoneCracks = []; state.icicleDeco = []; state.mtnPeaks = [];
      state.alcoves = []; state.iceWalls = []; state.penguins = []; state.elderThing = null;
      state.ruinsStartX = null;

      const loreDeck = [...MURAL_POOL];
      for (let i = loreDeck.length - 1; i > 0; i--) {
        const j = Math.floor(rng() * (i + 1));
        [loreDeck[i], loreDeck[j]] = [loreDeck[j], loreDeck[i]];
      }
      const glyphDeck = [...SEAL_GLYPHS];
      for (let i = glyphDeck.length - 1; i > 0; i--) {
        const j = Math.floor(rng() * (i + 1));
        [glyphDeck[i], glyphDeck[j]] = [glyphDeck[j], glyphDeck[i]];
      }
      state.gateCode = glyphDeck.slice(0, 3);

      const archDeck = [...HALL_ARCHETYPES];
      for (let i = archDeck.length - 1; i > 0; i--) {
        const j = Math.floor(rng() * (i + 1));
        [archDeck[i], archDeck[j]] = [archDeck[j], archDeck[i]];
      }

      let x = 0, muralCount = 0, indoorIdx = 0;
      zoneTypes.forEach((type, idx) => {
        const isIndoor = ["mural", "anomaly", "gate"].includes(type);
        if (isIndoor && state.ruinsStartX === null) state.ruinsStartX = x;
        const z = { index: idx, type, x0: x, x1: x + ZONE_W, indoor: isIndoor, label: type.toUpperCase(), seed: rng(), archetype: null };
        state.zones.push(z);
        const cx = x + ZONE_W * 0.5;

        if (isIndoor) {
          for (let c = 0; c < 14; c++) {
            state.stoneCracks.push({ x: x + rng() * ZONE_W, y: 24 + rng() * (GROUND_Y - 36), len: 12 + rng() * 34, ang: rng() * Math.PI });
          }
          for (let ic = 0; ic < 11; ic++) {
            state.icicleDeco.push({ x: x + 12 + ic * 24 + (rng() - 0.5) * 10, h: 10 + rng() * 28 });
          }
          if (type !== "gate") {
            state.alcoves.push({ x: x + 54, w: 46 });
            if (indoorIdx === 0) {
              state.hotspots.push({ id: "pickup_charge", kind: "charge", label: "Blasting Charge", x: x + 228, y: 222, w: 32, h: 24 });
              state.penguins.push({
                x: x + 150, minX: x + 78, maxX: x + 252, dir: rng() < 0.5 ? 1 : -1,
                speed: 14 + rng() * 8, startled: 0, shriekCd: 0, phase: rng() * 6,
              });
            } else if (indoorIdx === 1) {
              state.hotspots.push({ id: "pickup_flask", kind: "flask", label: "Kerosene Flask", x: x + 104, y: 222, w: 28, h: 24 });
              state.penguins.push({
                x: x + 178, minX: x + 84, maxX: x + 240, dir: rng() < 0.5 ? 1 : -1,
                speed: 13 + rng() * 7, startled: 0, shriekCd: 0, phase: rng() * 6,
              });
            } else if (indoorIdx === 2) {
              state.penguins.push({
                x: x + 168, minX: x + 90, maxX: x + 245, dir: rng() < 0.5 ? 1 : -1,
                speed: 15 + rng() * 7, startled: 0, shriekCd: 0, phase: rng() * 6,
              });
            }
            indoorIdx++;
          }
        }

        if (type === "camp") {
          z.label = "LAKE'S CAMP";
          state.hotspots.push({ id: "stove", label: "Camp Stove & Tent", x: x + 82, y: 196, w: 72, h: 72 });
          state.hotspots.push({ id: "crate_camp", label: "Supply Crate", x: x + 195, y: 220, w: 38, h: 28 });
        } else if (type === "ridge") {
          z.label = "GLACIAL RIDGE";
          state.hotspots.push({ id: "crate_ridge", label: "Frozen Cache", x: cx + (rng() - 0.5) * 70, y: 220, w: 38, h: 28 });
        } else if (type === "wreck") {
          z.label = "WRECKED SLED";
          state.hotspots.push({ id: "sled", label: "Wrecked Sled (Ice Pick)", x: cx, y: 218, w: 60, h: 36 });
        } else if (type === "specimen") {
          z.label = "SPECIMEN TARP";
          state.hotspots.push({ id: "specimen", label: "Elder Thing Specimen", x: cx, y: 218, w: 56, h: 36 });
        } else if (type === "anomaly") {
          z.label = "MAGNETIC ANOMALY";
          state.hotspots.push({ id: "crate_anom", label: "Dropped Pack", x: cx, y: 220, w: 36, h: 28 });
        } else if (type === "mural") {
          muralCount++;
          const arch = archDeck[(muralCount - 1) % archDeck.length];
          z.archetype = arch;
          z.label = `${arch.name} · ${muralCount}`;
          const lore = loreDeck[(muralCount - 1) % loreDeck.length];
          const glyph = state.gateCode[(muralCount - 1) % 3];
          state.hotspots.push({ id: `mural_${muralCount}`, kind: "mural", muralIdx: (muralCount - 1) % 3, glyph, label: `Mural ${muralCount}: ${lore.title}`, lore, x: cx, y: 158, w: 64, h: 96 });
        } else if (type === "gate") {
          z.label = "OBSIDIAN GATE";
          state.gateX = x + 190;
          state.hotspots.push({ id: "gate", label: "Five-Pointed Gate", x: state.gateX, y: 162, w: 72, h: 120 });
        }
        x += ZONE_W;
      });

      state.worldW = x;
      if (state.ruinsStartX === null) state.ruinsStartX = ZONE_W * 3;

      state.iceWalls.push({ x: state.ruinsStartX + ZONE_W * 1.72, hp: 4, maxHp: 4, hitTimer: 0 });

      state.elderThing = {
        x: state.ruinsStartX + ZONE_W * 2.55,
        minX: state.ruinsStartX + ZONE_W * 1.95,
        maxX: state.gateX - 110,
        dir: -1,
        alert: 0,
        retreat: 0,
        droneCd: 0,
      };

      for (let layer = 0; layer < 2; layer++) {
        const pts = [];
        for (let px = -120; px <= state.ruinsStartX + 400; px += layer === 0 ? 58 : 40) {
          pts.push({
            x: px,
            y: (layer === 0 ? 46 : 112) + rng() * (layer === 0 ? 84 : 68),
            spire: layer === 0 && rng() < 0.28,
          });
        }
        state.mtnPeaks.push(pts);
      }

      Object.assign(state, {
        ended: false, playerX: 112, playerDir: 1, cameraX: 0,
        danforthX: 64, danforthDir: 1, danforthMorale: 100, danStepTimer: 0,
        danforthPanicked: false, danforthCallout: "", danforthCalloutTimer: 0, danforthCalloutCd: 0,
        hidden: false, hiddenFull: false, unseenCd: 0, stealthEvades: 0,
        heat: 100, sanity: 100, insight: 0, echo: 0, battery: 100, lampOn: true,
        flares: diff.startFlares, flasks: 0, charges: 0,
        hasPickaxe: false, hasSpecimenNotes: false,
        dashTimer: 0, dashCd: 0, swingTimer: 0, swingCd: 0, throwTimer: 0, hurtTimer: 0, invuln: 0, shake: 0, hitFlash: 0, kills: 0,
        shoggothX: state.gateX - 110, shoggothStun: 0, shoggothFlash: 0, shoggothLungeCd: 6, shoggothLunging: 0, shoggothPatrolDir: -1,
        escapeActive: false, escapeMode: null, gateOpenTimer: 0, gateOpened: false,
        nextTendril: 4.5, nextIcicle: 2.8, nextPiping: 5.5, pipingPulse: 0,
        nextDrip: 2.2, nextGroan: 7.0, nextSlither: 1.4, nextShiver: 3.2, nextCrackle: 0.9,
        dialogueOpen: false, radioOpen: false, journalOpen: false, chapterTransitionTimer: 0,
      });
      state.muralsDecoded.clear(); state.crateLooted.clear(); state.spottedCaches.clear(); state.visitedZones.clear();
      state.knownGlyphs = [null, null, null]; state.gateInput = []; state.gateUnlocked = false; state.logsRead = 0;
      state.journalNotes = [];
      state.phantom = null; state.nextPhantom = 11;
      state.chapter = 1; state.beacons = []; state.secretWalls = [];
      state.hitStop = 0; state.runStartTime = performance.now(); state.nextAmb = 4.5;
      state.secretWalls.push({ x: state.ruinsStartX + ZONE_W * 0.86, cracked: true, looted: false });
      state.thrownFlares = []; state.plantedCharges = []; state.blastWaves = [];
      state.tendrils = []; state.icicles = [];
      state.particles = []; state.floatTexts = []; state.ripples = []; state.breathPuffs = []; state.footprints = [];

      state.snow = [];
      for (let i = 0; i < 120; i++) {
        state.snow.push({ x: Math.random() * state.worldW, y: Math.random() * GROUND_Y, r: rng() < 0.3 ? 2 : 1, vx: -68 - rng() * 58, vy: 18 + rng() * 26 });
      }

      const cb = document.getElementById("chase-banner");
      if (cb) { cb.textContent = ""; cb.className = ""; }
      const ds = document.getElementById("danforth-sub");
      if (ds) ds.className = "";
      const cc = document.getElementById("chapter-card");
      if (cc) cc.classList.remove("visible");

      const seedInput = document.getElementById("seed-input");
      if (seedInput) seedInput.value = state.seed;
      document.getElementById("seed-badge").textContent = `SEED ${state.seed}`;
      syncDifficultyButtons();
      renderJournalNotes();
      updateHud();
    }

    function startClimax(mode) {
      state.escapeActive = true;
      state.escapeMode = mode;
      state.shoggothStun = 0;
      state.shoggothFlash = 4.0;
      state.shake = 0.95;
      state.echo = 100;
      playTekeliLi("swarm", 1.15);
      if (mode === "seal") {
        state.iceWalls = [];
        state.shoggothX = Math.min(state.worldW - 44, state.gateX + 20);
        state.playerDir = -1;
        danforthSay("RUN, DYER! BACK TO CAMP!", 3.2);
        showToast("THE HALL IS COLLAPSING — FLEE BACK TO LAKE'S CAMP!", 4.0);
      } else {
        state.gateOpenTimer = 11.0;
        state.gateOpened = false;
        state.shoggothX = Math.max(state.ruinsStartX + 40, state.gateX - 240);
        danforthSay("HOLD IT BACK UNTIL THE SEAL TURNS!", 3.2);
        showToast("FIVE-POINTED GATE UNSEALING — SURVIVE UNTIL IT OPENS!", 4.0);
      }
      updateHud();
    }

    function enterSubterraneanSea() {
      const rng = makeRng(state.seed + "-CH2");
      state.chapter = 2;
      state.escapeActive = false;
      state.escapeMode = null;
      state.gateOpened = false;
      state.chapterTransitionTimer = 2.6;

      state.zones = [
        { index: 0, type: "sea", x0: 0, x1: ZONE_W, indoor: true, label: "SUBTERRANEAN SHORE", seed: 0.2, archetype: null },
        { index: 1, type: "sea", x0: ZONE_W, x1: ZONE_W * 2, indoor: true, label: "PHOSPHORESCENT CAUSEWAY", seed: 0.45, archetype: null },
        { index: 2, type: "sea", x0: ZONE_W * 2, x1: ZONE_W * 3, indoor: true, label: "DROWNED ARCHWAY", seed: 0.72, archetype: null },
        { index: 3, type: "sea", x0: ZONE_W * 3, x1: ZONE_W * 4, indoor: true, label: "ABYSSAL PIER", seed: 0.91, archetype: null },
      ];
      state.worldW = ZONE_W * 4;
      state.ruinsStartX = 0;
      state.gateX = ZONE_W * 4 - 40;

      // Two recessed sea-basalt alcoves for stealth breaks during beacon runs
      state.alcoves = [
        { x: ZONE_W + 64, w: 46 },
        { x: ZONE_W * 2 + 195, w: 46 },
      ];
      state.iceWalls = [];
      state.secretWalls = [];
      state.penguins = [
        { x: ZONE_W + 148, minX: ZONE_W + 96, maxX: ZONE_W * 2 - 36, dir: 1, speed: 14, startled: 0, shriekCd: 0, phase: rng() * 6 },
        { x: ZONE_W * 3 + 96, minX: ZONE_W * 3 + 30, maxX: ZONE_W * 4 - 92, dir: -1, speed: 15, startled: 0, shriekCd: 0, phase: rng() * 6 },
      ];
      state.tendrils = [];
      state.icicles = [];
      state.thrownFlares = [];
      state.plantedCharges = [];
      state.footprints = [];
      state.beacons = [
        { x: ZONE_W + 205, lit: false },
        { x: ZONE_W * 2 + 115, lit: false },
        { x: ZONE_W * 3 + 210, lit: false },
      ];
      state.hotspots = [
        { id: "crate_sea", label: "Miskatonic Drop Kit", x: 162, y: 220, w: 38, h: 28 },
        { id: "pickup_sea_flask", kind: "flask", label: "Kerosene Flask", x: ZONE_W * 2 + 46, y: 222, w: 28, h: 24 },
        ...state.beacons.map((b, i) => ({
          id: `beacon_${i}`, kind: "beacon", beaconIdx: i, label: `Light Elder Beacon ${i + 1}`, x: b.x, y: 190, w: 48, h: 90,
        })),
      ];

      state.playerX = 68; state.playerDir = 1;
      state.danforthX = 28; state.danforthDir = 1;
      state.cameraX = 0;
      state.shoggothX = state.worldW - 110;
      state.shoggothStun = 3.2;
      state.shoggothLungeCd = 6.5;
      state.shoggothLunging = 0;
      state.echo = Math.min(state.echo, 35);
      state.elderThing = { x: ZONE_W * 2 + 145, minX: ZONE_W + 120, maxX: state.worldW - 95, dir: -1, alert: 0, retreat: 0, droneCd: 0 };

      state.heat = Math.max(state.heat, 72);
      state.sanity = Math.max(state.sanity, 58);
      state.battery = Math.max(state.battery, 50);
      state.flares = Math.max(state.flares, 2);

      addJournalNote(
        "chapter_2_sea",
        "mural",
        "CHAPTER II · THE SUBTERRANEAN SEA",
        "Act II",
        "Beyond the Five-Pointed Gate lies a vast subterranean ocean warmed by volcanic vents. Three unlit Elder Beacons line the pier—igniting all three may drive the Shoggoth back into the abyss."
      );

      const cc = document.getElementById("chapter-card");
      if (cc) cc.classList.add("visible");
      playChapterChord();
      setTimeout(() => {
        if (state.chapter === 2 && !state.ended) {
          danforthSay("My God... a warm ocean right under the mountains!", 3.6);
          showToast("CHAPTER II: THE SUBTERRANEAN SEA — Ignite all 3 Elder Beacons [E]", 4.5);
          playTekeliLi("beckon", 0.85, state.shoggothX);
        }
      }, 2400);

      renderJournalNotes();
      updateHud();
    }
