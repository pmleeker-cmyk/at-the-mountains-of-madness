    function update(dt) {
      state.time += dt;
      if (state.hitStop > 0) {
        state.hitStop = Math.max(0, state.hitStop - dt);
        state.shake = Math.max(0, state.shake - dt * 0.8);
        return;
      }

      state.shake = Math.max(0, state.shake - dt * 2.0);
      state.hitFlash = Math.max(0, state.hitFlash - dt * 2.2);
      state.sonarPingTimer = Math.max(0, state.sonarPingTimer - dt);
      if (state.toastTimer > 0) {
        state.toastTimer -= dt;
        if (state.toastTimer <= 0) document.getElementById("toast").classList.remove("visible");
      }

      if (state.chapterTransitionTimer > 0) {
        state.chapterTransitionTimer = Math.max(0, state.chapterTransitionTimer - dt);
        if (state.chapterTransitionTimer <= 0) {
          const cc = document.getElementById("chapter-card");
          if (cc) cc.classList.remove("visible");
          updateHud();
        }
      }

      for (const s of state.snow) {
        s.x += s.vx * dt;
        s.y += s.vy * dt;
        if (s.y > GROUND_Y) { s.y = -2; s.x = Math.random() * state.worldW; }
        if (s.x < 0) s.x = state.worldW;
      }
      for (let i = state.particles.length - 1; i >= 0; i--) { const p = state.particles[i]; p.x += p.vx * dt; p.y += p.vy * dt; p.vy += 180 * dt; p.life -= dt; if (p.life <= 0) state.particles.splice(i, 1); }
      for (let i = state.floatTexts.length - 1; i >= 0; i--) { const f = state.floatTexts[i]; f.y += f.vy * dt; f.life -= dt; if (f.life <= 0) state.floatTexts.splice(i, 1); }
      for (let i = state.ripples.length - 1; i >= 0; i--) { const r = state.ripples[i]; r.r += 95 * dt; r.alpha -= 0.78 * dt; if (r.alpha <= 0 || r.r > r.maxR) state.ripples.splice(i, 1); }
      for (let i = state.blastWaves.length - 1; i >= 0; i--) { const bw = state.blastWaves[i]; bw.r += 340 * dt; bw.alpha -= 2.4 * dt; if (bw.alpha <= 0 || bw.r > bw.maxR) state.blastWaves.splice(i, 1); }
      for (let i = state.footprints.length - 1; i >= 0; i--) { state.footprints[i].life -= dt; if (state.footprints[i].life <= 0) state.footprints.splice(i, 1); }
      for (let i = state.breathPuffs.length - 1; i >= 0; i--) { const b = state.breathPuffs[i]; b.x += b.vx * dt; b.y += b.vy * dt; b.r += 3 * dt; b.alpha -= 0.65 * dt; if (b.alpha <= 0) state.breathPuffs.splice(i, 1); }

      // Live animated Lake's Camp backdrop behind the title screen
      if (!state.started) {
        state.cameraX = 12 + Math.sin(state.time * 0.24) * 12;
        if (Math.random() < dt * 2.2) {
          state.breathPuffs.push({ x: state.playerX + 5, y: GROUND_Y - 40, r: 1.5, vx: -6, vy: -8, alpha: 0.45 });
        }
        return;
      }
      if (state.ended) return;

      if (state.danforthCalloutTimer > 0) {
        state.danforthCalloutTimer = Math.max(0, state.danforthCalloutTimer - dt);
        const ds = document.getElementById("danforth-sub");
        if (ds) {
          if (state.danforthCalloutTimer <= 0 || isMenuPaused() || state.ended) ds.classList.remove("visible");
          else ds.className = "visible" + (state.danforthPanicked ? " panic" : "");
        }
      }

      // Pause all survival timers, threats, and movement while reading menus/logs/radio or transitioning chapters
      if (isMenuPaused()) {
        if (masterFilter && audioCtx) rampParam(masterFilter.frequency, 900, 0.12);
        return;
      }

      state.invuln = Math.max(0, state.invuln - dt);
      state.dashCd = Math.max(0, state.dashCd - dt);
      state.swingCd = Math.max(0, state.swingCd - dt);
      state.swingTimer = Math.max(0, state.swingTimer - dt);
      state.throwTimer = Math.max(0, state.throwTimer - dt);
      state.hurtTimer = Math.max(0, state.hurtTimer - dt);
      state.shoggothFlash = Math.max(0, state.shoggothFlash - dt * 0.6);
      state.shoggothStun = Math.max(0, state.shoggothStun - dt);
      state.pipingPulse = Math.max(0, state.pipingPulse - dt * 0.9);
      state.unseenCd = Math.max(0, state.unseenCd - dt);
      state.danforthCalloutCd = Math.max(0, state.danforthCalloutCd - dt);

      const diff = getDifficulty();
      const curZone = getCurrentZone();
      const inRuins = curZone && curZone.indoor;
      const isSea = curZone && curZone.type === "sea";

      if (!isSea && Math.random() < dt * (inRuins ? 1.5 : 2.8)) {
        state.breathPuffs.push({ x: state.playerX + state.playerDir * 5, y: GROUND_Y - 40, r: 1.5, vx: state.playerDir * 8 - (inRuins ? 0 : 12), vy: -8, alpha: 0.55 });
      }

      const prevX = state.playerX;
      state.sneaking = !!keys["shift"];
      if (state.dashTimer > 0) {
        state.dashTimer -= dt;
        state.playerX = Math.max(24, Math.min(state.worldW - 24, state.playerX + state.dashDir * 240 * dt));
      } else {
        let move = 0;
        if (keys["a"] || keys["arrowleft"]) move -= 1;
        if (keys["d"] || keys["arrowright"]) move += 1;
        if (move !== 0) {
          const speed = state.sneaking ? 54 : (state.escapeActive ? 118 : 108);
          state.playerX = Math.max(24, Math.min(state.worldW - 24, state.playerX + move * speed * dt));
          state.playerDir = move;
          state.walkCycle += dt * (state.sneaking ? 5 : 9.5);
          state.stepTimer -= dt;
          if (state.stepTimer <= 0) {
            state.stepTimer = state.sneaking ? 0.62 : 0.35;
            playFootstep(inRuins, isSea, state.sneaking);
            if (!state.sneaking && inRuins) emitEcho(state.playerX, 1.8, 52);
            state.footprints.push({ x: state.playerX - state.playerDir * 4, y: GROUND_Y + 2 + (Math.random() - 0.5) * 2.4, dir: state.playerDir, life: 15, maxLife: 15, indoor: inRuins });
            if (state.footprints.length > 85) state.footprints.shift();
            if (!state.sneaking) spawnBurst(state.playerX - state.playerDir * 4, GROUND_Y + 2, isSea ? "#669ea8" : (inRuins ? "#526069" : "#d8e6ee"), 2, 24);
          }
        }
      }

      // Destructible glacial ice wall blocking check
      for (const w of state.iceWalls) {
        w.hitTimer = Math.max(0, w.hitTimer - dt);
        if (prevX < w.x - 14 && state.playerX > w.x - 16) state.playerX = w.x - 16;
        if (prevX > w.x + 14 && state.playerX < w.x + 16) state.playerX = w.x + 16;
      }

      // Shadowed basalt alcove stealth hiding check
      const nearAlcove = state.alcoves.find(a => Math.abs(state.playerX - a.x) < 28);
      state.hidden = !!(nearAlcove && state.sneaking && !state.escapeActive);
      state.hiddenFull = state.hidden && (!state.lampOn || state.battery <= 0);
      if (state.hiddenFull) {
        state.echo = Math.max(0, state.echo - 8.5 * dt);
      }

      // Active Danforth Partner AI
      const shogDist = Math.abs(state.shoggothX - state.playerX);
      if (inRuins && !state.hiddenFull && (shogDist < 175 || state.echo > 75 || state.sanity < 45)) {
        state.danforthMorale = Math.max(0, state.danforthMorale - (shogDist < 120 ? 7.5 : 3.2) * dt);
      } else {
        state.danforthMorale = Math.min(100, state.danforthMorale + (inRuins ? 1.8 : 6.0) * dt);
      }
      if (state.danforthMorale < 34 && !state.danforthPanicked && !state.escapeActive) {
        state.danforthPanicked = true;
        danforthSay("Tekeli-li! Dyer, it's in the walls!", 3.2);
        showToast("Danforth is panicking! Press [E] near him to steady him.", 3.4);
      }
      if (state.danforthPanicked) {
        state.echo = Math.min(100, state.echo + 3.6 * dt);
        if (state.danforthCalloutTimer <= 0 && Math.random() < dt * 0.45) {
          danforthSay("The piping—don't look back!", 2.4);
        }
      } else if (state.danforthMorale >= 45 && state.danforthCalloutCd <= 0 && !state.hiddenFull) {
        for (const h of state.hotspots) {
          if ((h.kind === "flask" || h.kind === "charge" || h.id.startsWith("crate")) && !state.crateLooted.has(h.id) && !state.spottedCaches.has(h.id)) {
            if (Math.abs(h.x - state.playerX) < 135 && Math.abs(h.x - state.playerX) > 40) {
              state.spottedCaches.add(h.id);
              state.danforthCalloutCd = 8.0;
              danforthSay(h.kind === "charge" ? "Blasting charge ahead, Professor!" : (h.kind === "flask" ? "Kerosene flask by the wall!" : "Expedition supplies ahead!"), 2.8);
              break;
            }
          }
        }
      }

      // Danforth movement
      const dTarget = state.hidden && nearAlcove
        ? nearAlcove.x - state.playerDir * 14
        : state.playerX - state.playerDir * 46;
      const dDiff = dTarget - state.danforthX;
      if (!state.danforthPanicked && Math.abs(dDiff) > 4) {
        const dSpd = state.escapeActive ? 116 : 96;
        state.danforthX += Math.sign(dDiff) * Math.min(Math.abs(dDiff), dSpd * dt);
        state.danforthDir = Math.sign(dDiff);
        state.danStepTimer -= dt;
        if (state.danStepTimer <= 0) {
          state.danStepTimer = 0.42;
          state.footprints.push({ x: state.danforthX - state.danforthDir * 3, y: GROUND_Y + 3 + (Math.random() - 0.5) * 2.2, dir: state.danforthDir, life: 13, maxLife: 13, indoor: inRuins });
          if (state.footprints.length > 85) state.footprints.shift();
        }
      }

      // Planted sizzling Blasting Charges [C]
      for (let i = state.plantedCharges.length - 1; i >= 0; i--) {
        const ch = state.plantedCharges[i];
        ch.timer -= dt;
        if (Math.random() < dt * 28) spawnBurst(ch.x + 4, ch.y - 6, "#ffb454", 1, 38);
        if (ch.timer <= 0) {
          state.plantedCharges.splice(i, 1);
          detonateCharge(ch.x, ch.y);
        }
      }

      // Thrown Flares
      for (let i = state.thrownFlares.length - 1; i >= 0; i--) {
        const fl = state.thrownFlares[i]; fl.timer -= dt;
        if (!fl.stuck) {
          fl.x += fl.vx * dt; fl.y += fl.vy * dt; fl.vy += 290 * dt;
          fl.x = Math.max(20, Math.min(state.worldW - 20, fl.x));
          if (fl.y >= GROUND_Y - 2) { fl.y = GROUND_Y - 2; fl.stuck = true; spawnBurst(fl.x, fl.y, "#c93326", 10, 58); }
        }
        for (let j = state.tendrils.length - 1; j >= 0; j--) {
          if (Math.abs(state.tendrils[j].x - fl.x) < 52) {
            spawnBurst(state.tendrils[j].x, GROUND_Y - 18, "#c93326", 8, 70);
            state.tendrils.splice(j, 1); state.kills++;
            floatText(fl.x, GROUND_Y - 40, "BURNED", "#f26855");
          }
        }
        if (Math.abs(state.shoggothX - fl.x) < 76 && state.shoggothStun <= 0) {
          const pushDir = state.shoggothX >= fl.x ? 1 : -1;
          state.shoggothStun = state.escapeActive ? 2.8 : 4.2; state.shoggothFlash = 3.0;
          state.shoggothX = Math.max(48, Math.min(state.worldW - 44, state.shoggothX + pushDir * 105));
          playTekeliLi("swarm", 0.95); state.shake = Math.max(state.shake, 0.55); floatText(fl.x, GROUND_Y - 82, "STUNNED!", "#f26855");
        } else if (fl.stuck && state.shoggothStun <= 0 && Math.abs(state.shoggothX - fl.x) < 230 && Math.abs(fl.x - state.playerX) > 72) {
          state.shoggothX += Math.sign(fl.x - state.shoggothX) * 46 * dt;
          if (!fl.luredNoticed && Math.abs(state.shoggothX - fl.x) < 165) {
            fl.luredNoticed = true;
            floatText(fl.x, GROUND_Y - 68, "LURED", "#f2b85c");
          }
        }
        if (fl.timer <= 0) state.thrownFlares.splice(i, 1);
      }

      // Tendrils
      if ((state.chapter === 2 || state.playerX > ZONE_W * 0.85) && !state.hiddenFull) {
        state.nextTendril -= dt;
        if (state.nextTendril <= 0 && state.tendrils.length < (state.escapeActive ? 4 : 3)) {
          state.nextTendril = state.escapeActive ? (2.2 + Math.random() * 1.8) : (inRuins ? (4.8 + Math.random() * 4) : (7.5 + Math.random() * 5));
          const dir = state.escapeMode === "seal" ? -1 : (Math.random() < 0.72 ? state.playerDir : -state.playerDir);
          const minX = state.chapter === 2 ? 120 : ZONE_W;
          state.tendrils.push({ x: Math.max(minX, Math.min(state.worldW - 48, state.playerX + dir * (72 + Math.random() * 85))), warnTimer: 1.0, life: 9, hp: 2, maxHp: 2, hitTimer: 0, height: 0 });
          playTone(95, 0.25, "sawtooth", 0.05, 55, inRuins);
        }
      }
      for (let i = state.tendrils.length - 1; i >= 0; i--) {
        const t = state.tendrils[i]; t.hitTimer = Math.max(0, t.hitTimer - dt);
        if (t.warnTimer > 0) t.warnTimer -= dt;
        else {
          t.height = Math.min(44, t.height + 130 * dt); t.life -= dt;
          if (!state.hiddenFull && Math.abs(t.x - state.playerX) < 15) takeDamage(12, 10, "-HEAT/-SAN");
          if (t.life <= 0) state.tendrils.splice(i, 1);
        }
      }

      // Icicles (Chapter 1 ruins & escape; warm subterranean sea has no falling icicles)
      if ((inRuins && !isSea) || state.escapeActive) {
        const icMul = (curZone && curZone.archetype) ? curZone.archetype.icicleMul : 1.0;
        state.nextIcicle -= dt;
        if (state.nextIcicle <= 0) {
          state.nextIcicle = state.escapeActive ? (1.1 + Math.random() * 1.1) : (((curZone.type === "anomaly" ? 1.8 : 3.8) + Math.random() * 2.5) * icMul);
          const ix = Math.max(state.escapeActive ? 180 : state.ruinsStartX + 18, Math.min(state.worldW - 36, state.playerX + (Math.random() - 0.35) * 180));
          const danWarn = !state.danforthPanicked && state.danforthMorale >= 45 && Math.abs(ix - state.playerX) < 56;
          if (danWarn && state.danforthCalloutCd <= 0) {
            state.danforthCalloutCd = 4.5;
            danforthSay("Dyer—above you!", 2.0);
          }
          state.icicles.push({ x: ix, y: 40, vy: 0, warn: danWarn ? 1.12 : 0.78, falling: false });
        }
      }
      for (let i = state.icicles.length - 1; i >= 0; i--) {
        const ic = state.icicles[i];
        if (ic.warn > 0) ic.warn -= dt;
        else {
          ic.falling = true; ic.vy += 420 * dt; ic.y += ic.vy * dt;
          if (Math.abs(ic.x - state.playerX) < 13 && ic.y > GROUND_Y - 52 && ic.y < GROUND_Y) {
            takeDamage(10, 6, "ICICLE!"); spawnBurst(ic.x, ic.y, "#dde3df", 9, 80); playHit(); state.icicles.splice(i, 1); continue;
          }
          if (ic.y >= GROUND_Y) { spawnBurst(ic.x, GROUND_Y - 2, "#dde3df", 7, 60); state.icicles.splice(i, 1); }
        }
      }

      // Shoggoth AI (stealth bypass, climax chase, or escalating Chapter II pursuit)
      const litBeacons = state.chapter === 2 ? state.beacons.filter(b => b.lit).length : 0;
      const ch2Mul = state.chapter === 2 ? (1 + litBeacons * 0.28) : 1.0;
      const shogMul = diff.shogSpeedMul * ch2Mul;
      if ((inRuins || state.escapeActive) && state.shoggothStun <= 0) {
        if (state.hiddenFull) {
          state.shoggothLunging = 0;
          state.shoggothX += state.shoggothPatrolDir * 36 * diff.shogSpeedMul * dt;
          if (state.shoggothX < state.ruinsStartX + 40) state.shoggothPatrolDir = 1;
          if (state.shoggothX > state.gateX - 40) state.shoggothPatrolDir = -1;
          if (Math.abs(state.shoggothX - state.playerX) < 58) {
            state.heartbeatTimer -= dt;
            if (state.heartbeatTimer <= 0) { state.heartbeatTimer = 0.72; playHeartbeat(); }
            if (state.unseenCd <= 0 && Math.abs(state.shoggothX - state.playerX) < 28) {
              state.unseenCd = 5.5;
              state.stealthEvades++;
              state.echo = Math.max(0, state.echo - 18);
              floatText(state.playerX, GROUND_Y - 86, "UNSEEN", "#9ec8d8");
            }
          }
        } else if (state.escapeActive) {
          state.shake = Math.max(state.shake, 0.22);
          state.shoggothLungeCd -= dt;
          const chaseSpd = (state.escapeMode === "seal" ? 84 : 62) * diff.shogSpeedMul;
          if (state.shoggothLunging > 0) {
            state.shoggothLunging -= dt;
            state.shoggothX += Math.sign(state.playerX - state.shoggothX) * 112 * diff.shogSpeedMul * dt;
          } else {
            state.shoggothX += Math.sign(state.playerX - state.shoggothX) * chaseSpd * dt;
            if (state.shoggothLungeCd <= 0 && Math.abs(state.shoggothX - state.playerX) < 200) {
              state.shoggothLungeCd = 4.6; state.shoggothLunging = 0.55; state.shoggothFlash = 2.5;
              playTekeliLi("swarm", 1.1); state.shake = Math.max(state.shake, 0.55);
            }
          }
          if (Math.abs(state.shoggothX - state.playerX) < 24) {
            takeDamage(22, 18, "SHOGGOTH!");
            state.shoggothX += state.playerX < state.shoggothX ? 58 : -58;
          }
        } else {
          state.shoggothLungeCd -= dt;
          if (state.shoggothLunging > 0) {
            state.shoggothLunging -= dt;
            state.shoggothX += Math.sign(state.playerX - state.shoggothX) * 95 * shogMul * dt;
          } else {
            if (Math.abs(state.shoggothX - state.playerX) > 22) {
              state.shoggothX += Math.sign(state.playerX - state.shoggothX) * (10 + (state.echo / 100) * 26) * shogMul * dt;
            }
            if (state.shoggothLungeCd <= 0 && Math.abs(state.shoggothX - state.playerX) < 190) {
              state.shoggothLungeCd = Math.max(3.6, 6.5 - litBeacons * 1.1);
              state.shoggothLunging = 0.65; state.shoggothFlash = 2.0;
              playTekeliLi("swarm", 1.0); state.shake = 0.45;
              showToast("SHOGGOTH LUNGE! Dash [SPACE], Flare [F], or Hide!", 2.4);
            }
          }
          if (Math.abs(state.shoggothX - state.playerX) < 24) {
            takeDamage(22, 18, "SHOGGOTH!");
            state.shoggothX += state.playerX < state.shoggothX ? 50 : -50;
          }
        }
      }

      // Climax Victory & Chapter II Gate Descent
      if (state.escapeActive) {
        if (state.escapeMode === "seal" && state.playerX < 148) {
          triggerEnding("escape", "EXPEDITION SURVIVOR", `You outrun the collapsing basalt halls, haul Danforth across the glacial drift back to Lake's Camp, and roar skyward into the polar gale. Seed ${state.seed} sealed — ${state.kills} severed.`);
          return;
        }
        if (state.escapeMode === "open") {
          if (!state.gateOpened) {
            state.gateOpenTimer = Math.max(0, state.gateOpenTimer - dt);
            if (state.gateOpenTimer <= 0) {
              state.gateOpened = true;
              playTekeliLi("beckon", 1.0);
              spawnBurst(state.gateX, 152, "#9ce6ee", 24, 130);
              showToast("THE FIVE-POINTED GATE HAS OPENED — STEP THROUGH!", 3.5);
            }
          } else if (state.playerX >= state.gateX - 18) {
            enterSubterraneanSea();
            return;
          }
        }
      }

      // Giant Blind Albino Penguins
      for (const pg of state.penguins) {
        pg.shriekCd = Math.max(0, pg.shriekCd - dt);
        if (pg.startled > 0) {
          pg.startled -= dt;
          pg.x += pg.dir * 38 * dt;
        } else {
          pg.x += pg.dir * pg.speed * dt;
        }
        if (pg.x <= pg.minX) { pg.x = pg.minX; pg.dir = 1; }
        if (pg.x >= pg.maxX) { pg.x = pg.maxX; pg.dir = -1; }

        if (!state.hiddenFull && pg.shriekCd <= 0) {
          const d = Math.abs(pg.x - state.playerX);
          const facing = Math.sign(pg.x - state.playerX) === state.playerDir;
          const lampFlash = state.lampOn && state.battery > 0 && facing && d < 68;
          const bump = d < 24 && !state.sneaking;
          if (lampFlash || bump) {
            pg.startled = 2.6; pg.shriekCd = 6.5;
            pg.dir = pg.x >= state.playerX ? 1 : -1;
            playPenguinShriek(pg.x); emitEcho(pg.x, 30, 175);
            state.shoggothFlash = Math.max(state.shoggothFlash, 2.2);
            floatText(pg.x, GROUND_Y - 78, "SHRIEK! +ECHO", "#d8e6f0");
            if (!state.danforthPanicked && state.danforthCalloutCd <= 0) {
              state.danforthCalloutCd = 4.0;
              danforthSay("Kill the lamp—it startled them!", 2.5);
            }
          }
        }
      }

      // Awakened Elder Thing
      if (state.elderThing) {
        const et = state.elderThing;
        et.droneCd = Math.max(0, et.droneCd - dt);
        et.alert = Math.max(0, et.alert - dt * 1.4);
        if (et.retreat > 0) {
          et.retreat -= dt;
          et.x = Math.max(et.minX, Math.min(et.maxX, et.x + et.dir * 68 * dt));
        } else {
          et.x += et.dir * (et.alert > 0 ? 42 : 20) * dt;
          if (et.x <= et.minX) { et.x = et.minX; et.dir = 1; }
          if (et.x >= et.maxX) { et.x = et.maxX; et.dir = -1; }
          const ed = Math.abs(et.x - state.playerX);
          const lit = state.lampOn && state.battery > 0 && ed < 140 && Math.sign(et.x - state.playerX) === state.playerDir;
          if (!state.hiddenFull && (lit || ed < 28)) {
            et.alert = 2.0;
            et.dir = state.playerX >= et.x ? 1 : -1;
            if (et.droneCd <= 0) {
              et.droneCd = 3.2;
              playElderHum(et.x); emitEcho(et.x, 12, 125);
              takeDamage(4, 12, "ELDER DRONE");
              if (state.danforthCalloutCd <= 0 && !state.danforthPanicked) {
                state.danforthCalloutCd = 4.5;
                danforthSay("Douse the lamp [L]!", 2.4);
              }
            }
          }
        }
        for (const fl of state.thrownFlares) {
          if (Math.abs(et.x - fl.x) < 92 && et.retreat <= 0) {
            et.retreat = 4.0;
            et.dir = et.x >= fl.x ? 1 : -1;
            playElderHum(et.x);
            floatText(et.x, GROUND_Y - 96, "REPELLED", "#9ce6ee");
          }
        }
      }

      // Heat, geothermal Chapter II warmth, stove warmth, battery & echo decay
      const nearStove = state.chapter === 1 && Math.abs(state.playerX - 82) < 58;
      if (isSea) {
        // Warm volcanic subterranean ocean slowly steadies core temperature
        state.heat = Math.min(100, state.heat + 0.9 * dt);
      } else if (nearStove) {
        state.heat = Math.min(100, state.heat + 20 * dt);
      } else {
        const heatMul = (curZone && curZone.archetype) ? curZone.archetype.heatMul : 1.0;
        state.heat = Math.max(0, state.heat - (inRuins ? 0.35 * heatMul : 1.2) * diff.heatDrain * dt);
        if (state.heat <= 0) {
          triggerEnding("cold", "FROZEN IN SILENCE", "The polar gale drains the last warmth from your limbs before you can reach the stove.");
          return;
        }
      }

      if (state.lampOn && state.battery > 0) {
        state.battery = Math.max(0, state.battery - 0.52 * diff.batteryDrain * dt);
        if (state.battery <= 0) state.lampOn = false;
      }
      state.echo = Math.max(0, state.echo - 2.2 * dt);

      // First-entry reactive Danforth commentary for procedural hall archetypes
      if (curZone && curZone.archetype && !state.visitedZones.has(curZone.index)) {
        state.visitedZones.add(curZone.index);
        if (!state.danforthPanicked && !state.hiddenFull && state.danforthCalloutCd <= 0) {
          state.danforthCalloutCd = 5.5;
          danforthSay(curZone.archetype.danforth, 3.0);
        }
      }

      // Low-Sanity phantom hallucinations
      if (state.phantom) {
        state.phantom.life -= dt;
        state.phantom.x += state.phantom.dir * 26 * dt;
        if (state.phantom.life <= 0) state.phantom = null;
      } else if (inRuins && state.sanity < 45) {
        state.nextPhantom -= dt;
        if (state.nextPhantom <= 0) {
          state.nextPhantom = 12 + Math.random() * 10;
          const pDir = Math.random() < 0.5 ? -1 : 1;
          const px = state.playerX + pDir * (135 + Math.random() * 45);
          state.phantom = { x: px, dir: -pDir, life: 2.2, maxLife: 2.2 };
          state.pipingOriginX = px;
          state.pipingPulse = 1.6;
          playTekeliLi("mimic", 0.38, px);
          if (!state.danforthPanicked && state.danforthCalloutCd <= 0) {
            state.danforthCalloutCd = 6.5;
            danforthSay("Wait—did you see someone move back there?", 2.8);
          }
        }
      }

      // Spatial 3D Ambience
      if (masterFilter && audioCtx) {
        const targetHz = state.hiddenFull ? 440 : (inRuins ? 2800 : 4200);
        rampParam(masterFilter.frequency, targetHz, 0.12);
      }
      if (state.chapter === 1 && Math.abs(state.playerX - 82) < 150) {
        state.nextCrackle -= dt;
        if (state.nextCrackle <= 0) {
          playStoveCrackle(82);
          state.nextCrackle = 0.45 + Math.random() * 0.9;
        }
      }
      if (inRuins) {
        state.nextDrip -= dt;
        if (state.nextDrip <= 0) {
          playDrip(state.playerX + (Math.random() - 0.5) * 320);
          state.nextDrip = 2.6 + Math.random() * 4.2;
        }
        if (Math.abs(state.shoggothX - state.playerX) < 340 && state.shoggothStun <= 0) {
          state.nextSlither -= dt;
          if (state.nextSlither <= 0) {
            playSlither(state.shoggothX);
            state.nextSlither = state.escapeActive ? 0.65 : 1.35;
          }
        }
      } else {
        state.nextGroan -= dt;
        if (state.nextGroan <= 0) {
          playGlacierGroan(state.playerX + (Math.random() - 0.5) * 360);
          state.nextGroan = 8.0 + Math.random() * 9.0;
        }
      }
      if (state.heat < 40) {
        state.nextShiver -= dt;
        if (state.nextShiver <= 0) {
          playShiver();
          state.nextShiver = 2.6 + Math.random() * 2.2;
        }
      }

      state.nextAmb -= dt;
      if (state.nextAmb <= 0) {
        playBiomeAmbience(curZone);
        state.nextAmb = isSea ? (5.5 + Math.random() * 4) : (7.5 + Math.random() * 5);
      }

      state.nextPiping -= dt;
      if (state.nextPiping <= 0 && (state.chapter === 2 || state.playerX > ZONE_W)) {
        state.pipingOriginX = state.shoggothX;
        state.pipingPulse = 2.1;
        playTekeliLi(state.echo > 65 || state.escapeActive ? "swarm" : (inRuins ? "mimic" : "beckon"), inRuins || state.escapeActive ? 0.95 : 0.6, state.shoggothX);
        state.nextPiping = state.escapeActive ? (4.5 + Math.random() * 3) : (inRuins ? (11 + Math.random() * 8) : (18 + Math.random() * 10));
      }

      if (windGain && !state.muted) {
        const windTarget = isSea ? 0.015 : (inRuins ? 0.02 : (0.07 + Math.sin(state.time * 0.45) * 0.025));
        rampParam(windGain.gain, windTarget, 0.16);
      }
      if (curZone && (curZone.type === "anomaly" || inRuins || state.escapeActive)) state.compassAngle += (Math.sin(state.time * 2.8) * 210 + 110) * dt;
      else state.compassAngle += (180 - state.compassAngle) * Math.min(1, dt * 4);
      document.getElementById("compass-needle").setAttribute("transform", `rotate(${state.compassAngle} 16 16)`);

      const targetCam = Math.max(0, Math.min(state.worldW - V_W, state.playerX - V_W * 0.42));
      state.cameraX += (targetCam - state.cameraX) * Math.min(1, dt * 6);
      if (Math.floor(state.time * 10) !== Math.floor((state.time - dt) * 10)) updateHud();
    }
