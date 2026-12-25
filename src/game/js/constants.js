    const V_W = 512;
    const V_H = 288;
    const GROUND_Y = 232;
    const ZONE_W = 280;
    const RENDER_SCALE = 2;

    const DIFFICULTIES = {
      standard: {
        key: "standard",
        label: "Expedition",
        heatDrain: 1.0,
        damageMul: 1.0,
        shogSpeedMul: 1.0,
        startFlares: 3,
        batteryDrain: 1.0,
      },
      hard: {
        key: "hard",
        label: "Polar Gale",
        heatDrain: 1.38,
        damageMul: 1.35,
        shogSpeedMul: 1.22,
        startFlares: 2,
        batteryDrain: 1.25,
      },
    };

    const ENDINGS_TOTAL = 5;

    // 4x4 Bayer ordered dithering pattern tile
    const BAYER4 = [
      [0,  8,  2, 10],
      [12, 4, 14,  6],
      [3, 11,  1,  9],
      [15, 7, 13,  5],
    ];

    function hashSeed(str) {
      let h = 2166136261 >>> 0;
      for (let i = 0; i < str.length; i++) {
        h ^= str.charCodeAt(i);
        h = Math.imul(h, 16777619);
      }
      return h >>> 0;
    }

    function makeRng(seedStr) {
      let a = hashSeed(seedStr);
      return function() {
        a |= 0;
        a = (a + 0x6D2B79F5) | 0;
        let t = Math.imul(a ^ (a >>> 15), 1 | a);
        t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
      };
    }

    function randomSeedCode() {
      return `${78 + Math.floor(Math.random() * 11)}S-${100 + Math.floor(Math.random() * 900)}`;
    }

    function normalizeSeed(raw) {
      const cleaned = String(raw || "")
        .toUpperCase()
        .replace(/[^A-Z0-9-]/g, "")
        .slice(0, 12);
      return cleaned.length >= 2 ? cleaned : randomSeedCode();
    }

    const MURAL_POOL = [
      { title: "ARRIVAL FROM THE STARS", text: "Winged star-headed beings descending from outer void onto a boiling Earth, raising vast five-pointed cities before humanity existed." },
      { title: "CREATION OF THE SHOGGOTHS", text: "Viscous black masses shaped by hypnotic musical piping to haul cyclopean basalt blocks from the polar ocean." },
      { title: "THE GREAT REBELLION", text: "Carvings show servant protoplasm imitating the masters' five-voiced piping—surging upward in a riot of crimson eyes." },
      { title: "THE FINAL WARNING", text: "A tidal wave of black eyes sweeping a spiral stair beneath a five-pointed star seal meant never to be opened." },
      { title: "WAR WITH THE STAR-SPAWN", text: "Colossal winged Elder Things battling strange octopus-headed titans from across the cosmos amid volcanic steam." },
      { title: "THE SUBTERRANEAN SEA", text: "Far below the black masonry lies a warm, phosphorescent ocean teeming with blind albino life and ancient beacons." },
      { title: "THE FALL OF THE POLAR CITIES", text: "As ice crept south across millennia, the Old Ones retreated downward, sealing great basalt valves behind their retreating lamps." },
      { title: "CARTOGRAPHY OF MADNESS", text: "Star-charts carved in inverted relief point toward a mountain range even higher and blacker beyond the western mirage." },
    ];

    const SEAL_GLYPHS = ["STAR", "EYE", "WAVE", "WING", "SPIRE"];

    const HALL_ARCHETYPES = [
      { key: "gallery", name: "COLLAPSED GALLERY", tint: "rgba(18, 22, 28, 0.20)", icicleMul: 0.72, heatMul: 1.0, danforth: "Watch the ceiling—frost fractures everywhere." },
      { key: "specimen", name: "SPECIMEN CHAMBER", tint: "rgba(24, 72, 82, 0.22)", icicleMul: 1.1, heatMul: 1.0, danforth: "Those stone tables... they dissected something here." },
      { key: "fissure", name: "FLOODED FISSURE", tint: "rgba(16, 48, 68, 0.26)", icicleMul: 1.0, heatMul: 1.35, danforth: "Hear the drip? Black water right under the slabs." },
      { key: "vault", name: "BASALT VAULT", tint: "rgba(44, 24, 30, 0.16)", icicleMul: 1.2, heatMul: 0.92, danforth: "Five-sided masonry... older than the ice itself." },
    ];

    const LAKE_LOGS = [
      "LAKE'S NOTE (1/4): \"The dogs bolted at 3 a.m. Not a wolf sound—more like a five-note flute coming straight out of the basalt.\"",
      "LAKE'S NOTE (2/4): \"Specimen 4 shows no circulatory failure—its tissues appear freshly thawed after forty million years.\"",
      "LAKE'S NOTE (3/4): \"Gedney found footprints leading DOWN from the camp tarp. Broad, webbed, and still warm in the slush.\"",
      "LAKE'S NOTE (4/4): \"If you read this, do NOT unseal the star-door. Flares blind the black things only for seconds.\"",
    ];
