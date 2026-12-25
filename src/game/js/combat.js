    function spawnBurst(x, y, color, count = 10, speed = 80) {
      for (let i = 0; i < count; i++) {
        const a = Math.random() * Math.PI * 2, sp = 18 + Math.random() * speed;
        state.particles.push({ x, y, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp - 26, life: 0.35 + Math.random() * 0.35, size: Math.random() < 0.5 ? 1 : 2, color });
      }
    }

    function floatText(x, y, text, color = "#dde3df") {
      let fy = y;
      for (let attempt = 0; attempt < 4; attempt++) {
        if (!state.floatTexts.some(f => Math.abs(f.x - x) < 54 && Math.abs(f.y - fy) < 12)) break;
        fy -= 12;
      }
      state.floatTexts.push({ x, y: fy, vy: -15, text, color, life: 1.05 });
    }

    function showToast(msg, dur = 3.2) {
      const el = document.getElementById("toast");
      el.textContent = msg;
      el.classList.add("visible");
      state.toastTimer = dur;
    }

    function danforthSay(msg, dur = 2.8) {
      state.danforthCallout = msg;
      state.danforthCalloutTimer = dur;
      const el = document.getElementById("danforth-sub");
      if (el) {
        const line = el.querySelector(".sub-line");
        if (line) line.textContent = `"${msg}"`;
        el.className = "visible" + (state.danforthPanicked ? " panic" : "");
      }
    }

    function emitEcho(x, amount, maxR = 90) {
      state.echo = Math.min(100, state.echo + amount);
      state.ripples.push({ x, y: GROUND_Y - 4, r: 4, maxR, alpha: 0.9 });
      if (state.echo >= 78 && (state.chapter === 2 || state.playerX > state.ruinsStartX - 120)) {
        state.shoggothFlash = 2.0;
        playTekeliLi(state.echo >= 90 ? "swarm" : "mimic", 1.1);
      }
    }

    function takeDamage(hLoss, sLoss, msg) {
      if (state.invuln > 0 || state.ended || state.chapterTransitionTimer > 0) return;
      const dmgMul = getDifficulty().damageMul;
      state.invuln = 0.95; state.hurtTimer = 0.38; state.shake = Math.max(state.shake, 0.75); state.hitFlash = 0.5;
      state.heat = Math.max(0, state.heat - hLoss * dmgMul);
      state.sanity = Math.max(0, state.sanity - sLoss * dmgMul);
      state.danforthMorale = Math.max(0, state.danforthMorale - 12 * dmgMul);
      playDamage(); floatText(state.playerX, GROUND_Y - 86, msg, "#f26855"); updateHud();
      if (state.heat <= 0) triggerEnding("cold", "FROZEN IN SILENCE", "The polar gale drains the last warmth from your limbs before you can reach the stove.");
      else if (state.sanity <= 0) triggerEnding("madness", "THE FINAL WHISPER", "The piping consumes your mind. You lower your headlamp and walk calmly toward the crimson eyes.");
    }

    function triggerDash() {
      if (!state.started || state.ended || isMenuPaused() || state.dashCd > 0) return;
      state.dashDir = state.playerDir; state.dashTimer = 0.2; state.dashCd = 1.1; state.invuln = Math.max(state.invuln, 0.26);
      state.heat = Math.max(0, state.heat - 2); playDash(); spawnBurst(state.playerX, GROUND_Y - 8, "#dde3df", 8, 65); emitEcho(state.playerX, 5, 65); updateHud();
    }

    function swingPick() {
      if (!state.started || state.ended || isMenuPaused() || state.swingCd > 0) return;
      state.swingTimer = 0.2; state.swingCd = 0.34; playSwing();
      const hitX = state.playerX + state.playerDir * 28;
      spawnBurst(hitX, GROUND_Y - 34, "#dff2f7", 5, 82);
      let hit = false;
      for (let i = state.iceWalls.length - 1; i >= 0; i--) {
        const w = state.iceWalls[i];
        if (Math.abs(w.x - hitX) < 38) {
          w.hp -= state.hasPickaxe ? 1 : 0.35; w.hitTimer = 0.2; hit = true;
          spawnBurst(w.x, GROUND_Y - 36, "#a8dce8", 12, 95); playHit();
          if (w.hp <= 0) {
            state.iceWalls.splice(i, 1);
            spawnBurst(w.x, GROUND_Y - 36, "#dff4fa", 22, 140);
            floatText(w.x, GROUND_Y - 58, "ICE SHATTERED", "#c9eef7");
          } else {
            floatText(w.x, GROUND_Y - 52, state.charges > 0 ? "CRACK ([C] BLAST)" : "CRACK", "#a8dce8");
          }
        }
      }
      for (let i = state.tendrils.length - 1; i >= 0; i--) {
        const t = state.tendrils[i];
        if (Math.abs(t.x - hitX) < 36) {
          t.hp -= state.hasPickaxe ? 2 : 1; t.hitTimer = 0.16; hit = true;
          spawnBurst(t.x, GROUND_Y - 26, "#c93326", 10, 90); playHit();
          if (t.hp <= 0) {
            state.tendrils.splice(i, 1); state.kills++; state.echo = Math.max(0, state.echo - 6);
            floatText(t.x, GROUND_Y - 46, "SEVERED", "#dde3df");
          } else floatText(t.x, GROUND_Y - 42, "CRACK", "#b8c4c9");
        }
      }
      for (let i = state.icicles.length - 1; i >= 0; i--) {
        const ic = state.icicles[i];
        if (ic.falling && Math.abs(ic.x - hitX) < 34 && ic.y > GROUND_Y - 78) {
          spawnBurst(ic.x, ic.y, "#dde3df", 10, 95); playHit(); floatText(ic.x, ic.y - 8, "SHATTER", "#dde3df"); state.icicles.splice(i, 1); hit = true;
        }
      }
      if (Math.abs(state.shoggothX - hitX) < 46 && state.shoggothStun <= 0) {
        const pushDir = state.shoggothX >= state.playerX ? 1 : -1;
        state.shoggothX = Math.max(48, Math.min(state.worldW - 48, state.shoggothX + pushDir * 42));
        state.shoggothFlash = 2.0; state.shake = 0.5; playHit();
        spawnBurst(state.shoggothX - 10, GROUND_Y - 30, "#c93326", 12, 100);
        floatText(state.shoggothX, GROUND_Y - 88, "REPELLED", "#f26855"); hit = true;
      }
      if (state.elderThing && Math.abs(state.elderThing.x - hitX) < 44 && state.elderThing.retreat <= 0) {
        const pushDir = state.elderThing.x >= state.playerX ? 1 : -1;
        state.elderThing.retreat = 3.2;
        state.elderThing.dir = pushDir;
        playElderHum(state.elderThing.x);
        spawnBurst(state.elderThing.x, GROUND_Y - 40, "#7ce2e8", 12, 95);
        floatText(state.elderThing.x, GROUND_Y - 96, "DRIVEN BACK", "#9ce6ee"); hit = true;
      }
      if (hit) { state.hitStop = 0.038; spawnBurst(hitX, GROUND_Y - 32, "#f4fbff", 9, 130); state.shake = Math.max(state.shake, 0.36); emitEcho(hitX, 7, 85); updateHud(); }
    }

    function throwFlare() {
      if (!state.started || state.ended || isMenuPaused()) return;
      if (state.flares <= 0) { showToast("No flares left!", 2.2); return; }
      state.flares--;
      state.throwTimer = 0.30;
      state.thrownFlares.push({ x: state.playerX + state.playerDir * 8, y: GROUND_Y - 40, vx: state.playerDir * 195, vy: -108, timer: 8.5, stuck: false });
      state.shake = Math.max(state.shake, 0.35); playTone(620, 0.24, "sawtooth", 0.08, 190, true);
      emitEcho(state.playerX, 12, 130); spawnBurst(state.playerX + state.playerDir * 10, GROUND_Y - 40, "#c93326", 10, 75); updateHud();
    }

    function useFlask() {
      if (!state.started || state.ended || isMenuPaused()) return;
      if (state.flasks <= 0) { showToast("No kerosene flasks left!", 2.0); return; }
      state.flasks--;
      state.heat = Math.min(100, state.heat + 45);
      state.battery = Math.min(100, state.battery + 50);
      playFlaskUse();
      spawnBurst(state.playerX, GROUND_Y - 36, "#f2b85c", 14, 72);
      floatText(state.playerX, GROUND_Y - 86, "+45 HEAT · +50% BAT", "#f2b85c");
      updateHud();
    }

    function plantCharge() {
      if (!state.started || state.ended || isMenuPaused()) return;
      if (state.charges <= 0) { showToast("No blasting charges left!", 2.0); return; }
      state.charges--;
      const cx = state.playerX + state.playerDir * 14;
      state.plantedCharges.push({ x: cx, y: GROUND_Y - 2, timer: 1.45, maxTimer: 1.45 });
      playTone(440, 0.12, "square", 0.05, 620, false);
      floatText(cx, GROUND_Y - 34, "FUSE LIT — CLEAR OUT!", "#ff9868");
      updateHud();
    }

    function detonateCharge(x, y) {
      playExplosion();
      state.hitStop = 0.055;
      state.shake = Math.max(state.shake, 1.45);
      state.blastWaves.push({ x, y: y - 16, r: 8, maxR: 135, alpha: 1.0 });
      spawnBurst(x, y - 14, "#ff9a52", 28, 180);
      spawnBurst(x, y - 18, "#ffe7b3", 16, 140);
      emitEcho(x, 32, 220);

      for (let i = state.iceWalls.length - 1; i >= 0; i--) {
        if (Math.abs(state.iceWalls[i].x - x) < 105) {
          spawnBurst(state.iceWalls[i].x, GROUND_Y - 36, "#cceef8", 28, 175);
          floatText(state.iceWalls[i].x, GROUND_Y - 82, "BREACHED!", "#c9eef7");
          state.iceWalls.splice(i, 1);
        }
      }
      for (const sw of state.secretWalls) {
        if (sw.cracked && Math.abs(sw.x - x) < 110) {
          sw.cracked = false; sw.looted = true;
          state.flares = Math.min(5, state.flares + 1);
          state.flasks++;
          state.insight = Math.min(100, state.insight + 15);
          spawnBurst(sw.x, GROUND_Y - 34, "#f2b85c", 24, 150);
          floatText(sw.x, GROUND_Y - 92, "SECRET CACHE! +FLARE +FLASK", "#f2b85c");
          const cacheBody = "Behind the fractured basalt slab lies a sealed bronze canister from an earlier age—along with a dry flare, kerosene flask, and star-etched wax tablets.\n\n(+1 Flare · +1 Flask [Q] · +15 Insight)";
          addJournalNote("secret_cache", "note", "SECRET MASONRY CACHE", "+15 Insight", cacheBody);
          openLog("SECRET MASONRY CACHE", cacheBody, { tag: "Hidden Chamber" });
        }
      }
      for (let i = state.tendrils.length - 1; i >= 0; i--) {
        if (Math.abs(state.tendrils[i].x - x) < 125) {
          spawnBurst(state.tendrils[i].x, GROUND_Y - 22, "#c93326", 14, 120);
          state.tendrils.splice(i, 1); state.kills++;
        }
      }
      if (Math.abs(state.shoggothX - x) < 155) {
        const pushDir = state.shoggothX >= x ? 1 : -1;
        state.shoggothX = Math.max(48, Math.min(state.worldW - 48, state.shoggothX + pushDir * 150));
        state.shoggothStun = 6.5; state.shoggothFlash = 3.5;
        playTekeliLi("swarm", 1.1);
        floatText(state.shoggothX, GROUND_Y - 90, "BLAST STUNNED!", "#ff8c66");
      }
      if (Math.abs(state.playerX - x) < 28) takeDamage(18, 6, "BLAST!");
      updateHud();
    }

    function steadyDanforth() {
      if (!state.danforthPanicked) return false;
      state.danforthPanicked = false;
      state.danforthMorale = 92;
      state.sanity = Math.min(100, state.sanity + 8);
      playTone(340, 0.22, "sine", 0.05, 420, false);
      danforthSay("Right... I'm with you, Professor.", 2.6);
      floatText(state.danforthX, GROUND_Y - 82, "STEADIED · +8 SAN", "#d8e6dc");
      updateHud();
      return true;
    }
