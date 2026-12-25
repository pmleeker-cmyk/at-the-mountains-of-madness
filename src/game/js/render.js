    function drawWorld() {
      ctx.fillStyle = "#080b0e";
      ctx.fillRect(state.cameraX - 20, 0, V_W + 40, V_H);

      // Seamless pre-feathered Blender 4.0 Cycles zone backdrops
      const bgPad = 86;
      const bgDw = ZONE_W + bgPad * 2;
      for (const z of state.zones) {
        if (z.x1 + bgPad < state.cameraX - 20 || z.x0 - bgPad > state.cameraX + V_W + 20) continue;
        const key = z.type === "sea"
          ? "bg_sea"
          : (z.type === "gate"
            ? "bg_gate"
            : (z.type === "camp"
              ? "bg_camp"
              : (z.indoor ? (z.index % 2 === 0 ? "bg_ruins" : "bg_ruins_b") : "bg_glacier")));
        const feat = bFeathered[key];
        const im = feat || bImgs[key];
        if (im && (feat || (im.complete && im.naturalWidth > 0))) {
          ctx.save();
          const flip = (z.type !== "camp" && z.type !== "gate" && z.index % 2 === 1);
          if (flip) {
            ctx.translate(z.x0 + ZONE_W * 0.5, 0);
            ctx.scale(-1, 1);
            ctx.drawImage(im, -bgDw * 0.5, 0, bgDw, V_H);
          } else {
            ctx.drawImage(im, z.x0 - bgPad, 0, bgDw, V_H);
          }
          ctx.restore();
        }

        if (z.archetype && z.archetype.tint) {
          const zg = ctx.createLinearGradient(z.x0 - 30, 0, z.x1 + 30, 0);
          zg.addColorStop(0, "rgba(0,0,0,0)");
          zg.addColorStop(0.22, z.archetype.tint);
          zg.addColorStop(0.78, z.archetype.tint);
          zg.addColorStop(1, "rgba(0,0,0,0)");
          ctx.fillStyle = zg;
          ctx.fillRect(z.x0 - 30, 0, ZONE_W + 60, V_H);
        }

        if (z.type === "anomaly") {
          const ag = ctx.createLinearGradient(z.x0 - 40, 0, z.x1 + 40, 0);
          ag.addColorStop(0, "rgba(28, 76, 92, 0)");
          ag.addColorStop(0.22, "rgba(28, 76, 92, 0.22)");
          ag.addColorStop(0.78, "rgba(28, 76, 92, 0.22)");
          ag.addColorStop(1, "rgba(28, 76, 92, 0)");
          ctx.fillStyle = ag;
          ctx.fillRect(z.x0 - 40, 0, ZONE_W + 80, V_H);
        }
      }

      // Recessed 3D Cycles Shadowed Basalt Alcoves
      for (const a of state.alcoves) {
        if (a.x < state.cameraX - 80 || a.x > state.cameraX + V_W + 80) continue;
        const ai = bImgs.prop_alcove;
        if (ai && ai.complete && ai.naturalWidth > 0) {
          const ah = 98, aw = (ai.naturalWidth / ai.naturalHeight) * ah;
          ctx.drawImage(ai, a.x - aw * 0.5, GROUND_Y + 4 - ah, aw, ah);
        }
      }

      // Subtle atmospheric low mist across walkable ground
      const mist = ctx.createLinearGradient(0, GROUND_Y - 26, 0, V_H);
      if (state.chapter === 2) {
        mist.addColorStop(0, "rgba(18, 52, 60, 0)");
        mist.addColorStop(0.6, "rgba(18, 52, 60, 0.26)");
        mist.addColorStop(1, "rgba(6, 18, 22, 0.68)");
      } else {
        mist.addColorStop(0, "rgba(10, 14, 18, 0)");
        mist.addColorStop(0.6, "rgba(10, 14, 18, 0.22)");
        mist.addColorStop(1, "rgba(6, 9, 12, 0.65)");
      }
      ctx.fillStyle = mist;
      ctx.fillRect(state.cameraX - 20, GROUND_Y - 26, V_W + 40, V_H - GROUND_Y + 26);

      // Boot footprints
      for (const fp of state.footprints) {
        if (fp.x < state.cameraX - 20 || fp.x > state.cameraX + V_W + 20) continue;
        const a = Math.min(1, fp.life / fp.maxLife);
        ctx.fillStyle = fp.indoor ? `rgba(4, 7, 10, ${0.42 * a})` : `rgba(22, 34, 46, ${0.46 * a})`;
        ctx.beginPath();
        ctx.ellipse(fp.x, fp.y, 4.4, 1.5, 0, 0, Math.PI * 2);
        ctx.fill();
        if (!fp.indoor) {
          ctx.strokeStyle = `rgba(220, 236, 246, ${0.28 * a})`;
          ctx.lineWidth = 0.7;
          ctx.beginPath();
          ctx.arc(fp.x - fp.dir * 0.6, fp.y + 0.5, 3.6, 0.15, Math.PI - 0.15);
          ctx.stroke();
        }
      }

      // 3D Blender Cycles Props & Diegetic Interactable Glints
      for (const h of state.hotspots) {
        if (h.x < state.cameraX - 80 || h.x > state.cameraX + V_W + 80) continue;
        const pulse = 0.55 + Math.sin(state.time * 4 + h.x * 0.02) * 0.35;
        if (h.id === "stove") {
          const g = ctx.createRadialGradient(h.x + 8, GROUND_Y - 24, 3, h.x + 8, GROUND_Y - 24, 58);
          g.addColorStop(0, `rgba(245, 166, 66, ${0.34 * pulse})`); g.addColorStop(1, "rgba(245,166,66,0)");
          ctx.fillStyle = g; ctx.beginPath(); ctx.arc(h.x + 8, GROUND_Y - 24, 58, 0, Math.PI * 2); ctx.fill();
        } else if (h.kind === "flask" && !state.crateLooted.has(h.id)) {
          const fi = bImgs.prop_flask;
          ctx.save();
          ctx.fillStyle = "rgba(0, 0, 0, 0.36)";
          ctx.beginPath(); ctx.ellipse(h.x, GROUND_Y + 2, 10, 2.8, 0, 0, Math.PI * 2); ctx.fill();
          if (fi && fi.complete && fi.naturalWidth > 0) {
            const fh = 24, fw = (fi.naturalWidth / fi.naturalHeight) * fh;
            ctx.drawImage(fi, h.x - fw * 0.5, GROUND_Y + 3 - fh, fw, fh);
          }
          const fg = ctx.createRadialGradient(h.x, GROUND_Y - 10, 1, h.x, GROUND_Y - 10, 18);
          fg.addColorStop(0, `rgba(245, 180, 74, ${0.38 * pulse})`); fg.addColorStop(1, "rgba(245,180,74,0)");
          ctx.fillStyle = fg; ctx.beginPath(); ctx.arc(h.x, GROUND_Y - 10, 18, 0, Math.PI * 2); ctx.fill();
          ctx.restore();
        } else if (h.kind === "charge" && !state.crateLooted.has(h.id)) {
          const chi = bImgs.prop_charge;
          ctx.save();
          ctx.fillStyle = "rgba(0, 0, 0, 0.36)";
          ctx.beginPath(); ctx.ellipse(h.x, GROUND_Y + 2, 13, 3.0, 0, 0, Math.PI * 2); ctx.fill();
          if (chi && chi.complete && chi.naturalWidth > 0) {
            const cw = 28, ch = (chi.naturalHeight / chi.naturalWidth) * cw;
            ctx.drawImage(chi, h.x - cw * 0.5, GROUND_Y + 4 - ch, cw, ch);
          }
          const cg = ctx.createRadialGradient(h.x, GROUND_Y - 8, 1, h.x, GROUND_Y - 8, 18);
          cg.addColorStop(0, `rgba(240, 86, 64, ${0.38 * pulse})`); cg.addColorStop(1, "rgba(240,86,64,0)");
          ctx.fillStyle = cg; ctx.beginPath(); ctx.arc(h.x, GROUND_Y - 8, 18, 0, Math.PI * 2); ctx.fill();
          ctx.restore();
        } else if (h.id.startsWith("crate")) {
          const looted = state.crateLooted.has(h.id);
          const ci = bImgs.prop_crate;
          ctx.save();
          ctx.fillStyle = "rgba(0, 0, 0, 0.34)";
          ctx.beginPath(); ctx.ellipse(h.x, GROUND_Y + 2, 19, 3.6, 0, 0, Math.PI * 2); ctx.fill();
          if (ci && ci.complete && ci.naturalWidth > 0) {
            const cw = 46, ch = (ci.naturalHeight / ci.naturalWidth) * cw;
            if (looted) ctx.globalAlpha = 0.58;
            ctx.drawImage(ci, h.x - cw * 0.5, GROUND_Y + 4 - ch, cw, ch);
            ctx.globalAlpha = 1;
          }
          if (!looted) {
            const fg = ctx.createRadialGradient(h.x + 6, GROUND_Y - 12, 1, h.x + 6, GROUND_Y - 12, 18);
            fg.addColorStop(0, `rgba(235, 68, 52, ${0.38 * pulse})`); fg.addColorStop(1, "rgba(235,68,52,0)");
            ctx.fillStyle = fg; ctx.beginPath(); ctx.arc(h.x + 6, GROUND_Y - 12, 18, 0, Math.PI * 2); ctx.fill();
          }
          ctx.restore();
        } else if (h.id === "sled") {
          const pi = bImgs.prop_pickaxe;
          ctx.save();
          ctx.fillStyle = "rgba(0, 0, 0, 0.30)";
          ctx.beginPath(); ctx.ellipse(h.x, GROUND_Y + 3, 28, 4.2, 0, 0, Math.PI * 2); ctx.fill();
          if (pi && pi.complete && pi.naturalWidth > 0) {
            const pw = 66, ph = (pi.naturalHeight / pi.naturalWidth) * pw;
            if (state.hasPickaxe) ctx.globalAlpha = 0.52;
            ctx.drawImage(pi, h.x - pw * 0.5, GROUND_Y + 6 - ph, pw, ph);
            ctx.globalAlpha = 1;
          }
          if (!state.hasPickaxe) {
            const sg = ctx.createRadialGradient(h.x + 4, GROUND_Y - 26, 2, h.x + 4, GROUND_Y - 26, 24);
            sg.addColorStop(0, `rgba(210, 238, 248, ${0.32 * pulse})`); sg.addColorStop(1, "rgba(210,238,248,0)");
            ctx.fillStyle = sg; ctx.beginPath(); ctx.arc(h.x + 4, GROUND_Y - 26, 24, 0, Math.PI * 2); ctx.fill();
          }
          ctx.restore();
        } else if (h.id === "specimen") {
          const si = bImgs.prop_specimen;
          ctx.save();
          ctx.fillStyle = "rgba(0, 0, 0, 0.34)";
          ctx.beginPath(); ctx.ellipse(h.x + 2, GROUND_Y + 2, 27, 4.5, 0, 0, Math.PI * 2); ctx.fill();
          if (si && si.complete && si.naturalWidth > 0) {
            const sw = 72, sh = (si.naturalHeight / si.naturalWidth) * sw;
            ctx.drawImage(si, h.x - sw * 0.5, GROUND_Y + 6 - sh, sw, sh);
          }
          if (!state.hasSpecimenNotes) {
            const spg = ctx.createRadialGradient(h.x, GROUND_Y - 14, 3, h.x, GROUND_Y - 14, 32);
            spg.addColorStop(0, `rgba(176, 214, 212, ${0.24 * pulse})`); spg.addColorStop(1, "rgba(176,214,212,0)");
            ctx.fillStyle = spg; ctx.beginPath(); ctx.arc(h.x, GROUND_Y - 14, 32, 0, Math.PI * 2); ctx.fill();
          }
          ctx.restore();
        } else if (h.kind === "mural") {
          const dec = state.muralsDecoded.has(h.id);
          const mg = ctx.createRadialGradient(h.x, 146, 6, h.x, 146, 46);
          mg.addColorStop(0, dec ? "rgba(130, 210, 228, 0.28)" : `rgba(220, 232, 238, ${0.16 * pulse})`);
          mg.addColorStop(1, "rgba(0,0,0,0)");
          ctx.fillStyle = mg; ctx.beginPath(); ctx.arc(h.x, 146, 46, 0, Math.PI * 2); ctx.fill();
        } else if (h.id === "gate" && (state.muralsDecoded.size >= 2 || state.hasSpecimenNotes || state.escapeActive)) {
          const openProg = state.escapeMode === "open" ? (state.gateOpened ? 1 : (1 - state.gateOpenTimer / 11.0)) : 0;
          const gg = ctx.createRadialGradient(h.x, 152, 6, h.x, 152, 64 + openProg * 48);
          if (openProg > 0) {
            gg.addColorStop(0, `rgba(156, 236, 246, ${0.32 + openProg * 0.45})`);
            gg.addColorStop(1, "rgba(90, 200, 220, 0)");
          } else {
            gg.addColorStop(0, `rgba(235, 58, 44, ${0.34 * pulse})`);
            gg.addColorStop(1, "rgba(235,58,44,0)");
          }
          ctx.fillStyle = gg; ctx.beginPath(); ctx.arc(h.x, 152, 64 + openProg * 48, 0, Math.PI * 2); ctx.fill();
        }
      }

      // Cracked Masonry Secret Side Caches
      for (const sw of state.secretWalls) {
        if (!sw.cracked || sw.x < state.cameraX - 70 || sw.x > state.cameraX + V_W + 70) continue;
        const si = bImgs.prop_secretwall;
        if (si && si.complete && si.naturalWidth > 0) {
          ctx.save();
          const sh = 76, swW = (si.naturalWidth / si.naturalHeight) * sh;
          const sg = ctx.createRadialGradient(sw.x, GROUND_Y - 36, 4, sw.x, GROUND_Y - 36, 42);
          const pulse = 0.24 + Math.sin(state.time * 2.8) * 0.10;
          sg.addColorStop(0, `rgba(242, 168, 72, ${pulse})`);
          sg.addColorStop(1, "rgba(242, 168, 72, 0)");
          ctx.fillStyle = sg; ctx.beginPath(); ctx.arc(sw.x, GROUND_Y - 36, 42, 0, Math.PI * 2); ctx.fill();
          ctx.drawImage(si, sw.x - swW * 0.5, GROUND_Y + 4 - sh, swW, sh);
          ctx.restore();
        }
      }

      // Chapter 2: Ancient Five-Sided Elder Beacons
      for (const b of state.beacons) {
        if (b.x < state.cameraX - 90 || b.x > state.cameraX + V_W + 90) continue;
        const bi = bImgs.prop_beacon;
        ctx.save();
        drawSoftShadow(b.x, GROUND_Y + 3, 24, 5.2, 0.48);
        if (bi && bi.complete && bi.naturalWidth > 0) {
          const bh = 96, bw = (bi.naturalWidth / bi.naturalHeight) * bh;
          ctx.drawImage(bi, b.x - bw * 0.5, GROUND_Y + 5 - bh, bw, bh);
        }
        if (b.lit) {
          const pulse = 0.86 + Math.sin(state.time * 5.2 + b.x) * 0.14;
          const bg = ctx.createRadialGradient(b.x, GROUND_Y - 72, 6, b.x, GROUND_Y - 72, 86 * pulse);
          bg.addColorStop(0, "rgba(150, 248, 244, 0.78)");
          bg.addColorStop(0.45, "rgba(74, 212, 216, 0.34)");
          bg.addColorStop(1, "rgba(40, 160, 175, 0)");
          ctx.fillStyle = bg; ctx.beginPath(); ctx.arc(b.x, GROUND_Y - 72, 86 * pulse, 0, Math.PI * 2); ctx.fill();
        } else {
          const ug = ctx.createRadialGradient(b.x, GROUND_Y - 72, 2, b.x, GROUND_Y - 72, 28);
          const up = 0.18 + Math.sin(state.time * 3.4 + b.x) * 0.08;
          ug.addColorStop(0, `rgba(140, 232, 238, ${up})`);
          ug.addColorStop(1, "rgba(40, 160, 175, 0)");
          ctx.fillStyle = ug; ctx.beginPath(); ctx.arc(b.x, GROUND_Y - 72, 28, 0, Math.PI * 2); ctx.fill();
        }
        ctx.restore();
      }

      // Destructible Glacial Ice Barriers
      for (const w of state.iceWalls) {
        if (w.x < state.cameraX - 80 || w.x > state.cameraX + V_W + 80) continue;
        const iwi = bImgs.prop_icewall;
        ctx.save();
        ctx.fillStyle = "rgba(0, 0, 0, 0.44)";
        ctx.beginPath(); ctx.ellipse(w.x, GROUND_Y + 3, 28, 5, 0, 0, Math.PI * 2); ctx.fill();
        if (iwi && iwi.complete && iwi.naturalWidth > 0) {
          const ih = 96, iw = (iwi.naturalWidth / iwi.naturalHeight) * ih;
          if (w.hitTimer > 0) ctx.filter = "brightness(2.0)";
          ctx.drawImage(iwi, w.x - iw * 0.5, GROUND_Y + 6 - ih, iw, ih);
          ctx.filter = "none";
        }
        if (w.hp < w.maxHp) {
          ctx.strokeStyle = "rgba(18, 36, 48, 0.78)"; ctx.lineWidth = 1.2;
          const cracks = Math.ceil(w.maxHp - w.hp);
          for (let c = 0; c < cracks; c++) {
            ctx.beginPath();
            ctx.moveTo(w.x - 10 + c * 6, GROUND_Y - 18 - c * 14);
            ctx.lineTo(w.x + 2 + c * 4, GROUND_Y - 34 - c * 10);
            ctx.lineTo(w.x + 12 - c * 3, GROUND_Y - 52 - c * 6);
            ctx.stroke();
          }
        }
        ctx.restore();
      }

      // Planted Blasting Charges
      for (const ch of state.plantedCharges) {
        const chi = bImgs.prop_charge;
        ctx.save();
        if (chi && chi.complete && chi.naturalWidth > 0) {
          const cw = 26, chh = (chi.naturalHeight / chi.naturalWidth) * cw;
          ctx.drawImage(chi, ch.x - cw * 0.5, ch.y + 4 - chh, cw, chh);
        }
        const sp = 0.6 + Math.sin(state.time * 42) * 0.4;
        const sg = ctx.createRadialGradient(ch.x + 8, ch.y - 8, 1, ch.x + 8, ch.y - 8, 22);
        sg.addColorStop(0, `rgba(255, 225, 145, ${0.9 * sp})`);
        sg.addColorStop(0.45, `rgba(255, 108, 42, ${0.55 * sp})`);
        sg.addColorStop(1, "rgba(255, 60, 20, 0)");
        ctx.fillStyle = sg; ctx.beginPath(); ctx.arc(ch.x + 8, ch.y - 8, 22, 0, Math.PI * 2); ctx.fill();
        ctx.restore();
      }

      // Tendrils
      for (const t of state.tendrils) {
        if (t.warnTimer > 0) {
          ctx.fillStyle = `rgba(201, 51, 38, ${0.35 + Math.sin(state.time * 30) * 0.3})`;
          ctx.beginPath(); ctx.ellipse(t.x, GROUND_Y + 1, 15, 3.8, 0, 0, Math.PI * 2); ctx.fill();
          ctx.strokeStyle = `rgba(255, 110, 92, ${0.55 + Math.sin(state.time * 24) * 0.35})`;
          ctx.lineWidth = 1;
          ctx.beginPath(); ctx.ellipse(t.x, GROUND_Y + 1, 10, 2.2, 0, 0, Math.PI * 2); ctx.stroke();
        } else {
          const tf = Math.floor(state.time * 7.5 + t.x * 0.1) % 2;
          const ti = bImgs[`prop_tendril_${tf}`] || bImgs.prop_tendril_0;
          const rise = Math.max(0.18, t.height / 44);
          ctx.save();
          ctx.fillStyle = "rgba(0, 0, 0, 0.56)";
          ctx.beginPath(); ctx.ellipse(t.x, GROUND_Y + 2, 13, 3.5, 0, 0, Math.PI * 2); ctx.fill();
          if (ti && ti.complete && ti.naturalWidth > 0) {
            const th = 56 * rise;
            const tw = (ti.naturalWidth / ti.naturalHeight) * 56;
            if (t.hitTimer > 0) ctx.filter = "brightness(2.3)";
            ctx.drawImage(ti, t.x - tw * 0.5, GROUND_Y + 5 - th, tw, th);
            ctx.filter = "none";
          }
          ctx.restore();
        }
      }

      // Falling Icicles
      for (const ic of state.icicles) {
        const ici = bImgs.prop_icicle;
        if (ic.warn > 0) {
          ctx.strokeStyle = `rgba(180, 224, 236, ${0.32 + Math.sin(state.time * 28) * 0.24})`;
          ctx.lineWidth = 1; ctx.setLineDash([3, 4]);
          ctx.beginPath(); ctx.moveTo(ic.x, ic.y + 8); ctx.lineTo(ic.x, GROUND_Y); ctx.stroke(); ctx.setLineDash([]);
          if (ici && ici.complete && ici.naturalWidth > 0) {
            const jx = (Math.random() - 0.5) * 2.2;
            const ih = 22, iw = (ici.naturalWidth / ici.naturalHeight) * ih;
            ctx.drawImage(ici, ic.x - iw * 0.5 + jx, ic.y - 12, iw, ih);
          }
        } else if (ici && ici.complete && ici.naturalWidth > 0) {
          const ih = 28, iw = (ici.naturalWidth / ici.naturalHeight) * ih;
          ctx.drawImage(ici, ic.x - iw * 0.5, ic.y - ih + 6, iw, ih);
        }
      }

      // Giant Blind Albino Penguins
      for (const pg of state.penguins) {
        if (pg.x < state.cameraX - 70 || pg.x > state.cameraX + V_W + 70) continue;
        const pf = Math.floor(state.time * (pg.startled > 0 ? 11 : 3.8) + pg.phase) % 2;
        const pim = bImgs[`penguin_${pf}`] || bImgs.penguin_0;
        ctx.save();
        ctx.translate(pg.x, GROUND_Y + 4);
        ctx.scale(pg.dir, 1);
        drawSoftShadow(0, -1.5, 16, 4.2, 0.42);
        if (pim && pim.complete && pim.naturalWidth > 0) {
          const ph = 70, pw = (pim.naturalWidth / pim.naturalHeight) * ph;
          const hop = pg.startled > 0 ? Math.abs(Math.sin(state.time * 22)) * -5 : 0;
          ctx.drawImage(pim, -pw * 0.5, -ph + hop, pw, ph);
        }
        ctx.restore();
        if (pg.startled > 0) {
          ctx.save();
          ctx.strokeStyle = `rgba(214, 232, 240, ${Math.min(0.65, pg.startled * 0.35)})`;
          ctx.lineWidth = 1;
          for (let r = 0; r < 2; r++) {
            const rad = 12 + r * 11 + ((state.time * 36) % 11);
            ctx.beginPath(); ctx.arc(pg.x, GROUND_Y - 52, rad, -Math.PI * 0.75, -Math.PI * 0.25); ctx.stroke();
          }
          ctx.restore();
        }
      }

      // Awakened Elder Thing
      if (state.elderThing) {
        const et = state.elderThing;
        if (et.x > state.cameraX - 100 && et.x < state.cameraX + V_W + 100) {
          const ef = Math.floor(state.time * (et.alert > 0 || et.retreat > 0 ? 7.5 : 2.6)) % 2;
          const eim = bImgs[`elder_${ef}`] || bImgs.elder_0;
          const hover = Math.sin(state.time * 3.0) * 3.5;
          ctx.save();
          ctx.translate(et.x, GROUND_Y + 4);
          drawSoftShadow(0, -1, 29, 6.4, 0.46);
          if (et.alert > 0) {
            const eg = ctx.createRadialGradient(0, -56 + hover, 6, 0, -56 + hover, 54);
            eg.addColorStop(0, "rgba(116, 224, 232, 0.30)");
            eg.addColorStop(1, "rgba(70, 180, 198, 0)");
            ctx.fillStyle = eg; ctx.beginPath(); ctx.arc(0, -56 + hover, 54, 0, Math.PI * 2); ctx.fill();
          }
          if (eim && eim.complete && eim.naturalWidth > 0) {
            const eh = 96, ew = (eim.naturalWidth / eim.naturalHeight) * eh;
            ctx.drawImage(eim, -ew * 0.5, -eh + hover, ew, eh);
          }
          ctx.restore();
        }
      }

      // Shoggoth
      if (state.chapter === 2 || state.playerX > state.ruinsStartX - 150 || state.shoggothFlash > 0.05 || state.escapeActive || state.sonarPingTimer > 0) {
        const sx = state.shoggothX, by = GROUND_Y + 5;
        const shRate = (state.shoggothStun > 0 || state.shoggothLunging > 0 || state.escapeActive) ? 9.5 : 5.2;
        const shFrame = Math.floor(state.time * shRate) % 4;
        const shImg = bImgs[`shoggoth_${shFrame}`] || bImgs.shoggoth_0;
        ctx.save();
        ctx.translate(sx, by);
        const bx = 1 + Math.sin(state.time * (state.shoggothStun > 0 ? 15 : 3.2)) * 0.045;
        const bz = 1 + Math.cos(state.time * (state.shoggothStun > 0 ? 13 : 2.8)) * 0.04;
        ctx.scale(bx, bz);
        drawSoftShadow(0, -2.5, 48, 10.5, 0.62);
        if (state.hiddenFull && state.shoggothStun <= 0) {
          const dir = state.shoggothPatrolDir;
          const sg = ctx.createLinearGradient(0, -42, dir * 95, -24);
          sg.addColorStop(0, "rgba(225, 48, 38, 0.24)");
          sg.addColorStop(1, "rgba(225, 48, 38, 0)");
          ctx.fillStyle = sg;
          ctx.beginPath();
          ctx.moveTo(0, -48); ctx.lineTo(dir * 95, -62); ctx.lineTo(dir * 95, -6); ctx.lineTo(0, -34);
          ctx.closePath(); ctx.fill();
        }
        if (shImg && shImg.complete && shImg.naturalWidth > 0) {
          const sw = 108, sh = (shImg.naturalHeight / shImg.naturalWidth) * sw;
          ctx.drawImage(shImg, -sw / 2, -sh + 8, sw, sh);
          if (state.shoggothStun > 0 || state.escapeActive || state.sonarPingTimer > 0) {
            ctx.globalCompositeOperation = "lighter";
            const sg = ctx.createRadialGradient(0, -sh * 0.45, 5, 0, -sh * 0.45, 56);
            sg.addColorStop(0, state.shoggothStun > 0 ? "rgba(255, 72, 54, 0.42)" : "rgba(215, 38, 28, 0.26)");
            sg.addColorStop(1, "rgba(255,40,30,0)");
            ctx.fillStyle = sg; ctx.beginPath(); ctx.arc(0, -sh * 0.45, 56, 0, Math.PI * 2); ctx.fill();
          }
        }
        ctx.restore();

        // Abyss radio sonar rings around Shoggoth
        if (state.sonarPingTimer > 0) {
          ctx.save();
          const a = Math.min(0.85, state.sonarPingTimer * 0.45);
          for (let i = 0; i < 2; i++) {
            const r = 24 + ((state.time * 58 + i * 32) % 64);
            ctx.strokeStyle = `rgba(242, 104, 85, ${a * (1 - r / 90)})`;
            ctx.lineWidth = 1.4;
            ctx.beginPath(); ctx.arc(sx, GROUND_Y - 46, r, 0, Math.PI * 2); ctx.stroke();
          }
          ctx.restore();
        }
      }

      // Thrown crimson flares
      for (const fl of state.thrownFlares) {
        ctx.fillStyle = "#521812"; ctx.fillRect(fl.x - 3, fl.y - 1.5, 6, 3);
        ctx.fillStyle = "#ff453a"; ctx.beginPath(); ctx.arc(fl.x + 2, fl.y, 3 + Math.sin(state.time * 32) * 0.9, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = "#fff5ee"; ctx.beginPath(); ctx.arc(fl.x + 2, fl.y, 1.5, 0, Math.PI * 2); ctx.fill();
      }

      // Climbing rope & breath puffs
      ctx.strokeStyle = state.hiddenFull ? "rgba(110, 102, 86, 0.35)" : "rgba(182, 165, 134, 0.58)"; ctx.lineWidth = 1;
      const sag = Math.min(12, Math.abs(state.playerX - state.danforthX) * 0.35);
      ctx.beginPath(); ctx.moveTo(state.danforthX, GROUND_Y - 30);
      ctx.quadraticCurveTo((state.danforthX + state.playerX) * 0.5, GROUND_Y - 24 + sag, state.playerX, GROUND_Y - 30); ctx.stroke();
      for (const b of state.breathPuffs) {
        ctx.fillStyle = `rgba(224, 234, 238, ${Math.max(0, b.alpha * 0.7)})`;
        ctx.beginPath(); ctx.arc(b.x, b.y - 12, b.r * 1.1, 0, Math.PI * 2); ctx.fill();
      }

      // Explorers
      drawExplorer(state.danforthX, state.danforthDir, true);
      drawExplorer(state.playerX, state.playerDir, false);

      // Snow or Chapter II phosphorescent sea motes
      ctx.fillStyle = state.chapter === 2 ? "rgba(156, 236, 240, 0.38)" : "rgba(228, 236, 240, 0.68)";
      for (const s of state.snow) {
        if (s.x < state.cameraX - 10 || s.x > state.cameraX + V_W + 10) continue;
        ctx.beginPath(); ctx.arc(s.x, s.y, s.r * 0.65, 0, Math.PI * 2); ctx.fill();
      }
      for (const rp of state.ripples) {
        ctx.strokeStyle = `rgba(220, 62, 50, ${Math.max(0, rp.alpha)})`; ctx.lineWidth = 1.2;
        ctx.beginPath(); ctx.ellipse(rp.x, rp.y, rp.r, rp.r * 0.25, 0, 0, Math.PI * 2); ctx.stroke();
      }
      for (const bw of state.blastWaves) {
        ctx.save();
        ctx.strokeStyle = `rgba(255, 186, 102, ${Math.max(0, bw.alpha)})`;
        ctx.lineWidth = 3.2;
        ctx.beginPath(); ctx.arc(bw.x, bw.y, bw.r, 0, Math.PI * 2); ctx.stroke();
        ctx.fillStyle = `rgba(255, 128, 52, ${Math.max(0, bw.alpha * 0.22)})`;
        ctx.fill();
        ctx.restore();
      }
      if (state.pipingPulse > 0.05) {
        const ba = Math.min(0.65, state.pipingPulse * 0.38);
        for (let i = 0; i < 4; i++) {
          ctx.strokeStyle = `rgba(155, 212, 224, ${ba * (1 - i * 0.22)})`; ctx.lineWidth = 1.1;
          ctx.beginPath(); ctx.arc(state.pipingOriginX, GROUND_Y - 50, 18 + i * 16 + ((state.time * 42) % 16), Math.PI * 0.65, Math.PI * 1.35); ctx.stroke();
        }
      }
      for (const p of state.particles) { ctx.fillStyle = p.color; ctx.globalAlpha = Math.max(0, p.life); ctx.fillRect(p.x, p.y, p.size, p.size); }
      ctx.globalAlpha = 1;
    }

    function drawSoftShadow(x, y, rx, ry, alpha = 0.42) {
      ctx.save();
      ctx.translate(x, y);
      ctx.scale(1, ry / rx);
      const g = ctx.createRadialGradient(0, 0, rx * 0.12, 0, 0, rx);
      g.addColorStop(0, `rgba(0, 0, 0, ${alpha})`);
      g.addColorStop(0.55, `rgba(0, 0, 0, ${alpha * 0.46})`);
      g.addColorStop(1, "rgba(0, 0, 0, 0)");
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.arc(0, 0, rx, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
    }

    function drawExplorer(x, dir, isDanforth) {
      let key, yBob = 0;
      const panicJitter = (isDanforth && state.danforthPanicked) ? Math.sin(state.time * 42) * 1.1 : 0;
      if (!isDanforth) {
        const moving = state.started && !isMenuPaused() && (keys["a"] || keys["d"] || keys["arrowleft"] || keys["arrowright"]);
        if (state.hurtTimer > 0) key = "dyer_hurt";
        else if (state.swingTimer > 0) key = "dyer_swing";
        else if (state.throwTimer > 0) key = "dyer_throw";
        else if (state.dashTimer > 0) key = "dyer_dash";
        else if (state.sneaking) { key = "dyer_sneak"; if (moving) yBob = Math.abs(Math.sin(state.walkCycle * 1.1)) * -2; }
        else if (moving) key = `dyer_walk_${Math.floor(state.walkCycle * 1.25) % 6}`;
        else key = "dyer_idle";
      } else {
        const dMoving = state.started && !isMenuPaused() && !state.danforthPanicked && Math.abs((state.playerX - state.playerDir * 46) - state.danforthX) > 4.5 && !state.hidden;
        key = dMoving ? `danforth_walk_${Math.floor(state.time * 7.5) % 4}` : "danforth_idle";
      }
      const im = bImgs[key] || bImgs.dyer_idle;

      ctx.save();
      ctx.translate(x + panicJitter, GROUND_Y + 4);
      ctx.scale(dir, 1);
      drawSoftShadow(isDanforth ? -1 : -5, -1.5, 14.5, 3.8, 0.44);

      if (im && im.complete && im.naturalWidth > 0) {
        const eh = isDanforth ? 74 : 78;
        const ew = (im.naturalWidth / im.naturalHeight) * eh;
        if (state.hiddenFull) ctx.filter = "brightness(0.46) contrast(1.08)";
        else if (state.hidden) ctx.filter = "brightness(0.72)";
        else if (!isDanforth && state.hurtTimer > 0) ctx.filter = "brightness(1.25) sepia(0.35)";
        else if (!isDanforth && state.dashTimer > 0) ctx.filter = "brightness(1.22)";
        ctx.drawImage(im, -ew / 2, -eh + yBob, ew, eh);
        ctx.filter = "none";
      }
      if (isDanforth && !state.hiddenFull) {
        const flick = state.danforthPanicked ? (0.14 + Math.random() * 0.24) : (0.30 + Math.sin(state.time * 11) * 0.05);
        const lg = ctx.createRadialGradient(15, -31, 2, 15, -31, 36);
        lg.addColorStop(0, `rgba(255, 182, 88, ${flick})`);
        lg.addColorStop(1, "rgba(255, 140, 50, 0)");
        ctx.fillStyle = lg;
        ctx.beginPath(); ctx.arc(15, -31, 36, 0, Math.PI * 2); ctx.fill();
      }
      if (!isDanforth && state.swingTimer > 0) {
        ctx.strokeStyle = "rgba(232, 244, 248, 0.85)"; ctx.lineWidth = 2.2;
        ctx.beginPath(); ctx.arc(14, -44, 28, -1.05, 0.45); ctx.stroke();
      }
      ctx.restore();
    }

    function drawForegroundParallax() {
      const camCenter = state.cameraX + V_W * 0.5;
      const archImg = bImgs.fg_arch;
      const iceImg = bImgs.fg_ice;

      ctx.save();
      if (state.chapter === 1 && iceImg && iceImg.complete && iceImg.naturalWidth > 0) {
        for (let ax = 260; ax < state.ruinsStartX - 40; ax += 265) {
          const sx = V_W * 0.5 + (ax - camCenter) * 1.22;
          const ih = 54, iw = (iceImg.naturalWidth / iceImg.naturalHeight) * ih;
          if (sx + iw < -20 || sx - iw > V_W + 20) continue;
          ctx.globalAlpha = 0.92;
          ctx.drawImage(iceImg, sx - iw * 0.5, V_H - ih + 10, iw, ih);
        }
      }

      if (archImg && archImg.complete && archImg.naturalWidth > 0) {
        const playerScreenX = state.playerX - state.cameraX;
        const danScreenX = state.danforthX - state.cameraX;
        const startX = state.chapter === 2 ? 220 : (state.ruinsStartX - 24);
        const endX = state.chapter === 2 ? (state.worldW - 120) : (state.gateX - 180);
        for (let ax = startX; ax < endX; ax += 430) {
          const sx = V_W * 0.5 + (ax - camCenter) * 1.22;
          const ah = V_H + 14, aw = (archImg.naturalWidth / archImg.naturalHeight) * ah * 0.72;
          if (sx + aw * 0.6 < -20 || sx - aw * 0.6 > V_W + 20) continue;
          const nearChar = Math.min(Math.abs(sx - playerScreenX), Math.abs(sx - danScreenX));
          const edgeAlpha = nearChar < 95 ? Math.max(0.10, (nearChar - 28) / 67) : 0.94;
          ctx.globalAlpha = Math.max(0.08, Math.min(0.94, edgeAlpha));
          ctx.drawImage(archImg, sx - aw * 0.5, -6, aw, ah);
        }
      }
      ctx.restore();
    }

    function drawVolumetricLighting() {
      const curZone = getCurrentZone(); const inRuins = curZone && curZone.indoor;
      const darkness = inRuins ? (state.hiddenFull ? 0.76 : (state.chapter === 2 ? 0.62 : 0.68)) : 0.16;

      let lampMul = 1;
      const stress = Math.max(
        state.echo > 65 ? (state.echo - 65) / 35 : 0,
        state.sanity < 45 ? (45 - state.sanity) / 45 : 0,
        state.battery < 20 ? (20 - state.battery) / 20 : 0
      );
      if (stress > 0) {
        const wave = Math.sin(state.time * 27) * Math.sin(state.time * 43 + 1.3);
        if (wave > 0.72 - stress * 0.35) lampMul = Math.max(0.18, 1 - stress * 0.82);
        else lampMul = 0.86 + Math.sin(state.time * 19) * 0.14 * stress;
      }

      lightCtx.globalCompositeOperation = "source-over";
      lightCtx.clearRect(0, 0, V_W, V_H);
      lightCtx.fillStyle = `rgba(4, 7, 10, ${darkness})`;
      lightCtx.fillRect(0, 0, V_W, V_H);

      lightCtx.globalCompositeOperation = "destination-out";
      if (state.lampOn && state.battery > 0) {
        const px = state.playerX - state.cameraX + state.playerDir * 6;
        const py = GROUND_Y - (state.sneaking ? 44 : 52);
        const reach = (175 + 20 * lampMul) * state.playerDir;
        const cg = lightCtx.createLinearGradient(px, py, px + reach, py);
        cg.addColorStop(0, `rgba(0,0,0,${(0.98 * lampMul).toFixed(2)})`);
        cg.addColorStop(0.65, `rgba(0,0,0,${(0.68 * lampMul).toFixed(2)})`);
        cg.addColorStop(1, "rgba(0,0,0,0)");
        lightCtx.fillStyle = cg;
        lightCtx.beginPath();
        lightCtx.moveTo(px, py - 5); lightCtx.lineTo(px + reach, py - 68); lightCtx.lineTo(px + reach, py + 76); lightCtx.lineTo(px, py + 5);
        lightCtx.closePath(); lightCtx.fill();

        const hg = lightCtx.createRadialGradient(px, py + 12, 4, px, py + 12, 58);
        hg.addColorStop(0, `rgba(0,0,0,${(0.90 * lampMul).toFixed(2)})`); hg.addColorStop(1, "rgba(0,0,0,0)");
        lightCtx.fillStyle = hg; lightCtx.beginPath(); lightCtx.arc(px, py + 12, 58, 0, Math.PI * 2); lightCtx.fill();
      }

      {
        const dx = state.danforthX - state.cameraX + state.danforthDir * 15;
        const dy = GROUND_Y - 31;
        const dr = state.hiddenFull ? 24 : (state.danforthPanicked ? (48 + Math.random() * 24) : (76 + Math.sin(state.time * 9.5) * 3));
        const dg = lightCtx.createRadialGradient(dx, dy, 4, dx, dy, dr);
        dg.addColorStop(0, state.hiddenFull ? "rgba(0,0,0,0.48)" : "rgba(0,0,0,0.92)");
        dg.addColorStop(0.55, state.hiddenFull ? "rgba(0,0,0,0.18)" : "rgba(0,0,0,0.48)");
        dg.addColorStop(1, "rgba(0,0,0,0)");
        lightCtx.fillStyle = dg; lightCtx.beginPath(); lightCtx.arc(dx, dy, dr, 0, Math.PI * 2); lightCtx.fill();
      }

      // Lit Chapter II Elder Beacons punch wide cyan light halos through the subterranean darkness
      for (const b of state.beacons) {
        if (!b.lit) continue;
        const bx = b.x - state.cameraX, by = GROUND_Y - 72;
        if (bx < -160 || bx > V_W + 160) continue;
        const pulse = 0.90 + Math.sin(state.time * 5.2 + b.x) * 0.10;
        const g = lightCtx.createRadialGradient(bx, by, 10, bx, by, 140 * pulse);
        g.addColorStop(0, "rgba(0,0,0,1)");
        g.addColorStop(0.65, "rgba(0,0,0,0.62)");
        g.addColorStop(1, "rgba(0,0,0,0)");
        lightCtx.fillStyle = g; lightCtx.beginPath(); lightCtx.arc(bx, by, 140 * pulse, 0, Math.PI * 2); lightCtx.fill();
      }

      for (const fl of state.thrownFlares) {
        const fx = fl.x - state.cameraX, fy = fl.y;
        const g = lightCtx.createRadialGradient(fx, fy, 6, fx, fy, 155);
        g.addColorStop(0, "rgba(0,0,0,1)"); g.addColorStop(1, "rgba(0,0,0,0)");
        lightCtx.fillStyle = g; lightCtx.beginPath(); lightCtx.arc(fx, fy, 155, 0, Math.PI * 2); lightCtx.fill();
      }
      for (const bw of state.blastWaves) {
        const bx = bw.x - state.cameraX, by = bw.y;
        const bg = lightCtx.createRadialGradient(bx, by, 8, bx, by, 180);
        bg.addColorStop(0, `rgba(0,0,0,${Math.min(1, bw.alpha * 1.3)})`); bg.addColorStop(1, "rgba(0,0,0,0)");
        lightCtx.fillStyle = bg; lightCtx.beginPath(); lightCtx.arc(bx, by, 180, 0, Math.PI * 2); lightCtx.fill();
      }
      ctx.drawImage(lightCanvas, 0, 0, V_W, V_H);

      // Additive warm amber lantern glow, cyan beacon glow, flare & blast wash
      ctx.save(); ctx.globalCompositeOperation = "lighter";
      if (!state.hiddenFull) {
        const dx = state.danforthX - state.cameraX + state.danforthDir * 15;
        const dy = GROUND_Y - 31;
        const lg = ctx.createRadialGradient(dx, dy, 2, dx, dy, 66);
        lg.addColorStop(0, inRuins ? "rgba(255, 178, 86, 0.22)" : "rgba(255, 178, 86, 0.11)");
        lg.addColorStop(0.5, inRuins ? "rgba(230, 128, 42, 0.10)" : "rgba(230, 128, 42, 0.04)");
        lg.addColorStop(1, "rgba(230, 128, 42, 0)");
        ctx.fillStyle = lg; ctx.fillRect(0, 0, V_W, V_H);
      }
      for (const b of state.beacons) {
        if (!b.lit) continue;
        const bx = b.x - state.cameraX, by = GROUND_Y - 72;
        if (bx < -160 || bx > V_W + 160) continue;
        const pulse = 0.90 + Math.sin(state.time * 5.2 + b.x) * 0.10;
        const bg = ctx.createRadialGradient(bx, by, 6, bx, by, 130 * pulse);
        bg.addColorStop(0, "rgba(148, 248, 244, 0.34)");
        bg.addColorStop(0.45, "rgba(74, 212, 216, 0.16)");
        bg.addColorStop(1, "rgba(40, 160, 175, 0)");
        ctx.fillStyle = bg; ctx.fillRect(0, 0, V_W, V_H);
      }
      for (const fl of state.thrownFlares) {
        const fx = fl.x - state.cameraX, fy = fl.y;
        const fg = ctx.createRadialGradient(fx, fy, 4, fx, fy, 155);
        fg.addColorStop(0, "rgba(255, 195, 180, 0.34)"); fg.addColorStop(0.38, "rgba(220, 48, 38, 0.20)"); fg.addColorStop(1, "rgba(220,48,38,0)");
        ctx.fillStyle = fg; ctx.fillRect(0, 0, V_W, V_H);
      }
      for (const bw of state.blastWaves) {
        const bx = bw.x - state.cameraX, by = bw.y;
        const bg = ctx.createRadialGradient(bx, by, 6, bx, by, 175);
        bg.addColorStop(0, `rgba(255, 224, 156, ${0.45 * bw.alpha})`);
        bg.addColorStop(0.45, `rgba(255, 118, 42, ${0.26 * bw.alpha})`);
        bg.addColorStop(1, "rgba(255, 80, 20, 0)");
        ctx.fillStyle = bg; ctx.fillRect(0, 0, V_W, V_H);
      }
      ctx.restore();

      document.getElementById("damage-flash").style.background = `rgba(201,51,38,${Math.min(0.45, state.hitFlash)})`;
      const frostEl = document.getElementById("frost-overlay");
      if (frostEl) frostEl.style.opacity = Math.max(0, Math.min(0.95, (68 - state.heat) / 62)).toFixed(3);
    }

    function drawFloatTexts(sx, sy) {
      if (!state.floatTexts.length) return;
      ctx.save();
      ctx.font = "bold 6.8px monospace";
      ctx.textAlign = "center";
      ctx.textBaseline = "middle";
      ctx.lineJoin = "round";
      ctx.lineWidth = 2.4;
      for (const f of state.floatTexts) {
        const fx = Math.max(24, Math.min(V_W - 24, f.x - state.cameraX + sx));
        const fy = Math.max(18, f.y + sy);
        const a = Math.max(0, Math.min(1, f.life * 1.25));
        ctx.globalAlpha = a;
        ctx.strokeStyle = "rgba(6, 9, 12, 0.92)";
        ctx.strokeText(f.text, fx, fy);
        ctx.fillStyle = f.color;
        ctx.fillText(f.text, fx, fy);
      }
      ctx.restore();
    }

    function drawPrompts() {
      if (!state.started || isMenuPaused() || state.ended) return;
      let text = null, px = 0, py = 0, style = "warm", critical = false;
      const inCombatAction = state.hurtTimer > 0 || state.hitFlash > 0.08 || state.swingTimer > 0;
      if (state.danforthPanicked && Math.abs(state.playerX - state.danforthX) < 52) {
        text = "[E] Steady Danforth";
        px = state.danforthX - state.cameraX; py = GROUND_Y - 90;
        style = "urgent"; critical = true;
      } else {
        const h = getNearestHotspot(52);
        if (h && !(h.id === "gate" && state.escapeActive) && !(state.escapeActive && (h.kind === "mural" || h.id === "specimen"))) {
          text = `[E] ${h.label}`;
          px = h.x - state.cameraX; py = Math.min(h.y, GROUND_Y - 30) - 58;
        } else {
          const w = state.iceWalls.find(iw => Math.abs(iw.x - state.playerX) < 48);
          if (w) {
            text = state.charges > 0 ? "[C] Blast Ice Wall · [X] Chip" : "[X] Chip Ice Wall";
            px = w.x - state.cameraX; py = GROUND_Y - 102;
          } else if (!state.hidden && !state.escapeActive && !inCombatAction) {
            const a = state.alcoves.find(al => Math.abs(al.x - state.playerX) < 28);
            if (a) {
              text = "[SHIFT + L] Hide in Shadow";
              px = a.x - state.cameraX; py = GROUND_Y - 104;
              style = "stealth";
            }
          }
        }
      }
      if (!text) return;
      ctx.save();
      ctx.font = "5.6px monospace";
      const tw = ctx.measureText(text).width + 10;
      px = Math.max(tw / 2 + 8, Math.min(V_W - tw / 2 - 8, px));
      if (!critical && state.floatTexts.length) {
        ctx.font = "bold 6.8px monospace";
        const collides = state.floatTexts.some(f => {
          const fx = Math.max(24, Math.min(V_W - 24, f.x - state.cameraX));
          const fw = ctx.measureText(f.text).width + 6;
          return Math.abs(fx - px) < (tw + fw) * 0.5 + 6 && Math.abs(f.y - py) < 20;
        });
        if (collides) { ctx.restore(); return; }
        ctx.font = "5.6px monospace";
      }
      ctx.fillStyle = "rgba(22, 18, 14, 0.80)";
      ctx.fillRect(px - tw / 2, py - 5.2, tw, 10.4);
      ctx.strokeStyle = style === "stealth" ? "rgba(158, 200, 216, 0.42)"
        : style === "urgent" ? "rgba(242, 118, 100, 0.52)"
        : "rgba(184, 148, 86, 0.56)";
      ctx.lineWidth = 0.5;
      ctx.strokeRect(px - tw / 2, py - 5.2, tw, 10.4);
      ctx.fillStyle = style === "stealth" ? "rgba(208, 232, 240, 0.92)"
        : style === "urgent" ? "rgba(255, 198, 186, 0.95)"
        : "rgba(236, 230, 216, 0.92)";
      ctx.textAlign = "center"; ctx.textBaseline = "middle";
      ctx.fillText(text, px, py + 0.25);
      ctx.restore();
    }

    function drawPipingCue() {
      if (state.phantom) {
        const px = state.phantom.x - state.cameraX;
        const flicker = 0.72 + Math.sin(state.time * 28) * 0.28;
        const a = Math.sin((state.phantom.life / state.phantom.maxLife) * Math.PI) * 0.34 * flicker;
        const pim = bImgs.elder_0 || bImgs.dyer_idle;
        if (px > -50 && px < V_W + 50 && a > 0.02 && pim && pim.complete && pim.naturalWidth > 0) {
          ctx.save();
          ctx.translate(px, GROUND_Y + 4);
          ctx.scale(state.phantom.dir, 1);
          ctx.globalAlpha = a;
          ctx.filter = "brightness(0.18) sepia(0.35) hue-rotate(155deg) blur(1.2px)";
          const ph = 84, pw = (pim.naturalWidth / pim.naturalHeight) * ph;
          ctx.drawImage(pim, -pw * 0.5, -ph, pw, ph);
          ctx.filter = "none";
          ctx.restore();
        }
      }
      const sonarActive = state.sonarPingTimer > 0.05;
      if ((state.pipingPulse <= 0.06 && !sonarActive) || !state.started || state.ended) return;
      const originX = sonarActive ? state.shoggothX : state.pipingOriginX;
      const sx = originX - state.cameraX;
      if (sx > 18 && sx < V_W - 18) return;
      const onRight = sx >= V_W - 18;
      const edgeX = onRight ? V_W - 6 : 6;
      const cy = GROUND_Y - 58;
      const alpha = sonarActive ? Math.min(0.85, state.sonarPingTimer * 0.45) : Math.min(0.68, state.pipingPulse * 0.40);
      ctx.save();
      for (let i = 0; i < 3; i++) {
        const r = 10 + i * 9 + ((state.time * 28) % 9);
        ctx.strokeStyle = sonarActive
          ? `rgba(242, 104, 85, ${alpha * (1 - i * 0.28)})`
          : `rgba(155, 218, 232, ${alpha * (1 - i * 0.28)})`;
        ctx.lineWidth = sonarActive ? 1.5 : 1.25;
        ctx.beginPath();
        if (onRight) ctx.arc(edgeX, cy, r, Math.PI * 0.68, Math.PI * 1.32);
        else ctx.arc(edgeX, cy, r, -Math.PI * 0.32, Math.PI * 0.32);
        ctx.stroke();
      }
      ctx.restore();
    }

    function render() {
      const sx = state.shake > 0.01 ? (Math.random() - 0.5) * state.shake * 6 : 0;
      const sy = state.shake > 0.01 ? (Math.random() - 0.5) * state.shake * 4 : 0;
      ctx.save();
      ctx.scale(RENDER_SCALE, RENDER_SCALE);
      ctx.save(); ctx.translate(-state.cameraX + sx, sy); drawWorld(); ctx.restore();
      drawForegroundParallax();
      drawVolumetricLighting();
      drawPipingCue();
      drawFloatTexts(sx, sy);
      drawPrompts();
      ctx.restore();
    }
