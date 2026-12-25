    let audioCtx = null, noiseBuffer = null, windGain = null, windFilter = null;
    let staticGain = null, echoBus = null, masterFilter = null, masterGain = null;

    function rampParam(param, value, timeConstant = 0.04) {
      if (!audioCtx || !param) return;
      param.setTargetAtTime(value, audioCtx.currentTime, timeConstant);
    }

    function initAudio() {
      if (audioCtx) {
        if (audioCtx.state === "suspended") audioCtx.resume();
        return;
      }
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return;
      audioCtx = new AC();
      const size = audioCtx.sampleRate * 2.5;
      noiseBuffer = audioCtx.createBuffer(1, size, audioCtx.sampleRate);
      const d = noiseBuffer.getChannelData(0);
      for (let i = 0; i < size; i++) d[i] = Math.random() * 2 - 1;

      masterGain = audioCtx.createGain();
      masterGain.gain.value = state.muted ? 0 : state.volume;
      masterGain.connect(audioCtx.destination);

      // Master dynamic low-pass filter (muffles acoustics cleanly when hiding inside a shadow alcove)
      masterFilter = audioCtx.createBiquadFilter();
      masterFilter.type = "lowpass";
      masterFilter.frequency.value = 4200;
      masterFilter.Q.value = 0.7;
      masterFilter.connect(masterGain);

      echoBus = audioCtx.createGain(); echoBus.gain.value = 0.85;
      const echoOut = audioCtx.createGain(); echoOut.gain.value = 0.34;
      const d1 = audioCtx.createDelay(1.5); d1.delayTime.value = 0.36;
      const d2 = audioCtx.createDelay(1.5); d2.delayTime.value = 0.64;
      const fb1 = audioCtx.createGain(); fb1.gain.value = 0.46;
      const fb2 = audioCtx.createGain(); fb2.gain.value = 0.40;
      const f1 = audioCtx.createBiquadFilter(); f1.type = "lowpass"; f1.frequency.value = 1400;
      const f2 = audioCtx.createBiquadFilter(); f2.type = "lowpass"; f2.frequency.value = 1050;
      echoBus.connect(d1); echoBus.connect(d2);
      d1.connect(f1); f1.connect(fb1); fb1.connect(d2);
      d2.connect(f2); f2.connect(fb2); fb2.connect(d1);
      f1.connect(echoOut); f2.connect(echoOut); echoOut.connect(masterFilter);

      const ws = audioCtx.createBufferSource(); ws.buffer = noiseBuffer; ws.loop = true;
      windFilter = audioCtx.createBiquadFilter(); windFilter.type = "bandpass"; windFilter.frequency.value = 340; windFilter.Q.value = 3.2;
      windGain = audioCtx.createGain(); windGain.gain.value = state.muted ? 0 : 0.08;
      ws.connect(windFilter); windFilter.connect(windGain); windGain.connect(masterFilter); ws.start();

      const ss = audioCtx.createBufferSource(); ss.buffer = noiseBuffer; ss.loop = true;
      const sf = audioCtx.createBiquadFilter(); sf.type = "highpass"; sf.frequency.value = 980;
      staticGain = audioCtx.createGain(); staticGain.gain.value = 0;
      ss.connect(sf); sf.connect(staticGain); staticGain.connect(masterGain); ss.start();
    }

    function playFootstep(inRuins, isSea, sneaking) {
      if (!audioCtx || !noiseBuffer || state.muted) return;
      const now = audioCtx.currentTime;
      const ns = audioCtx.createBufferSource(); ns.buffer = noiseBuffer;
      const flt = audioCtx.createBiquadFilter();
      const g = audioCtx.createGain();
      const v = sneaking ? 0.018 : 0.042;
      if (isSea) {
        flt.type = "bandpass"; flt.frequency.value = 620 + Math.random() * 140; flt.Q.value = 1.6;
        g.gain.setValueAtTime(v * 0.9, now); g.gain.exponentialRampToValueAtTime(0.001, now + 0.14);
        playTone(110, 0.09, "sine", sneaking ? 0.012 : 0.025, 58, true);
      } else if (inRuins) {
        flt.type = "lowpass"; flt.frequency.value = 540 + Math.random() * 120;
        g.gain.setValueAtTime(v * 0.72, now); g.gain.exponentialRampToValueAtTime(0.001, now + 0.09);
        playTone(135 + Math.random() * 18, 0.08, "triangle", sneaking ? 0.010 : 0.026, 62, true);
      } else {
        flt.type = "bandpass"; flt.frequency.value = 1350 + Math.random() * 380; flt.Q.value = 1.2;
        g.gain.setValueAtTime(v * 0.85, now); g.gain.exponentialRampToValueAtTime(0.001, now + 0.11);
      }
      ns.connect(flt); flt.connect(g); g.connect(masterFilter || audioCtx.destination);
      if (inRuins && echoBus) g.connect(echoBus);
      ns.start(now); ns.stop(now + 0.16);
    }

    function playBiomeAmbience(curZone) {
      if (!audioCtx || state.muted || !curZone) return;
      if (curZone.type === "sea") {
        playTone(98, 2.2, "sine", 0.028, 86, true);
        playDrip(state.playerX + (Math.random() - 0.5) * 340);
      } else if (curZone.archetype) {
        const k = curZone.archetype.key;
        if (k === "specimen") playTone(74, 1.9, "triangle", 0.024, 68, true);
        else if (k === "fissure") { playDrip(state.playerX - 120); setTimeout(() => playDrip(state.playerX + 140), 280); }
        else if (k === "gallery") playTone(460 + Math.random() * 140, 0.35, "sawtooth", 0.014, 190, true);
        else if (k === "vault") playTone(52, 2.4, "sawtooth", 0.018, 44, true);
      }
    }

    function playStoveCrackle(worldX) {
      if (!audioCtx || !noiseBuffer || state.muted) return;
      const now = audioCtx.currentTime;
      const ns = audioCtx.createBufferSource(); ns.buffer = noiseBuffer;
      const bp = audioCtx.createBiquadFilter(); bp.type = "bandpass";
      bp.frequency.value = 1900 + Math.random() * 1400; bp.Q.value = 4.0;
      const g = audioCtx.createGain();
      g.gain.setValueAtTime(0.001, now);
      g.gain.linearRampToValueAtTime(0.022, now + 0.008);
      g.gain.exponentialRampToValueAtTime(0.0005, now + 0.055);
      const sp = createSpatialDest(worldX, 220);
      ns.connect(bp); bp.connect(g); g.connect(sp.node);
      ns.start(now); ns.stop(now + 0.07);
    }

    function playPaperRustle() {
      if (!audioCtx || !noiseBuffer || state.muted) return;
      const now = audioCtx.currentTime;
      const ns = audioCtx.createBufferSource(); ns.buffer = noiseBuffer;
      const bp = audioCtx.createBiquadFilter(); bp.type = "bandpass";
      bp.frequency.setValueAtTime(1650, now); bp.frequency.exponentialRampToValueAtTime(820, now + 0.14); bp.Q.value = 1.4;
      const g = audioCtx.createGain(); g.gain.setValueAtTime(0.001, now);
      g.gain.linearRampToValueAtTime(0.036, now + 0.03); g.gain.exponentialRampToValueAtTime(0.001, now + 0.16);
      ns.connect(bp); bp.connect(g); g.connect(masterGain || audioCtx.destination);
      ns.start(now); ns.stop(now + 0.18);
    }

    const playBrassClick = (pitch = 640) => {
      playTone(pitch, 0.045, "square", 0.024, pitch * 0.65, false);
      playTone(pitch * 1.8, 0.03, "triangle", 0.018, pitch, false);
    };
    const playStoneThud = () => {
      playTone(124, 0.16, "triangle", 0.065, 58, true);
      playTone(68, 0.22, "sine", 0.06, 42, true);
    };
    const playSonarPing = (worldX) => {
      playTone(880, 0.42, "sine", 0.06, 440, true, worldX);
      playTone(1320, 0.22, "triangle", 0.03, 980, true, worldX);
    };
    const playChapterChord = () => {
      playTone(146.8, 2.2, "sine", 0.07, 138.6, true);
      playTone(220.0, 2.0, "triangle", 0.045, 207.6, true);
      playTone(329.6, 1.8, "sine", 0.035, 311.1, true);
    };

    function createSpatialDest(worldX, maxDist = 420) {
      const dest = masterFilter || audioCtx.destination;
      const dist = Math.abs(worldX - state.playerX);
      const atten = Math.max(0.12, 1 - Math.min(1, dist / maxDist) * 0.85);
      if (typeof audioCtx.createStereoPanner === "function") {
        const pan = audioCtx.createStereoPanner();
        pan.pan.value = Math.max(-1, Math.min(1, (worldX - state.playerX) / 240));
        const g = audioCtx.createGain();
        g.gain.value = atten;
        pan.connect(g); g.connect(dest);
        return { node: pan, atten };
      }
      const g = audioCtx.createGain(); g.gain.value = atten; g.connect(dest);
      return { node: g, atten };
    }

    function playTone(freq, dur, type = "sine", vol = 0.08, endFreq = null, useEcho = false, worldX = null) {
      if (!audioCtx || state.muted) return;
      const now = audioCtx.currentTime;
      const o = audioCtx.createOscillator(), g = audioCtx.createGain();
      o.type = type; o.frequency.setValueAtTime(freq, now);
      if (endFreq !== null) o.frequency.exponentialRampToValueAtTime(Math.max(20, endFreq), now + dur);
      g.gain.setValueAtTime(vol, now); g.gain.exponentialRampToValueAtTime(0.001, now + dur);
      const dest = worldX !== null ? createSpatialDest(worldX).node : (masterFilter || audioCtx.destination);
      o.connect(g); g.connect(dest); if (useEcho && echoBus) g.connect(echoBus);
      o.start(now); o.stop(now + dur + 0.04);
    }

    const playSwing = () => playTone(320, 0.12, "triangle", 0.07, 90, false);
    const playHit = () => { playTone(1650, 0.11, "square", 0.06, 480, true); playTone(180, 0.14, "sawtooth", 0.08, 60, true); };
    const playDash = () => playTone(260, 0.18, "triangle", 0.07, 520, false);
    const playDamage = () => playTone(140, 0.28, "sawtooth", 0.12, 42, true);
    const playFlaskUse = () => { playTone(300, 0.14, "sine", 0.06, 440, false); playTone(190, 0.28, "triangle", 0.05, 310, true); };
    const playHeartbeat = () => { playTone(62, 0.11, "sine", 0.11, 34, false); setTimeout(() => playTone(54, 0.13, "sine", 0.09, 30, false), 150); };
    const playDrip = (worldX) => playTone(1180 + Math.random() * 480, 0.09, "sine", 0.025, 520, true, worldX);
    const playGlacierGroan = (worldX) => {
      playTone(62 + Math.random() * 18, 1.35, "sawtooth", 0.028, 38, true, worldX);
      playTone(94, 1.1, "triangle", 0.022, 54, true, worldX);
    };

    const playSlither = (worldX) => {
      if (!audioCtx || !noiseBuffer || state.muted) return;
      const now = audioCtx.currentTime;
      const ns = audioCtx.createBufferSource(); ns.buffer = noiseBuffer;
      const bp = audioCtx.createBiquadFilter(); bp.type = "bandpass"; bp.frequency.setValueAtTime(210, now); bp.frequency.exponentialRampToValueAtTime(110, now + 0.34); bp.Q.value = 2.4;
      const g = audioCtx.createGain(); g.gain.setValueAtTime(0.001, now); g.gain.linearRampToValueAtTime(0.075, now + 0.08); g.gain.exponentialRampToValueAtTime(0.001, now + 0.36);
      const sp = createSpatialDest(worldX, 340);
      ns.connect(bp); bp.connect(g); g.connect(sp.node);
      ns.start(now); ns.stop(now + 0.38);
    };

    const playShiver = () => {
      if (!audioCtx || !noiseBuffer || state.muted) return;
      const now = audioCtx.currentTime;
      const ns = audioCtx.createBufferSource(); ns.buffer = noiseBuffer;
      const bp = audioCtx.createBiquadFilter(); bp.type = "bandpass"; bp.frequency.value = 780; bp.Q.value = 3.2;
      const g = audioCtx.createGain(); g.gain.setValueAtTime(0.001, now); g.gain.linearRampToValueAtTime(0.028, now + 0.06); g.gain.exponentialRampToValueAtTime(0.001, now + 0.24);
      ns.connect(bp); bp.connect(g); g.connect(masterFilter || audioCtx.destination);
      ns.start(now); ns.stop(now + 0.26);
    };

    const playPenguinShriek = (worldX) => {
      playTone(980, 0.28, "sawtooth", 0.07, 1340, true, worldX);
      setTimeout(() => playTone(1240, 0.26, "square", 0.045, 760, true, worldX), 140);
    };

    const playElderHum = (worldX) => {
      playTone(138, 0.85, "triangle", 0.065, 118, true, worldX);
      playTone(207, 0.85, "sine", 0.055, 184, true, worldX);
    };

    function playExplosion() {
      if (!audioCtx || state.muted) return;
      const now = audioCtx.currentTime;
      playTone(95, 0.65, "sawtooth", 0.16, 24, true);
      playTone(58, 0.8, "sine", 0.18, 22, true);
      if (noiseBuffer) {
        const ns = audioCtx.createBufferSource(); ns.buffer = noiseBuffer;
        const flt = audioCtx.createBiquadFilter(); flt.type = "lowpass"; flt.frequency.setValueAtTime(920, now); flt.frequency.exponentialRampToValueAtTime(120, now + 0.75);
        const ng = audioCtx.createGain(); ng.gain.setValueAtTime(0.22, now); ng.gain.exponentialRampToValueAtTime(0.001, now + 0.8);
        ns.connect(flt); flt.connect(ng); ng.connect(masterFilter || audioCtx.destination); if (echoBus) ng.connect(echoBus);
        ns.start(now); ns.stop(now + 0.85);
      }
    }

    function schedulePipeNote(startT, startFreq, endFreq, dur, vol, detune = 0, worldX = null) {
      if (!audioCtx || state.muted) return;
      const o1 = audioCtx.createOscillator(), o2 = audioCtx.createOscillator();
      const vib = audioCtx.createOscillator(), vg = audioCtx.createGain();
      const f = audioCtx.createBiquadFilter(), g = audioCtx.createGain(), m2 = audioCtx.createGain();
      o1.type = "triangle"; o2.type = "sawtooth";
      o1.frequency.setValueAtTime(startFreq, startT); o1.frequency.exponentialRampToValueAtTime(Math.max(40, endFreq), startT + dur);
      o2.frequency.setValueAtTime(startFreq * 1.007, startT); o2.frequency.exponentialRampToValueAtTime(Math.max(40, endFreq * 1.007), startT + dur);
      o1.detune.value = detune; o2.detune.value = detune + 6;
      vib.frequency.value = 5.6; vg.gain.value = startFreq * 0.018;
      vib.connect(vg); vg.connect(o1.frequency); vg.connect(o2.frequency);
      f.type = "bandpass"; f.frequency.setValueAtTime(startFreq * 1.3, startT); f.Q.value = 4.4;
      m2.gain.value = 0.28;
      g.gain.setValueAtTime(0.0001, startT); g.gain.linearRampToValueAtTime(vol, startT + 0.06); g.gain.exponentialRampToValueAtTime(0.0001, startT + dur);
      const dest = worldX !== null ? createSpatialDest(worldX, 560).node : (masterFilter || audioCtx.destination);
      o1.connect(f); o2.connect(m2); m2.connect(f); f.connect(g);
      g.connect(dest); if (echoBus) g.connect(echoBus);
      o1.start(startT); o2.start(startT); vib.start(startT);
      o1.stop(startT + dur + 0.05); o2.stop(startT + dur + 0.05); vib.stop(startT + dur + 0.05);
    }

    function playTekeliLi(variant = "mimic", intensity = 1, worldX = null) {
      if (!audioCtx || state.muted) return;
      const now = audioCtx.currentTime;
      const v = Math.min(0.11, 0.065 * intensity);
      const srcX = worldX !== null ? worldX : Math.min(state.worldW - 24, state.shoggothX);
      state.pipingPulse = variant === "swarm" ? 2.4 : 1.5;
      state.pipingOriginX = srcX;
      if (variant === "beckon") {
        [[0,440,466,0.5],[0.5,554,523,0.6],[1.05,622,587,0.5],[1.55,493,415,0.9]].forEach(([t,a,b,d]) => schedulePipeNote(now+t,a,b,d,v*0.7,0,srcX));
      } else if (variant === "swarm") {
        [523,554,659,740,415].forEach((b,i) => schedulePipeNote(now+i*0.08,b,b*0.62,1.25,v*0.55,(i-2)*14,srcX));
      } else {
        [[0,740,690,0.16],[0.18,660,610,0.18],[0.37,587,495,0.34],[0.72,523,392,0.42],[1.14,415,290,0.65]].forEach(([t,a,b,d]) => {
          schedulePipeNote(now+t,a,b,d,v,0,srcX); schedulePipeNote(now+t+0.02,a*0.5,b*0.5,d*1.1,v*0.35,11,srcX);
        });
      }
    }
