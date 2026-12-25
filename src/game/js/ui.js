    const getCurrentZone = () => state.zones.find(z => state.playerX >= z.x0 && state.playerX < z.x1) || state.zones[0];

    function syncDifficultyButtons() {
      document.querySelectorAll(".diff-btn").forEach(btn => {
        btn.classList.toggle("active", btn.dataset.diff === state.difficulty);
      });
      const db = document.getElementById("diff-badge");
      if (db) {
        const d = getDifficulty();
        db.textContent = d.label.toUpperCase();
        db.classList.toggle("hard", state.difficulty === "hard");
      }
    }

    function renderJournalNotes() {
      const list = document.getElementById("journal-notes-list");
      const cnt = document.getElementById("notes-count");
      if (cnt) cnt.textContent = `(${state.journalNotes.length})`;
      if (!list) return;
      if (!state.journalNotes.length) {
        list.innerHTML = `<div class="notes-empty">No expedition notes or mural transcriptions recorded yet.</div>`;
        return;
      }
      list.innerHTML = "";
      for (const n of state.journalNotes) {
        const card = document.createElement("div");
        card.className = "note-entry" + (n.kind === "mural" ? " mural" : "");
        const head = document.createElement("div");
        head.className = "note-entry-head";
        const tSpan = document.createElement("span");
        tSpan.textContent = n.title;
        head.appendChild(tSpan);
        if (n.tag) {
          const tagSpan = document.createElement("span");
          tagSpan.textContent = n.tag;
          head.appendChild(tagSpan);
        }
        const body = document.createElement("div");
        body.className = "note-entry-body";
        body.textContent = n.text;
        card.appendChild(head);
        card.appendChild(body);
        list.appendChild(card);
      }
    }

    function renderJournalSeals() {
      const wrap = document.getElementById("journal-seals");
      if (!wrap) return;
      const romans = ["I", "II", "III"];
      wrap.innerHTML = "";
      for (let i = 0; i < 3; i++) {
        const g = state.knownGlyphs[i];
        const el = document.createElement("span");
        el.className = "seal-slot" + (g ? " known" : "");
        el.textContent = `${romans[i]}: ${g || "???"}`;
        wrap.appendChild(el);
      }
    }

    function setJournalTab(tab) {
      state.journalTab = tab;
      document.querySelectorAll(".j-tab").forEach(btn => {
        btn.classList.toggle("active", btn.dataset.tab === tab);
      });
      document.querySelectorAll(".j-pane").forEach(pane => {
        pane.classList.toggle("active", pane.id === `jpane-${tab}`);
      });
    }

    function updateHud() {
      const clamp = v => Math.max(0, Math.min(100, Math.round(v)));
      const h = clamp(state.heat), s = clamp(state.sanity), ins = clamp(state.insight), ec = clamp(state.echo);
      document.getElementById("bar-heat").style.width = h + "%";
      document.getElementById("bar-sanity").style.width = s + "%";
      document.getElementById("bar-echo").style.width = ec + "%";
      document.getElementById("row-echo").classList.toggle("hidden-quiet", ec < 5);
      document.body.classList.toggle("state-cold", h < 45);
      document.body.classList.toggle("state-madness", s < 45);

      document.getElementById("val-heat").textContent = h + "%";
      document.getElementById("val-sanity").textContent = s + "%";
      document.getElementById("val-morale").textContent = state.danforthPanicked ? "PANICKED" : (state.danforthMorale < 60 ? "SHAKEN" : "STEADY");
      document.getElementById("val-insight").textContent = ins + "%";
      document.getElementById("val-echo").textContent = ec + "%";

      const pips = document.querySelectorAll("#btn-flare .flare-pip");
      pips.forEach((p, idx) => p.classList.toggle("lit", idx < state.flares));

      const bat = `${Math.round(state.battery)}%`;
      document.getElementById("mini-battery").textContent = bat;

      const isCh2 = state.chapter === 2;
      const litBeacons = state.beacons.filter(b => b.lit).length;
      const objLabel = isCh2 ? "Beacons" : "Murals";
      const objVal = isCh2 ? `${litBeacons}/3` : `${state.muralsDecoded.size}/3`;
      const objValWide = isCh2 ? `${litBeacons} / 3` : `${state.muralsDecoded.size} / 3`;
      const miniLbl = document.getElementById("mini-obj-label");
      const jLbl = document.getElementById("j-obj-label");
      if (miniLbl) miniLbl.textContent = objLabel;
      if (jLbl) jLbl.textContent = objLabel;
      document.getElementById("mini-murals").textContent = objVal;

      document.getElementById("mini-pick").classList.toggle("has-item", state.hasPickaxe);
      document.getElementById("mini-flask").classList.toggle("has-item", state.flasks > 0);
      document.getElementById("mini-flask-n").textContent = state.flasks;
      document.getElementById("mini-charge").classList.toggle("has-item", state.charges > 0);
      document.getElementById("mini-charge-n").textContent = state.charges;

      document.getElementById("inv-flares").textContent = `${state.flares} / 5`;
      document.getElementById("inv-flasks").textContent = state.flasks;
      document.getElementById("inv-charges").textContent = state.charges;
      document.getElementById("inv-battery").textContent = bat;
      document.getElementById("inv-murals").textContent = objValWide;
      document.getElementById("inv-pick").textContent = state.hasPickaxe ? "Ice Pick" : "Fists";
      document.getElementById("slot-pick").classList.toggle("has-item", state.hasPickaxe);
      document.getElementById("inv-dash").textContent = state.dashCd <= 0 ? "READY" : `${state.dashCd.toFixed(1)}s`;
      document.getElementById("inv-kills").textContent = state.kills;
      renderJournalSeals();

      const z = getCurrentZone();
      if (z) document.getElementById("zone-name").textContent = z.label;
      const lb = document.getElementById("btn-lamp");
      lb.classList.toggle("active", state.lampOn && state.battery > 0);
      lb.textContent = state.lampOn && state.battery > 0 ? "Lamp [L]" : "Lamp Off [L]";

      const cb = document.getElementById("chase-banner");
      if (state.escapeActive && state.escapeMode === "seal") {
        const dist = Math.max(0, Math.round((state.playerX - 140) * 0.25));
        cb.textContent = `COLLAPSE IN PROGRESS · FLEE TO LAKE'S CAMP (${dist}M)`;
        cb.className = "visible danger";
      } else if (state.escapeActive && state.escapeMode === "open") {
        if (!state.gateOpened) {
          cb.textContent = `GATE UNSEALING · HOLD THE THRESHOLD (${Math.max(0, state.gateOpenTimer).toFixed(1)}S)`;
          cb.className = "visible danger";
        } else {
          cb.textContent = "THE FIVE-POINTED GATE IS OPEN · STEP BEYOND";
          cb.className = "visible open-ready";
        }
      } else if (state.hiddenFull) {
        cb.textContent = "HIDDEN IN SHADOW";
        cb.className = "visible stealth";
      } else if (state.hidden) {
        cb.textContent = "KILL HEADLAMP [L] TO HIDE";
        cb.className = "visible stealth";
      } else if (isCh2 && state.chapterTransitionTimer <= 0) {
        cb.textContent = `CHAPTER II · IGNITE ELDER BEACONS (${litBeacons} / 3)`;
        cb.className = "visible open-ready";
      } else {
        cb.className = "";
      }
    }

    const journalModal = document.getElementById("journal-modal");
    function toggleJournal(force) {
      if (!state.started || state.ended) return;
      const next = typeof force === "boolean" ? force : !state.journalOpen;
      if (next !== state.journalOpen) playPaperRustle();
      state.journalOpen = next;
      journalModal.classList.toggle("open", state.journalOpen);
      if (state.journalOpen) {
        toggleRadio(false);
        closeLog();
        renderJournalNotes();
        renderArchive();
        updateHud();
      }
    }

    const logPanel = document.getElementById("log-panel");
    const logTitle = document.getElementById("log-title");
    const logTag = document.getElementById("log-tag");
    const logText = document.getElementById("log-text");
    const logChoices = document.getElementById("log-choices");
    const logHint = document.getElementById("log-hint");
    let logChoicesList = [], onLogClose = null;

    function openLog(title, text, opts = {}) {
      if (!state.dialogueOpen) playPaperRustle();
      state.dialogueOpen = true;
      logTitle.textContent = title;
      logTag.textContent = opts.tag || "";
      logText.textContent = text;
      logChoicesList = opts.choices || [];
      onLogClose = opts.onClose || null;
      logChoices.innerHTML = "";
      if (logChoicesList.length) {
        logHint.style.display = "none";
        logChoicesList.forEach((c, idx) => {
          const b = document.createElement("button");
          b.className = "choice-btn" + (c.danger ? " danger" : "") + (c.subtle ? " subtle" : "");
          if (idx < 9) {
            const kSpan = document.createElement("span");
            kSpan.className = "choice-key";
            kSpan.textContent = `[${idx + 1}]`;
            b.appendChild(kSpan);
          }
          b.appendChild(document.createTextNode(c.label));
          b.addEventListener("click", (e) => {
            e.stopPropagation();
            playBrassClick(c.danger ? 420 : 620);
            c.action ? c.action() : closeLog();
          });
          logChoices.appendChild(b);
        });
      } else {
        logHint.style.display = "block";
      }
      logPanel.classList.add("open");
    }

    function closeLog() {
      if (!state.dialogueOpen) return;
      state.dialogueOpen = false;
      playPaperRustle();
      logPanel.classList.remove("open");
      const cb = onLogClose;
      onLogClose = null;
      if (cb) cb();
    }

    function selectLogChoice(index) {
      if (!state.dialogueOpen || !logChoicesList.length) return false;
      const c = logChoicesList[index];
      if (!c) return false;
      playBrassClick(c.danger ? 420 : 620);
      if (c.action) c.action();
      else closeLog();
      return true;
    }

    logPanel.addEventListener("click", (e) => {
      if (!e.target.closest(".choice-btn") && logChoicesList.length === 0) closeLog();
    });

    const radioModal = document.getElementById("radio-modal");
    const radioSlider = document.getElementById("radio-slider");
    const radioFreq = document.getElementById("radio-freq");
    const radioReadout = document.getElementById("radio-readout");
    const signalFill = document.getElementById("signal-fill");

    function updateRadioBandsUI() {
      const bs = document.getElementById("band-ship");
      const bl = document.getElementById("band-lake");
      const ba = document.getElementById("band-abyss");
      if (bs) {
        bs.textContent = state.radioUsed.ship ? `ARKHAM: ${state.radioFreqs.ship.toFixed(1)}` : "ARKHAM: SCAN";
        bs.className = state.radioUsed.ship ? "tuned" : "";
      }
      if (bl) {
        bl.textContent = state.radioUsed.lake ? `LAKE: ${state.radioFreqs.lake.toFixed(1)}` : "LAKE: SCAN";
        bl.className = state.radioUsed.lake ? "tuned" : "";
      }
      if (ba) {
        ba.textContent = state.radioUsed.abyss ? `ABYSS: ${state.radioFreqs.abyss.toFixed(1)}` : "ABYSS: SCAN";
        ba.className = state.radioUsed.abyss ? "danger tuned" : "danger";
      }
    }

    function updateRadioSignal() {
      const f = Number(radioSlider.value) / 10;
      radioFreq.textContent = f.toFixed(1) + " kHz";
      const dS = Math.abs(f - state.radioFreqs.ship);
      const dL = Math.abs(f - state.radioFreqs.lake);
      const dA = Math.abs(f - state.radioFreqs.abyss);
      const best = Math.min(dS, dL, dA);
      const str = Math.max(4, Math.round(100 - best * 22));
      signalFill.style.width = str + "%";
      signalFill.style.background = str > 80 ? "#dde3df" : (str > 45 ? "#b8843c" : "#c93326");

      if (dS <= 0.4) {
        radioReadout.style.color = "#dde3df";
        let extra = "";
        if (!state.radioUsed.ship && state.started && state.radioOpen) {
          state.radioUsed.ship = true;
          state.danforthPanicked = false;
          state.danforthMorale = Math.min(100, state.danforthMorale + 28);
          state.sanity = Math.min(100, state.sanity + 8);
          playTone(420, 0.28, "sine", 0.05, 520, false);
          extra = "\n\n[MORALE BOOST: Danforth steadied · +8 Sanity]";
          addJournalNote(
            "radio_ship",
            "note",
            `ARKHAM SHIP (${state.radioFreqs.ship.toFixed(1)} kHz)`,
            "Radio Lock",
            "\"Hold steady, Dyer. Crouch in darkened alcoves with lamps off when it sweeps. Use blasting charges on glacial barriers and fractured masonry.\""
          );
          updateHud();
        }
        radioReadout.textContent = `[ARKHAM SHIP · LOCKED]\n"Dyer, crouch [SHIFT] in dark alcoves with your lamp off [L] to let it pass. Blast ice walls & cracked masonry with charges [C]."${extra}`;
        if (staticGain && !state.muted) rampParam(staticGain.gain, 0.012, 0.05);
      } else if (dL <= 0.4) {
        radioReadout.style.color = "#b8c4c9";
        let intel = "";
        if (!state.radioUsed.lake && state.started && state.radioOpen) {
          state.radioUsed.lake = true;
          const sw = state.secretWalls[0];
          const swZone = sw ? state.zones.find(z => sw.x >= z.x0 && sw.x < z.x1) : null;
          const unknownIdx = state.knownGlyphs.findIndex(g => !g);
          let glyphLine = "";
          if (unknownIdx !== -1) {
            state.knownGlyphs[unknownIdx] = state.gateCode[unknownIdx];
            const rom = ["I", "II", "III"][unknownIdx];
            glyphLine = ` Star Seal ${rom} is [ ${state.gateCode[unknownIdx]} ].`;
          }
          const cacheLine = swZone ? ` Cracked masonry cache lies in ${swZone.label}.` : "";
          intel = `\n\n[INTEL DECODED:${cacheLine}${glyphLine}]`;
          playTone(540, 0.3, "triangle", 0.05, 680, false);
          addJournalNote(
            "radio_lake",
            "mural",
            `LAKE'S RELAY (${state.radioFreqs.lake.toFixed(1)} kHz)`,
            "Intel",
            `Lake's last frequency intercepted.${cacheLine}${glyphLine}`
          );
          updateHud();
        } else if (state.radioUsed.lake) {
          const sw = state.secretWalls[0];
          const swZone = sw ? state.zones.find(z => sw.x >= z.x0 && sw.x < z.x1) : null;
          intel = swZone ? `\n\n[LOGGED: Cracked masonry cache in ${swZone.label}]` : "\n\n[LOGGED IN FIELD JOURNAL]";
        }
        radioReadout.textContent = `[LAKE'S LAST LOG · LOCKED]\n"...use the Ice Pick [X / Click] to sever tendrils! Decode murals before aligning the Five-Pointed Star Lock."${intel}`;
        if (staticGain && !state.muted) rampParam(staticGain.gain, 0.02, 0.05);
      } else if (dA <= 0.4) {
        radioReadout.style.color = "#f26855";
        const distM = Math.max(1, Math.round(Math.abs(state.shoggothX - state.playerX) * 0.25));
        const dirLbl = state.shoggothX >= state.playerX ? "EAST (AHEAD)" : "WEST (BEHIND)";
        radioReadout.textContent = `[SUBTERRANEAN · TEKELI-LI]\n"...the piping is inside the stone... IT HEARS YOU..."\n\n[SONAR ECHO: SHOGGOTH ~${distM}M ${dirLbl} · +ECHO]`;
        if (staticGain && !state.muted) rampParam(staticGain.gain, 0.048, 0.05);
        if (state.started && state.radioOpen && state.sonarPingTimer <= 0.2) {
          state.radioUsed.abyss = true;
          state.sonarPingTimer = 5.0;
          state.shoggothFlash = Math.max(state.shoggothFlash, 3.0);
          emitEcho(state.playerX, 10, 80);
          playSonarPing(state.shoggothX);
          playTekeliLi("mimic", 0.85, state.shoggothX);
        }
      } else {
        radioReadout.style.color = "#566873";
        radioReadout.textContent = `[STATIC] Watch the signal bar to lock onto Arkham, Lake, or subterranean frequencies...`;
        if (staticGain && !state.muted) rampParam(staticGain.gain, 0.038, 0.05);
      }
      updateRadioBandsUI();
    }

    function toggleRadio(force) {
      if (!state.started || state.ended) return;
      const next = typeof force === "boolean" ? force : !state.radioOpen;
      if (next !== state.radioOpen) playBrassClick(next ? 520 : 390);
      state.radioOpen = next;
      radioModal.classList.toggle("open", state.radioOpen);
      if (state.radioOpen) {
        toggleJournal(false);
        closeLog();
        updateRadioSignal();
      } else if (staticGain) {
        rampParam(staticGain.gain, 0, 0.04);
      }
    }
    radioSlider.addEventListener("input", updateRadioSignal);

    function interact(h) {
      if (!h || isMenuPaused() || state.ended) return;
      if (h.id === "stove") {
        state.heat = 100; state.battery = Math.min(100, state.battery + 40);
        state.danforthMorale = 100; state.danforthPanicked = false;
        playTone(220, 0.35, "sine", 0.06, 300);
        floatText(state.playerX, GROUND_Y - 86, "+HEAT · +BAT", "#b8843c");
        updateHud();
        openLog("LAKE'S CAMP · STOVE", "Warm kerosene heat restores core temperature and tops up your headlamp battery.\n\nDanforth checks the climbing rope: \"Keep flares ready—and kill your lamp in dark alcoves if it finds us.\"", { tag: "Heat 100% · Battery +40%" });
        return;
      }
      if (h.kind === "flask") {
        if (state.crateLooted.has(h.id)) return;
        state.crateLooted.add(h.id); state.flasks++;
        playFlaskUse(); spawnBurst(h.x, GROUND_Y - 14, "#f2b85c", 10, 65);
        floatText(h.x, GROUND_Y - 82, "+1 KEROSENE FLASK [Q]", "#f2b85c");
        updateHud(); return;
      }
      if (h.kind === "charge") {
        if (state.crateLooted.has(h.id)) return;
        state.crateLooted.add(h.id); state.charges++;
        playTone(460, 0.2, "triangle", 0.06); spawnBurst(h.x, GROUND_Y - 14, "#f26855", 10, 65);
        floatText(h.x, GROUND_Y - 82, "+1 BLASTING CHARGE [C]", "#ff8a73");
        updateHud(); return;
      }
      if (h.id.startsWith("crate")) {
        if (state.crateLooted.has(h.id)) { openLog(h.label, "Already emptied."); return; }
        state.crateLooted.add(h.id);
        state.flares = Math.min(5, state.flares + 1);
        state.battery = Math.min(100, state.battery + 30);
        let bonus = "+1 FLARE";
        if (h.id === "crate_ridge") { state.flasks++; bonus = "+1 FLARE · +1 FLASK [Q]"; }
        else if (h.id === "crate_anom" || h.id === "crate_sea") { state.charges++; bonus = "+1 FLARE · +1 CHARGE [C]"; }
        playTone(460, 0.22, "triangle", 0.06);
        spawnBurst(h.x, GROUND_Y - 14, "#c93326", 9, 60);
        floatText(h.x, GROUND_Y - 82, bonus, "#f26855");
        updateHud();
        if (h.id === "crate_sea") {
          openLog("MISKATONIC DROP KIT", "Waterproof tin sealed against the warm subterranean spray—dry crimson flares and an intact blasting charge.", { tag: bonus });
        } else if (state.logsRead < LAKE_LOGS.length) {
          const idx = state.logsRead++;
          const note = LAKE_LOGS[idx];
          addJournalNote(`lake_log_${idx}`, "note", `RECOVERED FIELD NOTE (${idx + 1}/4)`, "Lake", note);
          openLog("RECOVERED FIELD NOTE", note, { tag: bonus });
        }
        return;
      }
      if (h.id === "sled") {
        if (state.hasPickaxe) { openLog("WRECKED SLED", "Splintered ash runners half-buried in hard snow."); return; }
        state.hasPickaxe = true; state.charges++;
        playHit(); spawnBurst(h.x, GROUND_Y - 18, "#dde3df", 12, 70);
        floatText(h.x, GROUND_Y - 82, "ICE PICK · +1 CHARGE", "#dde3df");
        updateHud();
        openLog("WRECKED SLED · ICE PICK & DYNAMITE", "Recovered Lake's tempered steel ice pick and a bundled blasting charge.\n\nPress [X] or Click to swing the pick. Press [C] to plant a blasting charge to shatter glacial walls or blast back the Shoggoth.", { tag: "Weapon + Charge" });
        return;
      }
      if (h.id === "specimen") {
        if (state.hasSpecimenNotes) { openLog("ELDER SPECIMEN", "Already cataloged in your Field Journal."); return; }
        openLog("THAWED ELDER SPECIMEN", "Six-foot radial organism with five ridged wings. Studying its nerves reveals the gate's locking symmetry.", {
          choices: [
            {
              label: "Catalog Anatomy (+25 Insight, -8 San)",
              danger: true,
              action: () => {
                state.hasSpecimenNotes = true;
                state.insight = Math.min(100, state.insight + 25);
                state.sanity = Math.max(0, state.sanity - 8);
                playTone(170, 0.5, "sawtooth", 0.06, 95);
                addJournalNote("specimen_notes", "mural", "ELDER THING ANATOMY", "+25 Insight", "Five-fold radial symmetry—tough leathery barrel torso, prismatic cilia, and star-headed sensory stalks. Its nervous geometry mirrors the five-pointed gate.");
                updateHud();
                closeLog();
                floatText(h.x, GROUND_Y - 82, "+25 INS", "#dde3df");
              },
            },
            { label: "Leave it covered", subtle: true, action: () => closeLog() },
          ],
        });
        return;
      }
      if (h.kind === "mural") {
        const roman = ["I", "II", "III"][h.muralIdx] || "I";
        if (state.muralsDecoded.has(h.id)) {
          openLog(h.label, h.lore.text + `\n\n[DECODED · SEAL ${roman}: ${h.glyph}]`);
          return;
        }
        if (!state.hasPickaxe) {
          openLog(h.label, "Frozen behind thick frost. Recover the Ice Pick from the wrecked sled first.");
          return;
        }
        state.muralsDecoded.add(h.id);
        state.knownGlyphs[h.muralIdx] = h.glyph;
        state.insight = Math.min(100, state.insight + 28);
        state.sanity = Math.max(0, state.sanity - 10);
        playHit(); spawnBurst(h.x, 155, "#dde3df", 14, 90); emitEcho(h.x, 18, 140); state.shake = 0.4;
        floatText(h.x, 118, `SEAL ${roman}: ${h.glyph}`, "#9ce6ee");
        addJournalNote(h.id, "mural", h.label, `Seal ${roman}: ${h.glyph}`, h.lore.text);
        updateHud();
        openLog(h.label, h.lore.text + `\n\nCarved beneath the relief is Star Seal ${roman}: [ ${h.glyph} ]`, { tag: `Mural ${state.muralsDecoded.size}/3 · Seal ${roman}: ${h.glyph}` });
        return;
      }
      if (h.id === "gate") {
        if (state.escapeActive) return;
        if (state.muralsDecoded.size < 2 && !state.hasSpecimenNotes) {
          openLog("FIVE-POINTED GATE", "Decode at least 2 murals (or catalog the Elder Specimen + 1 mural) to understand the star lock.");
          return;
        }
        const openGateDecision = () => {
          openLog("FIVE-POINTED GATE", "The basalt star-wheels grind into alignment. Piping surges up from the abyss behind you:", {
            tag: "Final Decision",
            choices: [
              { label: "Seal the Gate & Flee to Camp (Escape Chase)", action: () => { closeLog(); startClimax("seal"); } },
              { label: "Unseal the Gate & Descend (Chapter II)", danger: true, action: () => { closeLog(); startClimax("open"); } },
              { label: "Step Back", subtle: true, action: () => closeLog() },
            ],
          });
        };
        if (!state.gateUnlocked) {
          const openGateDial = () => {
            const seqHint = [0, 1, 2].map(i => `${["I", "II", "III"][i]}:${state.knownGlyphs[i] || "???"}`).join("  ·  ");
            const entered = state.gateInput.length ? state.gateInput.join(" → ") : "none";
            openLog("FIVE-POINTED GATE · STAR LOCK", `Align the three Elder glyphs in order to release the basalt seal.\n\nDecoded clues:  ${seqHint}\nCurrent input:  ${entered}`, {
              tag: `Step ${state.gateInput.length + 1} / 3`,
              choices: [
                ...SEAL_GLYPHS.map(g => ({
                  label: g,
                  action: () => {
                    state.gateInput.push(g);
                    playStoneThud(); playTone(260 + state.gateInput.length * 70, 0.14, "triangle", 0.05);
                    if (state.gateInput.length < 3) { openGateDial(); return; }
                    const ok = state.gateCode.every((c, i) => c === state.gateInput[i]);
                    if (ok) {
                      state.gateUnlocked = true;
                      playTone(440, 0.35, "sine", 0.07, 660);
                      floatText(state.gateX, GROUND_Y - 108, "SEAL ALIGNED", "#9ce6ee");
                      openGateDecision();
                    } else {
                      state.gateInput = [];
                      emitEcho(state.gateX, 16, 150);
                      playTone(115, 0.35, "sawtooth", 0.06, 75);
                      showToast("Wrong glyph order — the lock echoes into the dark!", 2.8);
                      openGateDial();
                    }
                  },
                })),
                { label: "Force Seal (+25 Echo)", danger: true, action: () => { emitEcho(state.gateX, 25, 180); state.gateUnlocked = true; openGateDecision(); } },
                { label: "Step Back", subtle: true, action: () => { state.gateInput = []; closeLog(); } },
              ],
            });
          };
          openGateDial();
          return;
        }
        openGateDecision();
        return;
      }
      if (h.kind === "beacon") {
        const b = state.beacons[h.beaconIdx];
        if (!b || b.lit) return;
        b.lit = true;
        state.hitStop = 0.04;
        state.insight = Math.min(100, state.insight + 15);
        state.sanity = Math.min(100, state.sanity + 10);
        state.shoggothStun = Math.max(state.shoggothStun, 3.8);
        playTone(320, 0.45, "sine", 0.08, 640, true);
        spawnBurst(b.x, GROUND_Y - 58, "#7cf2ee", 24, 130);
        const litCount = state.beacons.filter(x => x.lit).length;
        floatText(b.x, GROUND_Y - 96, `BEACON ${litCount}/3 LIT`, "#9ce6ee");
        if (litCount >= 3) {
          if (state.insight >= 95) {
            openLog("ABYSSAL PIER · ALL BEACONS LIT", "Cyan fire drives the Shoggoth beneath the black tide. With full expedition insight, the distant western mirage resolves into a range higher than Everest.", {
              tag: "Full Insight Unlocked",
              choices: [
                {
                  label: "Hold the Beacons & Stand Watch (Light on the Abyss)",
                  action: () => {
                    closeLog();
                    triggerEnding("sea_true", "LIGHT ON THE ABYSS", `All three ancient Elder Beacons flare across the subterranean sea, burning back the surging Shoggoth beneath a canopy of cyan light. You and Danforth stand at the rim of a hidden world. Seed ${state.seed} — ${state.kills} severed, ${Math.round(state.insight)}% Insight.`);
                  },
                },
                {
                  label: "Chart the Western Mirage Beyond the Rim (Beyond the Mountains)",
                  danger: true,
                  action: () => {
                    closeLog();
                    triggerEnding("insight", "BEYOND THE MOUNTAINS", `Your decoded tablets and anatomical sketches unlock the Elder star-charts. Across the glowing sea rises a forbidden western range no human eye was meant to map. Seed ${state.seed} — ${state.kills} severed, ${Math.round(state.insight)}% Insight.`);
                  },
                },
              ],
            });
          } else {
            triggerEnding("sea_true", "LIGHT ON THE ABYSS", `All three ancient Elder Beacons flare across the subterranean sea, burning back the surging Shoggoth beneath a canopy of cyan light. You and Danforth stand at the rim of a hidden world. Seed ${state.seed} — ${state.kills} severed, ${Math.round(state.insight)}% Insight.`);
          }
        } else {
          state.shoggothFlash = 2.6;
          playTekeliLi("swarm", 0.9, state.shoggothX);
          danforthSay(`${3 - litCount} beacon${3 - litCount === 1 ? "" : "s"} left—it's surging faster!`, 2.8);
        }
        updateHud();
      }
    }

    function renderArchive() {
      const a = loadArchive();
      const eEl = document.getElementById("arch-endings");
      const cEl = document.getElementById("arch-cleared");
      const kEl = document.getElementById("arch-kills");
      const bEl = document.getElementById("arch-best");
      if (eEl) eEl.textContent = `${a.endings.length} / ${ENDINGS_TOTAL}`;
      if (cEl) cEl.textContent = a.cleared;
      if (kEl) kEl.textContent = a.kills;
      if (bEl) bEl.textContent = a.bestSec ? `${Math.round(a.bestSec)}s` : "—";
    }

    function recordEnding(kind) {
      const a = loadArchive();
      if (!a.endings.includes(kind)) a.endings.push(kind);
      a.kills = (a.kills || 0) + state.kills;
      if (kind === "escape" || kind === "sea_true" || kind === "insight") {
        a.cleared = (a.cleared || 0) + 1;
        const elapsed = Math.max(1, (performance.now() - state.runStartTime) / 1000);
        if (!a.bestSec || elapsed < a.bestSec) a.bestSec = elapsed;
      }
      try { localStorage.setItem(ARCHIVE_KEY, JSON.stringify(a)); } catch (e) {}
      renderArchive();
    }

    function triggerEnding(kind, title, text) {
      state.ended = true;
      state.escapeActive = false;
      state.chapterTransitionTimer = 0;
      const cc = document.getElementById("chapter-card");
      if (cc) cc.classList.remove("visible");
      toggleRadio(false);
      toggleJournal(false);
      closeLog();
      recordEnding(kind);
      const cb = document.getElementById("chase-banner"); if (cb) cb.className = "";
      const ds = document.getElementById("danforth-sub"); if (ds) ds.className = "";
      const stampEl = document.getElementById("end-stamp");
      if (stampEl) {
        const map = {
          escape: ["SURVIVED", "ok"],
          sea_true: ["WORLD UNSEALED", "ok"],
          insight: ["RECORDED", "ok"],
          cold: ["LOST · EXPOSURE", ""],
          madness: ["LOST · PSYCHOSIS", ""],
        };
        const [lbl, cls] = map[kind] || ["FILED", ""];
        stampEl.textContent = lbl;
        stampEl.className = cls;
      }
      const dLabel = getDifficulty().label.toUpperCase();
      document.getElementById("end-eyebrow").textContent = `DISPATCH · LOG ${state.seed} · ${dLabel} · SEVERED ${state.kills} · INSIGHT ${Math.round(state.insight)}%`;
      document.getElementById("end-title").textContent = title;
      document.getElementById("end-text").textContent = text;
      document.getElementById("ending-overlay").classList.remove("hidden");
    }
