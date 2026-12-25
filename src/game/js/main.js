    const canvas = document.getElementById("scene");
    canvas.width = V_W * RENDER_SCALE;
    canvas.height = V_H * RENDER_SCALE;
    const ctx = canvas.getContext("2d", { alpha: false });
    ctx.imageSmoothingEnabled = true;

    const lightCanvas = document.createElement("canvas");
    lightCanvas.width = V_W;
    lightCanvas.height = V_H;
    const lightCtx = lightCanvas.getContext("2d");

    const bImgs = {};
    const bFeathered = {};
    function makeFeatheredBg(im) {
      const c = document.createElement("canvas");
      c.width = im.naturalWidth; c.height = im.naturalHeight;
      const g = c.getContext("2d");
      g.drawImage(im, 0, 0);
      g.globalCompositeOperation = "destination-in";
      const grad = g.createLinearGradient(0, 0, c.width, 0);
      grad.addColorStop(0.0, "rgba(0,0,0,0)");
      grad.addColorStop(0.16, "rgba(0,0,0,1)");
      grad.addColorStop(0.84, "rgba(0,0,0,1)");
      grad.addColorStop(1.0, "rgba(0,0,0,0)");
      g.fillStyle = grad;
      g.fillRect(0, 0, c.width, c.height);
      return c;
    }

    for (const [k, src] of Object.entries(BLENDER_ASSETS)) {
      const im = new Image();
      if (k.startsWith("bg_")) im.onload = () => { bFeathered[k] = makeFeatheredBg(im); };
      im.src = src;
      bImgs[k] = im;
    }

    function screenToWorldX(clientX) {
      const rect = canvas.getBoundingClientRect();
      const targetAspect = V_W / V_H;
      const boxAspect = rect.width / Math.max(1, rect.height);
      let drawW = rect.width;
      let offsetX = 0;
      if (boxAspect > targetAspect) {
        drawW = rect.height * targetAspect;
        offsetX = (rect.width - drawW) * 0.5;
      }
      const normX = Math.max(0, Math.min(1, (clientX - rect.left - offsetX) / Math.max(1, drawW)));
      return normX * V_W + state.cameraX;
    }

    function getNearestHotspot(dist = 52) {
      let best = null, bd = dist;
      for (const h of state.hotspots) {
        if ((h.kind === "flask" || h.kind === "charge") && state.crateLooted.has(h.id)) continue;
        if (h.kind === "beacon" && state.beacons[h.beaconIdx] && state.beacons[h.beaconIdx].lit) continue;
        const d = Math.abs(state.playerX - h.x);
        if (d < bd) { bd = d; best = h; }
      }
      return best;
    }

    function toggleMute() {
      state.muted = !state.muted;
      saveSettings();
      document.getElementById("btn-mute").textContent = state.muted ? "Muted" : "Audio";
      if (masterGain) rampParam(masterGain.gain, state.muted ? 0 : state.volume, 0.03);
      if (windGain) rampParam(windGain.gain, state.muted ? 0 : 0.08, 0.05);
      if (staticGain && state.muted) rampParam(staticGain.gain, 0, 0.03);
    }

    function startGame() {
      const seedInput = document.getElementById("seed-input");
      if (seedInput) {
        const typed = normalizeSeed(seedInput.value);
        if (typed !== state.seed) buildExpedition(typed, state.difficulty);
      }
      initAudio();
      renderArchive();
      state.started = true;
      state.runStartTime = performance.now();
      document.getElementById("title-overlay").classList.add("hidden");
      document.getElementById("hud").classList.add("visible");
      document.getElementById("pack-bar").classList.add("visible");
      document.getElementById("action-hint").classList.add("visible");
      playTekeliLi("beckon", 0.65);
      const dLbl = getDifficulty().label;
      showToast(`Seed ${state.seed} (${dLbl}) — recover the Ice Pick & watch for dark alcoves.`, 3.8);
      updateHud();
    }

    const keys = {};
    window.addEventListener("keydown", (e) => {
      const activeTag = document.activeElement && document.activeElement.tagName;
      if (activeTag === "INPUT" && document.activeElement.id === "seed-input") {
        if (e.key === "Enter") {
          e.preventDefault();
          const val = normalizeSeed(document.activeElement.value);
          buildExpedition(val, state.difficulty);
          document.activeElement.blur();
          startGame();
        }
        return;
      }

      const k = e.key.toLowerCase();
      keys[k] = true;

      if (!state.started) {
        if (k === "enter" || k === " ") { e.preventDefault(); startGame(); }
        return;
      }

      if (state.chapterTransitionTimer > 0) {
        if ((k === "enter" || k === " " || k === "escape") && state.chapterTransitionTimer < 2.0) {
          state.chapterTransitionTimer = 0;
          const cc = document.getElementById("chapter-card");
          if (cc) cc.classList.remove("visible");
          updateHud();
        }
        return;
      }

      if (k === "tab") { e.preventDefault(); toggleJournal(); return; }
      if (k === "m") { toggleMute(); return; }
      if (k === "escape") {
        if (state.journalOpen) { toggleJournal(false); return; }
        if (state.radioOpen) { toggleRadio(false); return; }
        if (state.dialogueOpen) { state.gateInput = []; closeLog(); return; }
        return;
      }

      if (state.dialogueOpen && /^[1-9]$/.test(k)) {
        if (selectLogChoice(Number(k) - 1)) { e.preventDefault(); return; }
      }

      if (k === "r") { toggleRadio(); return; }
      if (k === "l") {
        if (isMenuPaused() || state.ended) return;
        state.lampOn = !state.lampOn && state.battery > 0;
        playTone(state.lampOn ? 520 : 280, 0.07, "square", 0.04);
        updateHud();
        return;
      }
      if (k === "f") { throwFlare(); return; }
      if (k === "q") { useFlask(); return; }
      if (k === "c") { plantCharge(); return; }
      if (k === " ") {
        e.preventDefault();
        if (state.dialogueOpen && !logChoicesList.length) closeLog();
        else triggerDash();
        return;
      }
      if (k === "x") { swingPick(); return; }
      if (k === "e" || k === "enter") {
        if (state.dialogueOpen) {
          if (!logChoicesList.length) closeLog();
          return;
        }
        if (state.danforthPanicked && Math.abs(state.playerX - state.danforthX) < 52) { steadyDanforth(); return; }
        const h = getNearestHotspot(52);
        if (h) interact(h);
      }
    });
    window.addEventListener("keyup", (e) => { keys[e.key.toLowerCase()] = false; });
    window.addEventListener("blur", () => { for (const k in keys) keys[k] = false; });

    canvas.addEventListener("click", (e) => {
      if (!state.started || isMenuPaused() || state.ended) return;
      initAudio();
      const worldX = screenToWorldX(e.clientX);
      // Click directly on a nearby hotspot (or panicked Danforth) to interact instead of swinging pick
      if (state.danforthPanicked && Math.abs(worldX - state.danforthX) < 30 && Math.abs(state.playerX - state.danforthX) < 64) {
        steadyDanforth();
        return;
      }
      const clickedHotspot = state.hotspots.find(h => {
        if ((h.kind === "flask" || h.kind === "charge") && state.crateLooted.has(h.id)) return false;
        if (h.kind === "beacon" && state.beacons[h.beaconIdx] && state.beacons[h.beaconIdx].lit) return false;
        return Math.abs(worldX - h.x) < 32 && Math.abs(state.playerX - h.x) < 62;
      });
      if (clickedHotspot && !(clickedHotspot.id === "gate" && state.escapeActive)) {
        interact(clickedHotspot);
        return;
      }
      state.playerDir = worldX >= state.playerX ? 1 : -1;
      swingPick();
    });

    const chapterCard = document.getElementById("chapter-card");
    if (chapterCard) {
      chapterCard.addEventListener("click", () => {
        if (state.chapterTransitionTimer > 0 && state.chapterTransitionTimer < 2.0) {
          state.chapterTransitionTimer = 0;
          chapterCard.classList.remove("visible");
          updateHud();
        }
      });
    }

    const seedInput = document.getElementById("seed-input");
    if (seedInput) {
      seedInput.addEventListener("change", () => {
        const val = normalizeSeed(seedInput.value);
        buildExpedition(val, state.difficulty);
      });
    }

    document.querySelectorAll(".diff-btn").forEach(btn => {
      btn.addEventListener("click", () => {
        playBrassClick(btn.dataset.diff === "hard" ? 460 : 620);
        buildExpedition(state.seed, btn.dataset.diff);
      });
    });

    document.querySelectorAll(".j-tab").forEach(btn => {
      btn.addEventListener("click", () => {
        playBrassClick(580);
        setJournalTab(btn.dataset.tab);
      });
    });

    document.getElementById("btn-reroll").addEventListener("click", () => buildExpedition(randomSeedCode(), state.difficulty));
    document.getElementById("btn-start").addEventListener("click", startGame);
    document.getElementById("btn-replay-seed").addEventListener("click", () => {
      document.getElementById("ending-overlay").classList.add("hidden");
      buildExpedition(state.seed, state.difficulty);
      state.started = true;
    });
    document.getElementById("btn-new-run").addEventListener("click", () => {
      document.getElementById("ending-overlay").classList.add("hidden");
      buildExpedition(randomSeedCode(), state.difficulty);
      state.started = true;
    });
    document.getElementById("btn-lamp").addEventListener("click", () => {
      if (isMenuPaused() || state.ended) return;
      state.lampOn = !state.lampOn && state.battery > 0;
      playTone(state.lampOn ? 520 : 280, 0.07, "square", 0.04);
      updateHud();
    });
    document.getElementById("btn-flare").addEventListener("click", throwFlare);
    document.getElementById("mini-flask").addEventListener("click", useFlask);
    document.getElementById("mini-charge").addEventListener("click", plantCharge);
    document.getElementById("btn-radio").addEventListener("click", () => toggleRadio());
    document.getElementById("btn-close-radio").addEventListener("click", () => toggleRadio(false));
    document.getElementById("btn-mute").addEventListener("click", toggleMute);
    document.getElementById("action-hint").addEventListener("click", () => { renderArchive(); toggleJournal(); });
    document.getElementById("btn-close-journal").addEventListener("click", () => toggleJournal(false));
    journalModal.addEventListener("click", (e) => { if (e.target === journalModal) toggleJournal(false); });

    const volSlider = document.getElementById("vol-slider");
    const volPct = document.getElementById("vol-pct");
    if (volSlider) {
      volSlider.value = String(Math.round(state.volume * 100));
      if (volPct) volPct.textContent = `${Math.round(state.volume * 100)}%`;
      volSlider.addEventListener("input", (e) => {
        state.volume = Math.max(0, Math.min(1, Number(e.target.value) / 100));
        if (volPct) volPct.textContent = `${Math.round(state.volume * 100)}%`;
        saveSettings();
        if (masterGain && !state.muted) rampParam(masterGain.gain, state.volume, 0.03);
      });
    }
    document.getElementById("btn-mute").textContent = state.muted ? "Muted" : "Audio";

    const btnFs = document.getElementById("btn-fullscreen");
    if (btnFs) btnFs.addEventListener("click", () => {
      if (!document.fullscreenElement) document.documentElement.requestFullscreen?.().catch(() => {});
      else document.exitFullscreen?.().catch(() => {});
    });

    renderArchive();
    buildExpedition(state.seed, state.difficulty);

    // Expose read-only test/debug hook for automated verification without polluting global namespace
    window.__MOM_DEBUG__ = {
      state,
      buildExpedition,
      enterSubterraneanSea,
      startGame,
      interact,
      toggleJournal,
      toggleRadio,
      setJournalTab,
      selectLogChoice,
      openLog,
      closeLog,
      updateRadioSignal,
    };

    let lastTs = performance.now();
    function loop(ts) {
      const dt = Math.min(0.05, (ts - lastTs) / 1000);
      lastTs = ts;
      update(dt);
      render();
      requestAnimationFrame(loop);
    }
    requestAnimationFrame(loop);
