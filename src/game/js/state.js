    const ARCHIVE_KEY = "mom_archive_v1";
    const SETTINGS_KEY = "mom_settings_v1";

    function loadSettings() {
      try {
        const raw = localStorage.getItem(SETTINGS_KEY);
        if (raw) {
          const parsed = JSON.parse(raw);
          return {
            volume: typeof parsed.volume === "number" ? Math.max(0, Math.min(1, parsed.volume)) : 0.8,
            muted: Boolean(parsed.muted),
            difficulty: DIFFICULTIES[parsed.difficulty] ? parsed.difficulty : "standard",
          };
        }
      } catch (e) {}
      return { volume: 0.8, muted: false, difficulty: "standard" };
    }

    function saveSettings() {
      try {
        localStorage.setItem(SETTINGS_KEY, JSON.stringify({
          volume: state.volume,
          muted: state.muted,
          difficulty: state.difficulty,
        }));
      } catch (e) {}
    }

    function loadArchive() {
      try {
        const raw = localStorage.getItem(ARCHIVE_KEY);
        if (raw) {
          const parsed = JSON.parse(raw);
          return {
            endings: Array.isArray(parsed.endings) ? parsed.endings : [],
            cleared: parsed.cleared || 0,
            kills: parsed.kills || 0,
            bestSec: parsed.bestSec || null,
          };
        }
      } catch (e) {}
      return { endings: [], cleared: 0, kills: 0, bestSec: null };
    }

    const initialSettings = loadSettings();

    const state = {
      seed: randomSeedCode(),
      difficulty: initialSettings.difficulty,
      started: false, ended: false, time: 0, cameraX: 0,
      worldW: 2520, ruinsStartX: 840, gateX: 2380,
      zones: [], hotspots: [], stoneCracks: [], mtnPeaks: [], icicleDeco: [],
      alcoves: [], iceWalls: [],
      radioFreqs: { ship: 94.2, lake: 99.8, abyss: 104.6 },
      radioUsed: { ship: false, lake: false, abyss: false },
      sonarPingTimer: 0,

      playerX: 100, playerDir: 1, walkCycle: 0, stepTimer: 0, sneaking: false,
      hidden: false, hiddenFull: false, unseenCd: 0, stealthEvades: 0,
      dashTimer: 0, dashCd: 0, dashDir: 1,
      swingTimer: 0, swingCd: 0, throwTimer: 0, hurtTimer: 0, invuln: 0, shake: 0, hitFlash: 0, kills: 0,

      danforthX: 52, danforthDir: 1, danforthMorale: 100, danStepTimer: 0,
      danforthPanicked: false, danforthCallout: "", danforthCalloutTimer: 0, danforthCalloutCd: 0,
      spottedCaches: new Set(), visitedZones: new Set(), logsRead: 0,
      journalNotes: [],
      footprints: [],

      heat: 100, sanity: 100, insight: 0, echo: 0,
      battery: 100, lampOn: true, flares: 3, flasks: 0, charges: 0,
      hasPickaxe: false, hasSpecimenNotes: false,
      muralsDecoded: new Set(), crateLooted: new Set(),
      gateCode: ["STAR", "EYE", "WING"], knownGlyphs: [null, null, null], gateInput: [], gateUnlocked: false,

      thrownFlares: [], plantedCharges: [], blastWaves: [],
      tendrils: [], icicles: [], particles: [], floatTexts: [], ripples: [], snow: [], breathPuffs: [],
      phantom: null, nextPhantom: 10,

      shoggothX: 2220, shoggothStun: 0, shoggothFlash: 0, shoggothLungeCd: 6.5, shoggothLunging: 0, shoggothPatrolDir: -1,
      penguins: [], elderThing: null,
      chapter: 1, chapterTransitionTimer: 0, beacons: [], secretWalls: [], hitStop: 0, runStartTime: 0, nextAmb: 4.5,
      volume: initialSettings.volume,
      muted: initialSettings.muted,
      escapeActive: false, escapeMode: null, gateOpenTimer: 0, gateOpened: false,
      nextTendril: 4.5, nextIcicle: 3.0, nextPiping: 5.5, pipingPulse: 0, pipingOriginX: 2100,
      nextDrip: 2.2, nextGroan: 7.0, nextSlither: 1.4, nextShiver: 3.2, nextCrackle: 0.9,
      heartbeatTimer: 0, compassAngle: 0,
      dialogueOpen: false, radioOpen: false, journalOpen: false, journalTab: "status", toastTimer: 0,
    };

    function getDifficulty() {
      return DIFFICULTIES[state.difficulty] || DIFFICULTIES.standard;
    }

    function isMenuPaused() {
      return state.dialogueOpen || state.radioOpen || state.journalOpen || state.chapterTransitionTimer > 0;
    }

    function addJournalNote(id, kind, title, tag, text) {
      if (state.journalNotes.some(n => n.id === id)) return;
      state.journalNotes.unshift({ id, kind, title, tag: tag || "", text });
    }
