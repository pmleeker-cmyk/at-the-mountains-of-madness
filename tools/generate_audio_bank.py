#!/usr/bin/env python3
"""
Generate 44.1 kHz 16-bit PCM acoustic foley & orchestral audio assets for
Notes from the Northwing into assets/audio/*.wav.

AudioEngine automatically loads every .wav in assets/audio/ over its fallback
procedural synth bank, and any file here can also be replaced directly with
field-recorded CC0/Freesound .wav assets without touching GDScript.
"""

import os
import wave
import numpy as np

SR = 44100
OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")
RNG = np.random.default_rng(1931)


def fft_band(x: np.ndarray, lo: float = 0.0, hi: float = SR * 0.49, slope: float = 2.0) -> np.ndarray:
    n = len(x)
    spec = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    mask = np.ones_like(freqs)
    if lo > 0.0:
        mask *= 1.0 / (1.0 + (lo / np.maximum(freqs, 1e-3)) ** (2.0 * slope))
    if hi < SR * 0.48:
        mask *= 1.0 / (1.0 + (freqs / max(hi, 1.0)) ** (2.0 * slope))
    return np.fft.irfft(spec * mask, n=n)


def pink_noise(n: int) -> np.ndarray:
    w = RNG.standard_normal(n)
    spec = np.fft.rfft(w)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    spec /= np.maximum(freqs, 12.0) ** 0.55
    y = np.fft.irfft(spec, n=n)
    return y / (np.max(np.abs(y)) + 1e-9)


def brown_noise(n: int) -> np.ndarray:
    w = RNG.standard_normal(n)
    spec = np.fft.rfft(w)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    spec /= np.maximum(freqs, 18.0) ** 1.05
    y = np.fft.irfft(spec, n=n)
    return y / (np.max(np.abs(y)) + 1e-9)


def hall_reverb(x: np.ndarray, wet: float = 0.28, decay: float = 0.45) -> np.ndarray:
    """Multi-tap early reflections + exponential diffused tail."""
    tail_len = int(SR * min(1.4, decay * 2.2))
    out = np.zeros(len(x) + tail_len, dtype=np.float64)
    out[:len(x)] += x
    taps = [(0.017, 0.34), (0.029, -0.28), (0.043, 0.24), (0.067, -0.19),
            (0.098, 0.15), (0.141, -0.12), (0.197, 0.09), (0.273, -0.07)]
    for dt, g in taps:
        off = int(dt * SR)
        if off < tail_len:
            out[off:off + len(x)] += x * (g * wet)
    # Soft diffused dark-hall tail
    ir_len = int(SR * decay)
    t_ir = np.linspace(0.0, decay, ir_len, endpoint=False)
    ir = fft_band(RNG.standard_normal(ir_len), 70.0, 2600.0, 1.5) * np.exp(-t_ir * (5.2 / max(decay, 0.1)))
    ir /= (np.linalg.norm(ir) + 1e-9)
    n_fft = 1 << (len(out) + ir_len - 1).bit_length()
    conv = np.fft.irfft(np.fft.rfft(x, n_fft) * np.fft.rfft(ir, n_fft), n_fft)[:len(out)]
    out += conv * (wet * 0.85)
    return out[:len(x) + int(SR * min(0.5, decay))]


def seamless_loop(x: np.ndarray, xfade_sec: float = 0.45) -> np.ndarray:
    """Crossfade tail into head so looping has zero click or energy dip."""
    xf = min(int(SR * xfade_sec), len(x) // 4)
    core = x[:-xf].copy()
    tail = x[-xf:]
    angle = np.linspace(0.0, np.pi * 0.5, xf)
    core[:xf] = core[:xf] * np.sin(angle) + tail * np.cos(angle)
    return core


def modal_body(dur: float, modes: list, excite_ms: float = 6.0) -> np.ndarray:
    n = int(SR * dur)
    t = np.linspace(0.0, dur, n, endpoint=False)
    y = np.zeros(n, dtype=np.float64)
    for freq, amp, damp in modes:
        y += amp * np.sin(2.0 * np.pi * freq * t + RNG.uniform(0, 6.28)) * np.exp(-t * damp)
    # Short mallet/contact transient
    en = min(n, int(SR * excite_ms * 0.001))
    exc = fft_band(RNG.standard_normal(max(en, 64)), 250.0, 4200.0)[:en] * np.hanning(en)
    y[:en] += exc * 0.35
    return y


def bowed_string(dur: float, f0: float, vibrato_hz: float = 4.8, vibrato_cents: float = 11.0, bright: float = 1.0) -> np.ndarray:
    """Rich bowed cello/contrabass tone with warm wooden body formants and bow rosin."""
    n = int(SR * dur)
    t = np.linspace(0.0, dur, n, endpoint=False)
    vib = 2.0 ** ((vibrato_cents / 1200.0) * np.sin(2.0 * np.pi * vibrato_hz * t) * np.clip(t * 2.0, 0.0, 1.0))
    phase = 2.0 * np.pi * np.cumsum(f0 * vib) / SR
    y = np.zeros(n, dtype=np.float64)
    for k in range(1, 14):
        if f0 * k > 7500.0:
            break
        amp = (1.0 / (k ** (1.18 if bright >= 1.0 else 1.45))) * (1.0 + 0.15 * np.sin(k * 1.3))
        y += amp * np.sin(k * phase + RNG.uniform(0, 0.5))
    # Subtle rosin texture
    rosin = fft_band(pink_noise(n), max(f0 * 2.0, 400.0), 4200.0) * 0.06
    y = fft_band(y + rosin, 40.0, 3600.0 * bright, 1.5)
    # Natural bow attack & release
    att = np.clip(t / min(0.35, dur * 0.25), 0.0, 1.0) ** 1.4
    rel = np.clip((dur - t) / min(0.65, dur * 0.35), 0.0, 1.0) ** 1.3
    return y * att * rel


def save_wav(name: str, samples: np.ndarray, peak: float = 0.88) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    s = np.asarray(samples, dtype=np.float64)
    s = s - np.mean(s)
    m = np.max(np.abs(s))
    if m > 1e-9:
        s = s * (peak / m)
    # Soft analog tape saturation ceiling
    s = np.tanh(s * 1.12) / np.tanh(1.12)
    pcm = np.clip(s * 32767.0, -32767, 32767).astype("<i2")
    path = os.path.join(OUT_DIR, f"{name}.wav")
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def build_all() -> None:
    # 1. Katabatic Antarctic wind loop (6.0s seamless)
    n = int(SR * 6.45)
    t = np.linspace(0.0, n / SR, n, endpoint=False)
    sub = fft_band(brown_noise(n), 38.0, 130.0, 2.0) * (0.75 + 0.25 * np.sin(2 * np.pi * t / 6.0))
    howl1 = fft_band(pink_noise(n), 240.0, 520.0, 2.5) * (0.55 + 0.45 * np.sin(2 * np.pi * t / 3.0 + 0.7))
    howl2 = fft_band(pink_noise(n), 560.0, 1050.0, 2.5) * (0.40 + 0.40 * np.sin(2 * np.pi * t / 2.0 + 2.1))
    snow_hiss = fft_band(RNG.standard_normal(n), 2400.0, 6200.0, 1.8) * (0.14 + 0.10 * np.sin(2 * np.pi * t / 1.5))
    save_wav("wind_loop", seamless_loop(sub * 1.15 + howl1 * 0.72 + howl2 * 0.42 + snow_hiss, 0.45), 0.74)

    # 2. Study leaded-window rain loop (5.0s seamless)
    n = int(SR * 5.45)
    bed = fft_band(pink_noise(n), 180.0, 4600.0, 1.6) * 0.45 + fft_band(brown_noise(n), 60.0, 280.0) * 0.30
    drops = np.zeros(n)
    for _ in range(110):
        pos = int(RNG.integers(0, n - 400))
        f = RNG.uniform(950.0, 2600.0)
        td = np.linspace(0, 0.018, int(SR * 0.018), endpoint=False)
        drops[pos:pos + len(td)] += np.sin(2 * np.pi * f * td) * np.exp(-td * 210.0) * RNG.uniform(0.08, 0.28)
    save_wav("amb_rain", seamless_loop(bed + drops, 0.45), 0.68)

    # 3. Study hearth fire loop (5.0s seamless)
    n = int(SR * 5.45)
    t = np.linspace(0.0, n / SR, n, endpoint=False)
    rumble = fft_band(brown_noise(n), 45.0, 180.0, 2.0) * (0.75 + 0.25 * np.sin(2 * np.pi * t * 0.8))
    flame = fft_band(pink_noise(n), 220.0, 1200.0, 1.8) * 0.32
    crackles = np.zeros(n)
    for _ in range(85):
        pos = int(RNG.integers(0, n - 600))
        clen = int(SR * RNG.uniform(0.004, 0.014))
        c = fft_band(RNG.standard_normal(max(clen, 64)), 1400.0, 7200.0)[:clen] * np.exp(-np.linspace(0, 7, clen))
        crackles[pos:pos + clen] += c * RNG.uniform(0.25, 0.95)
    save_wav("amb_fire", seamless_loop(rumble + flame + crackles, 0.45), 0.72)

    # 4. 1931 vacuum-tube shortwave hum (4.0s seamless)
    n = int(SR * 4.35)
    t = np.linspace(0.0, n / SR, n, endpoint=False)
    hum = 0.45 * np.sin(2 * np.pi * 60.0 * t) + 0.28 * np.sin(2 * np.pi * 120.0 * t + 0.4) + 0.12 * np.sin(2 * np.pi * 180.0 * t)
    tube = fft_band(pink_noise(n), 500.0, 3200.0) * 0.16
    save_wav("amb_hum", seamless_loop(hum + tube, 0.35), 0.55)

    # 5. Deep orchestral dread drone loop (shepard_loop, 6.0s seamless)
    n = int(SR * 6.5)
    t = np.linspace(0.0, n / SR, n, endpoint=False)
    drone = (
        bowed_string(n / SR, 55.0, 2.2, 7.0, 0.65) * 0.90
        + bowed_string(n / SR, 58.27, 1.7, 9.0, 0.55) * 0.42  # minor-2nd tension (A1 + Bb1)
        + bowed_string(n / SR, 110.0, 3.1, 10.0, 0.75) * 0.38
    )
    # Slow eerie descending formant breath
    air = fft_band(pink_noise(n), 140.0, 620.0) * (0.14 + 0.10 * np.sin(2 * np.pi * t / 6.0))
    save_wav("shepard_loop", seamless_loop(drone + air, 0.5), 0.68)

    # 6. Snow footstep (dual-stage boot crunch)
    n = int(SR * 0.22)
    t = np.linspace(0, 0.22, n, endpoint=False)
    heel = fft_band(brown_noise(n), 55.0, 240.0) * np.exp(-t * 32.0) * 0.65
    crunch1 = fft_band(RNG.standard_normal(n), 1100.0, 6400.0) * np.exp(-((t - 0.032) / 0.022) ** 2)
    crunch2 = fft_band(RNG.standard_normal(n), 1500.0, 7400.0) * np.exp(-((t - 0.095) / 0.034) ** 2) * 0.78
    # Micro crystalline grains
    grains = (RNG.random(n) > 0.94).astype(np.float64) * RNG.standard_normal(n)
    grains = fft_band(grains, 2200.0, 8500.0) * np.exp(-t * 14.0) * 0.55
    save_wav("step_snow", heel + crunch1 + crunch2 + grains, 0.78)

    # 7. Stone / oak floorboard footstep
    st = modal_body(0.18, [(155, 0.65, 38), (340, 0.48, 52), (760, 0.22, 85)], 5.0)
    grit = fft_band(RNG.standard_normal(len(st)), 1200.0, 4800.0) * np.exp(-np.linspace(0, 14, len(st))) * 0.24
    save_wav("step_stone", hall_reverb(st + grit, 0.18, 0.22), 0.78)

    # 8. Ice footstep
    ic = modal_body(0.20, [(680, 0.35, 32), (1420, 0.30, 45), (2680, 0.22, 65)], 4.0)
    cr = fft_band(RNG.standard_normal(len(ic)), 1800.0, 8200.0) * np.exp(-np.linspace(0, 11, len(ic))) * 0.42
    save_wav("step_ice", hall_reverb(ic + cr, 0.22, 0.25), 0.76)

    # 9. Iron catwalk footstep
    cw = modal_body(0.22, [(240, 0.55, 22), (565, 0.48, 28), (1120, 0.32, 36), (1890, 0.18, 48)], 4.0)
    save_wav("step_catwalk", hall_reverb(cw, 0.25, 0.28), 0.76)

    # 10. Ice-pick swing whoosh
    n = int(SR * 0.22)
    t = np.linspace(0, 0.22, n, endpoint=False)
    env = np.sin(np.pi * np.clip(t / 0.19, 0.0, 1.0)) ** 1.6
    whoosh = fft_band(pink_noise(n), 280.0, 2200.0) * env
    glint = np.sin(2 * np.pi * (1400.0 - 520.0 * t) * t) * np.exp(-t * 28.0) * 0.14
    save_wav("swing", whoosh + glint, 0.78)

    # 11. Visceral hit & impact_thwack
    n = int(SR * 0.28)
    t = np.linspace(0, 0.28, n, endpoint=False)
    thump = np.sin(2 * np.pi * (95.0 * np.exp(-t * 9.0) + 42.0) * t) * np.exp(-t * 16.0)
    crack = fft_band(RNG.standard_normal(n), 500.0, 4400.0) * np.exp(-t * 48.0) * 0.78
    ring = modal_body(0.28, [(920, 0.26, 20), (1680, 0.18, 28)], 3.0)
    save_wav("hit", hall_reverb(thump + crack + ring, 0.22, 0.26), 0.88)
    save_wav("impact_thwack", hall_reverb(thump * 1.15 + crack * 0.95 + ring * 0.45, 0.20, 0.24), 0.88)

    # 12. Damage hit (gut punch + bowed horror scrape)
    n = int(SR * 0.44)
    t = np.linspace(0, 0.44, n, endpoint=False)
    punch = np.sin(2 * np.pi * (110.0 * np.exp(-t * 10.0) + 34.0) * t) * np.exp(-t * 10.0) * 1.1
    scrape = bowed_string(0.44, 155.0, 14.0, 45.0, 1.3) * 0.55 + bowed_string(0.44, 165.0, 11.0, 35.0, 1.3) * 0.45
    slap = fft_band(RNG.standard_normal(n), 300.0, 3200.0) * np.exp(-t * 34.0) * 0.65
    save_wav("damage", hall_reverb(punch + scrape + slap, 0.30, 0.42), 0.90)

    # 13. Magnesium flare strike + fwoosh + hiss
    n = int(SR * 0.68)
    t = np.linspace(0, 0.68, n, endpoint=False)
    snap = fft_band(RNG.standard_normal(n), 1800.0, 9000.0) * np.exp(-t * 140.0) * 1.2
    fwoosh = fft_band(pink_noise(n), 280.0, 2600.0) * np.exp(-((t - 0.055) / 0.045) ** 2) * 0.95
    sizzle = fft_band(RNG.standard_normal(n), 2200.0, 8800.0) * (1.0 - np.exp(-t * 35.0)) * np.exp(-t * 2.8) * 0.58
    save_wav("flare", hall_reverb(snap + fwoosh + sizzle, 0.22, 0.32), 0.86)

    # 14. Blasting charge explosion (sub shockwave + basalt debris)
    n = int(SR * 1.15)
    t = np.linspace(0, 1.15, n, endpoint=False)
    crack = fft_band(RNG.standard_normal(n), 400.0, 6200.0) * np.exp(-t * 55.0) * 1.35
    sub_boom = np.sin(2 * np.pi * (82.0 * np.exp(-t * 5.0) + 28.0) * t) * np.exp(-t * 3.8) * 1.25
    roar = fft_band(brown_noise(n), 40.0, 900.0) * np.exp(-t * 2.6) * 0.95
    debris = np.zeros(n)
    for _ in range(38):
        pos = int(SR * RNG.uniform(0.06, 0.85))
        dl = int(SR * 0.025)
        if pos + dl < n:
            d = fft_band(RNG.standard_normal(max(dl, 64)), 600.0, 4200.0)[:dl] * np.exp(-np.linspace(0, 8, dl))
            debris[pos:pos + dl] += d * RNG.uniform(0.08, 0.32)
    save_wav("explosion", hall_reverb(crack + sub_boom + roar + debris, 0.40, 0.72), 0.92)

    # 15. 1931 Speed Graphic camera flashbulb
    n = int(SR * 0.38)
    t = np.linspace(0, 0.38, n, endpoint=False)
    shutter = modal_body(0.38, [(840, 0.55, 110), (2100, 0.40, 140)], 3.0)
    pop = fft_band(RNG.standard_normal(n), 450.0, 7500.0) * np.exp(-((t - 0.018) / 0.010) ** 2) * 1.25
    whine = np.sin(2 * np.pi * (2450.0 + 1800.0 * (1.0 - np.exp(-t * 5.0))) * t) * np.exp(-t * 9.5) * 0.14
    save_wav("camera_flash", hall_reverb(shutter + pop + whine, 0.24, 0.30), 0.88)

    # 16. Shoggoth / Predator audio telegraph & catwalk lash warning (unmistakable bowed waterphone + sub swell)
    n = int(SR * 0.72)
    t = np.linspace(0, 0.72, n, endpoint=False)
    swell = np.clip(t / 0.32, 0.0, 1.0) ** 1.5 * np.exp(-np.maximum(0.0, t - 0.42) * 5.5)
    # Dissonant waterphone metallic bend + sub-bass rumble
    wp1 = np.sin(2 * np.pi * np.cumsum(490.0 + 290.0 * (t / 0.72) ** 1.4) / SR)
    wp2 = np.sin(2 * np.pi * np.cumsum(523.0 + 365.0 * (t / 0.72) ** 1.6) / SR) * 0.75
    sub_g = bowed_string(0.72, 48.0, 9.0, 32.0, 0.85) * 1.25
    wet_bub = fft_band(pink_noise(n), 200.0, 950.0) * (0.5 + 0.5 * np.sin(2 * np.pi * 16.0 * t)) * swell * 0.45
    save_wav("telegraph", hall_reverb((wp1 + wp2) * 0.42 * swell + sub_g + wet_bub, 0.38, 0.55), 0.90)
    wp3 = np.sin(2 * np.pi * np.cumsum(680.0 + 440.0 * (t / 0.72) ** 1.3) / SR)
    save_wav("lash_warn", hall_reverb((wp3 * 0.55 + wp2 * 0.45) * swell + sub_g * 1.1, 0.40, 0.58), 0.90)

    # 17. Shoggoth clash / lunge roar
    n = int(SR * 1.15)
    t = np.linspace(0, 1.15, n, endpoint=False)
    env = np.clip(t / 0.08, 0.0, 1.0) * np.exp(-t * 2.1)
    roar = (
        bowed_string(1.15, 44.0, 12.0, 55.0, 1.2) * 1.1
        + bowed_string(1.15, 62.0, 8.5, 40.0, 1.1) * 0.85
        + fft_band(pink_noise(n), 120.0, 1450.0) * (0.65 + 0.35 * np.sin(2 * np.pi * 19.0 * t)) * env * 0.95
    )
    save_wav("clash_roar", hall_reverb(roar, 0.45, 0.75), 0.92)

    # 18. Elder Thing five-note haunting piping & leathery wing beat
    n = int(SR * 1.15)
    t = np.linspace(0, 1.15, n, endpoint=False)
    pipe = np.zeros(n)
    notes = [(0.0, 0.24, 392.0), (0.20, 0.24, 415.3), (0.40, 0.24, 349.2), (0.60, 0.26, 311.1), (0.82, 0.32, 293.7)]
    for st_t, dur_n, freq in notes:
        i0 = int(st_t * SR)
        ln = min(n - i0, int(dur_n * SR))
        tn = np.linspace(0, ln / SR, ln, endpoint=False)
        env_n = np.sin(np.pi * tn / (ln / SR)) ** 0.75
        flute = (
            np.sin(2 * np.pi * freq * tn)
            + 0.32 * np.sin(2 * np.pi * freq * 2.0 * tn + 0.4)
            + 0.14 * np.sin(2 * np.pi * freq * 3.0 * tn)
            + fft_band(pink_noise(ln), freq * 1.5, freq * 5.0) * 0.22
        )
        pipe[i0:i0 + ln] += flute * env_n * 0.65
    save_wav("elder", hall_reverb(pipe, 0.48, 0.85), 0.82)

    n = int(SR * 0.55)
    t = np.linspace(0, 0.55, n, endpoint=False)
    wing = fft_band(brown_noise(n), 60.0, 540.0) * (np.sin(np.pi * np.clip(t / 0.48, 0, 1)) ** 1.8)
    save_wav("elder_wing", hall_reverb(wing, 0.30, 0.40), 0.80)

    # 19. Camp stove kettle simmer & kerosene flask
    n = int(SR * 0.85)
    t = np.linspace(0, 0.85, n, endpoint=False)
    env = np.sin(np.pi * t / 0.85) ** 0.6
    hiss = fft_band(pink_noise(n), 900.0, 5200.0) * 0.48 * env
    boil = fft_band(brown_noise(n), 80.0, 320.0) * (0.7 + 0.3 * np.sin(2 * np.pi * 11.0 * t)) * 0.55 * env
    clink = modal_body(0.85, [(1180, 0.18, 22), (2420, 0.12, 34)], 3.0)
    save_wav("kettle_simmer", hiss + boil + clink, 0.72)

    n = int(SR * 0.48)
    t = np.linspace(0, 0.48, n, endpoint=False)
    cork = np.sin(2 * np.pi * (420.0 + 380.0 * t * 14.0) * t) * np.exp(-t * 75.0) * 0.7
    glug = fft_band(pink_noise(n), 280.0, 1100.0) * (0.5 + 0.5 * np.sin(2 * np.pi * 14.0 * t)) * np.exp(-((t - 0.18) / 0.11) ** 2)
    save_wav("flask", cork + glug, 0.78)

    # 20. Realistic chest heartbeat (lub-dub)
    n = int(SR * 0.56)
    t = np.linspace(0, 0.56, n, endpoint=False)
    lub = np.sin(2 * np.pi * (62.0 * np.exp(-t * 14.0) + 32.0) * t) * np.exp(-((t - 0.055) / 0.032) ** 2)
    dub = np.sin(2 * np.pi * (54.0 * np.exp(-np.maximum(0, t - 0.21) * 16.0) + 28.0) * np.maximum(0, t - 0.21)) * np.exp(-((t - 0.24) / 0.028) ** 2) * 0.78
    save_wav("heartbeat", fft_band(lub + dub, 25.0, 160.0, 2.0), 0.86)

    # 21. Headlamp toggle switches
    sw_on = modal_body(0.14, [(1650, 0.55, 85), (3120, 0.35, 110)], 2.5)
    puff = fft_band(pink_noise(len(sw_on)), 700.0, 4200.0) * np.exp(-((np.linspace(0, 0.14, len(sw_on)) - 0.035) / 0.022) ** 2) * 0.35
    save_wav("lamp_on", sw_on + puff, 0.74)
    sw_off = modal_body(0.12, [(1120, 0.55, 95), (2180, 0.30, 120)], 2.5)
    save_wav("lamp_off", sw_off, 0.72)

    # 22. Parchment paper / page turn & antique brass UI click
    n = int(SR * 0.24)
    t = np.linspace(0, 0.24, n, endpoint=False)
    pap = fft_band(pink_noise(n), 800.0, 5400.0, 1.5) * np.sin(np.pi * t / 0.24) ** 1.4
    save_wav("paper", pap, 0.62)
    n2 = int(SR * 0.28)
    t2 = np.linspace(0, 0.28, n2, endpoint=False)
    pt = fft_band(pink_noise(n2), 700.0, 4800.0, 1.5) * (np.exp(-((t2 - 0.09) / 0.055) ** 2) + 0.65 * np.exp(-((t2 - 0.18) / 0.05) ** 2))
    save_wav("page_turn", pt, 0.64)
    br = modal_body(0.13, [(980, 0.50, 46), (1960, 0.28, 62), (2940, 0.14, 80)], 2.0)
    save_wav("brass", br, 0.66)

    # 23. 1931 Dark Academia bowed cello chapter chord (D minor / Phrygian swell)
    ch = (
        bowed_string(2.2, 73.42, 3.8, 8.0, 0.80) * 1.00   # D2 contrabass
        + bowed_string(2.2, 110.0, 4.4, 10.0, 0.85) * 0.72 # A2 cello
        + bowed_string(2.2, 174.61, 5.0, 12.0, 0.90) * 0.56 # F3 cello
        + bowed_string(2.2, 233.08, 4.6, 11.0, 0.75) * 0.28 # Bb3 dark tint
    )
    save_wav("chapter_chord", hall_reverb(ch, 0.45, 0.95), 0.82)

    # 24. Ancient bronze beacon chime
    bc = modal_body(1.4, [(220.0, 0.75, 2.2), (440.0, 0.48, 3.1), (659.3, 0.34, 4.0), (1108.7, 0.18, 5.5)], 5.0)
    save_wav("beacon", hall_reverb(bc, 0.46, 0.90), 0.84)

    # 25. Heavy mahogany campus door open
    n = int(SR * 0.48)
    t = np.linspace(0, 0.48, n, endpoint=False)
    latch = modal_body(0.48, [(1340, 0.45, 95), (2620, 0.25, 115)], 2.5)
    creak = np.sin(2 * np.pi * np.cumsum(165.0 + 42.0 * np.sin(2 * np.pi * 6.5 * t)) / SR) * np.exp(-((t - 0.20) / 0.09) ** 2) * 0.34
    thud = np.sin(2 * np.pi * 84.0 * t) * np.exp(-((t - 0.36) / 0.035) ** 2) * 0.55
    save_wav("door_open", hall_reverb(latch + creak + thud, 0.22, 0.30), 0.76)

    # 26. Dash whoosh
    n = int(SR * 0.22)
    t = np.linspace(0, 0.22, n, endpoint=False)
    d_whoosh = fft_band(pink_noise(n), 180.0, 2600.0) * np.sin(np.pi * t / 0.22) ** 1.2
    d_low = np.sin(2 * np.pi * (140.0 + 95.0 * t * 4.0) * t) * np.exp(-t * 14.0) * 0.32
    save_wav("dash", d_whoosh + d_low, 0.78)

    # 27. 1931 vacuum-tube shortwave radio static loop (3.5s seamless)
    n = int(SR * 3.85)
    t = np.linspace(0.0, n / SR, n, endpoint=False)
    valve_hiss = fft_band(pink_noise(n), 320.0, 5600.0, 1.4) * (0.48 + 0.18 * np.sin(2 * np.pi * t * 1.4))
    het = 0.08 * np.sin(2 * np.pi * (1420.0 + 95.0 * np.sin(2 * np.pi * t / 3.5)) * t)
    sparks = (RNG.random(n) > 0.9965).astype(np.float64) * RNG.standard_normal(n)
    sparks = fft_band(sparks, 900.0, 7200.0) * 0.85
    save_wav("static_loop", seamless_loop(valve_hiss + het + sparks, 0.35), 0.64)

    # 28. Low-sanity chest heartbeat pulse (matches heartbeat_pulse expedition trigger)
    n = int(SR * 0.50)
    t = np.linspace(0, 0.50, n, endpoint=False)
    p_lub = np.sin(2 * np.pi * (64.0 * np.exp(-t * 14.0) + 31.0) * t) * np.exp(-((t - 0.05) / 0.030) ** 2)
    p_dub = np.sin(2 * np.pi * (53.0 * np.exp(-np.maximum(0, t - 0.19) * 16.0) + 27.0) * np.maximum(0, t - 0.19)) * np.exp(-((t - 0.22) / 0.026) ** 2) * 0.80
    save_wav("heartbeat_pulse", fft_band(p_lub + p_dub, 24.0, 165.0, 2.0), 0.86)

    # 29. Carbide headlamp dry sputter & valve cough
    n = int(SR * 0.44)
    t = np.linspace(0, 0.44, n, endpoint=False)
    sp1 = fft_band(pink_noise(n), 850.0, 6800.0) * np.exp(-((t - 0.06) / 0.038) ** 2) * 0.85
    sp2 = fft_band(pink_noise(n), 1100.0, 7400.0) * np.exp(-((t - 0.24) / 0.048) ** 2) * 0.68
    pop_c = modal_body(0.44, [(780, 0.34, 65), (1640, 0.20, 95)], 2.0)
    save_wav("carbide_sputter", sp1 + sp2 + pop_c * 0.45, 0.68)

    # 30. Stregoicavar (Ch. VIII) modal Carpathian wood-flute phrase (D Hungarian minor)
    n = int(SR * 1.75)
    cfl = np.zeros(n)
    fl_notes = [(0.0, 0.58, 587.33), (0.52, 0.56, 698.46), (1.02, 0.68, 880.00)]
    for st_t, dur_n, freq in fl_notes:
        i0 = int(st_t * SR)
        ln = min(n - i0, int(dur_n * SR))
        tn = np.linspace(0, ln / SR, ln, endpoint=False)
        vib = 1.0 + 0.008 * np.sin(2 * np.pi * 5.8 * tn) * np.clip(tn * 3.0, 0.0, 1.0)
        ph = 2 * np.pi * np.cumsum(freq * vib) / SR
        breath = fft_band(pink_noise(ln), freq * 1.4, freq * 4.8) * 0.24
        tone = np.sin(ph) + 0.28 * np.sin(2 * ph + 0.3) + 0.12 * np.sin(3 * ph) + breath
        cfl[i0:i0 + ln] += tone * (np.sin(np.pi * tn / (ln / SR)) ** 0.7) * 0.55
    save_wav("carpathian_flute", hall_reverb(cfl, 0.46, 0.85), 0.72)

    # 31. Dunwich (Ch. VI) Ibn-Ghazi crystalline glass-harmonica shimmer
    n = int(SR * 1.05)
    t = np.linspace(0, 1.05, n, endpoint=False)
    env = np.sin(np.pi * t / 1.05) ** 0.85
    glass = (
        0.50 * np.sin(2 * np.pi * 1760.0 * t)
        + 0.36 * np.sin(2 * np.pi * 2637.0 * t + 0.4)
        + 0.26 * np.sin(2 * np.pi * 3520.0 * t + 1.1)
        + 0.18 * np.sin(2 * np.pi * 4186.0 * t)
    ) * env
    sparkle = fft_band(pink_noise(n), 2800.0, 9200.0) * env * 0.20
    save_wav("ibn_ghazi_shimmer", hall_reverb(glass + sparkle, 0.44, 0.78), 0.74)

    # 32. Commoriom (Ch. VII) sub-glacial singing-bowl & basalt cavern resonance
    comm = (
        bowed_string(1.65, 55.0, 2.4, 8.0, 0.70) * 0.85
        + modal_body(1.65, [(110.0, 0.60, 1.4), (220.5, 0.38, 1.9), (441.2, 0.24, 2.6)], 8.0)
    )
    save_wav("commoriom_resonance", hall_reverb(comm, 0.48, 0.95), 0.76)

    # 33. Stregoicavar (Ch. VIII) cast-iron churchyard midnight bell & ritual frame drum
    bell = modal_body(1.55, [(185.0, 0.82, 1.8), (370.4, 0.48, 2.5), (554.4, 0.35, 3.2), (932.3, 0.20, 4.5), (1480.0, 0.10, 6.5)], 5.0)
    save_wav("stregoicavar_bell", hall_reverb(bell, 0.46, 0.95), 0.82)

    n = int(SR * 0.32)
    t = np.linspace(0, 0.32, n, endpoint=False)
    skin = np.sin(2 * np.pi * (96.0 * np.exp(-t * 7.5) + 48.0) * t) * np.exp(-t * 11.5)
    rim_tap = fft_band(pink_noise(n), 180.0, 1650.0) * np.exp(-t * 46.0) * 0.42
    save_wav("stregoicavar_drum", hall_reverb(skin + rim_tap, 0.26, 0.34), 0.82)

    # 34. Dunwich three-note nocturnal whippoorwill call ("whip-poor-WILL!")
    n = int(SR * 0.66)
    whip = np.zeros(n)
    w_notes = [(0.02, 0.11, 1180.0, 1060.0, 0.65), (0.17, 0.08, 880.0, 840.0, 0.45), (0.28, 0.24, 1020.0, 1520.0, 0.95)]
    for st_t, dur_n, f0, f1, amp_n in w_notes:
        i0 = int(st_t * SR)
        ln = int(dur_n * SR)
        tn = np.linspace(0, dur_n, ln, endpoint=False)
        freq = f0 + (f1 - f0) * (tn / dur_n) ** 1.3
        ph = 2 * np.pi * np.cumsum(freq) / SR
        bird = (np.sin(ph) + 0.22 * np.sin(2 * ph)) * (np.sin(np.pi * tn / dur_n) ** 0.75) * amp_n
        whip[i0:i0 + ln] += bird
    save_wav("whippoorwill", hall_reverb(whip, 0.38, 0.62), 0.72)

    # 35. Innsmouth breaking Atlantic surf swell & katabatic snow-gust + glacial ice creak
    n = int(SR * 1.65)
    t = np.linspace(0, 1.65, n, endpoint=False)
    crest = (np.clip(t / 0.55, 0.0, 1.0) ** 1.4) * np.exp(-np.maximum(0.0, t - 0.50) * 2.1)
    surf = fft_band(brown_noise(n), 45.0, 420.0) * crest * 0.85 + fft_band(pink_noise(n), 450.0, 4200.0) * crest * 0.52
    save_wav("surf_swell", hall_reverb(surf, 0.28, 0.45), 0.74)

    n = int(SR * 1.70)
    t = np.linspace(0, 1.70, n, endpoint=False)
    g_env = np.sin(np.pi * t / 1.70) ** 1.4
    gust = fft_band(pink_noise(n), 180.0, 1450.0) * g_env * 0.78 + fft_band(brown_noise(n), 50.0, 240.0) * g_env * 0.65
    save_wav("gust_whoosh", gust, 0.76)

    n = int(SR * 0.95)
    t = np.linspace(0, 0.95, n, endpoint=False)
    crack_i = fft_band(RNG.standard_normal(n), 900.0, 7200.0) * (np.exp(-t * 48.0) + 0.55 * np.exp(-((t - 0.40) / 0.018) ** 2))
    groan_i = bowed_string(0.95, 78.0, 6.5, 28.0, 0.9) * 0.65 + np.sin(2 * np.pi * np.cumsum(1680.0 - 1080.0 * (t / 0.95)) / SR) * np.exp(-t * 4.2) * 0.22
    save_wav("ice_creak", hall_reverb(crack_i * 0.65 + groan_i, 0.34, 0.52), 0.78)

    # 36. Mythos creature voices: Flying Polyp whistle, Mi-Go vocal buzz, Night-Gaunt wings, Brown Jenkin, Giant Penguin
    n = int(SR * 1.45)
    t = np.linspace(0, 1.45, n, endpoint=False)
    p_freq = 1380.0 + 460.0 * np.sin(2 * np.pi * 1.3 * t) + 140.0 * np.sin(2 * np.pi * 6.2 * t)
    polyp = (0.45 * np.sin(2 * np.pi * np.cumsum(p_freq) / SR) + fft_band(pink_noise(n), 700.0, 3400.0) * 0.55) * (np.sin(np.pi * t / 1.45) ** 1.1)
    save_wav("polyp_whistle", hall_reverb(polyp, 0.44, 0.75), 0.74)

    n = int(SR * 0.92)
    t = np.linspace(0, 0.92, n, endpoint=False)
    m_f0 = 124.0 + 24.0 * np.sin(2 * np.pi * 4.5 * t) + 45.0 * np.floor(t * 5.5) / 5.0
    m_ph = 2 * np.pi * np.cumsum(m_f0) / SR
    migo = sum((1.0 / k) * np.sin(k * m_ph) for k in range(1, 12)) * (0.55 + 0.45 * np.sin(2 * np.pi * 18.0 * t))
    migo = fft_band(migo, 180.0, 2900.0, 1.8) * (np.sin(np.pi * t / 0.92) ** 0.85)
    save_wav("migo_drone", hall_reverb(migo, 0.28, 0.40), 0.74)

    n = int(SR * 0.92)
    t = np.linspace(0, 0.92, n, endpoint=False)
    w_env = np.exp(-((t - 0.16) / 0.095) ** 2) + 0.88 * np.exp(-((t - 0.60) / 0.105) ** 2)
    ng_wing = fft_band(brown_noise(n), 45.0, 480.0) * w_env + fft_band(pink_noise(n), 500.0, 2400.0) * w_env * 0.24
    save_wav("nightgaunt_wing", hall_reverb(ng_wing, 0.26, 0.36), 0.78)

    n = int(SR * 0.58)
    tit = np.zeros(n)
    for j in range(6):
        i0 = int((j * 0.082 + RNG.uniform(0.0, 0.015)) * SR)
        ln = min(n - i0, int(0.055 * SR))
        tn = np.linspace(0, ln / SR, ln, endpoint=False)
        jf = RNG.uniform(2200.0, 3200.0) * (1.0 + 0.28 * tn / 0.055)
        tit[i0:i0 + ln] += (np.sin(2 * np.pi * np.cumsum(jf) / SR) + 0.35 * np.sin(4 * np.pi * np.cumsum(jf) / SR)) * np.sin(np.pi * tn / (ln / SR))
    save_wav("jenkin_titter", hall_reverb(tit, 0.22, 0.28), 0.70)

    n = int(SR * 0.36)
    skit = np.zeros(n)
    for k in range(9):
        i0 = int((k * 0.035 + RNG.uniform(0.0, 0.006)) * SR)
        ln = min(n - i0, int(0.016 * SR))
        skit[i0:i0 + ln] += fft_band(RNG.standard_normal(max(ln, 64)), 1400.0, 7800.0)[:ln] * np.hanning(ln) * RNG.uniform(0.5, 1.0)
    save_wav("jenkin_skitter", skit, 0.70)

    n = int(SR * 0.38)
    t = np.linspace(0, 0.38, n, endpoint=False)
    p_f = 520.0 + 240.0 * np.sin(np.pi * t / 0.38) + 28.0 * np.sin(2 * np.pi * 24.0 * t)
    peng = sum((0.7 ** k) * np.sin(k * 2 * np.pi * np.cumsum(p_f) / SR) for k in range(1, 7))
    peng = fft_band(peng, 280.0, 2800.0) * (np.sin(np.pi * t / 0.38) ** 0.9)
    save_wav("penguin", hall_reverb(peng, 0.32, 0.45), 0.72)

    # 37. Biome footsteps: wet Innsmouth wharf plank, Dunwich dry autumn leaves, Commoriom obsidian, Stregoicavar shale, sea splash
    wh = modal_body(0.20, [(135, 0.68, 30), (285, 0.45, 42), (610, 0.22, 65)], 5.0)
    splash = fft_band(pink_noise(len(wh)), 900.0, 5600.0) * np.exp(-np.linspace(0, 11, len(wh))) * 0.28
    save_wav("step_wharf", hall_reverb(wh + splash, 0.20, 0.24), 0.76)

    n = int(SR * 0.20)
    t = np.linspace(0, 0.20, n, endpoint=False)
    lf = fft_band(RNG.standard_normal(n), 1400.0, 8600.0) * (np.exp(-((t - 0.03) / 0.024) ** 2) + 0.75 * np.exp(-((t - 0.09) / 0.032) ** 2))
    crinkle = ((RNG.random(n) > 0.91).astype(np.float64) * RNG.standard_normal(n))
    crinkle = fft_band(crinkle, 2400.0, 9200.0) * np.exp(-t * 13.0) * 0.70
    save_wav("step_leaves", lf + crinkle, 0.74)

    ob = modal_body(0.16, [(190, 0.55, 42), (980, 0.38, 55), (2140, 0.26, 75)], 3.5)
    save_wav("step_obsidian", hall_reverb(ob, 0.26, 0.30), 0.76)

    sh = modal_body(0.18, [(240, 0.50, 40), (620, 0.35, 55)], 4.0)
    sh_grit = fft_band(RNG.standard_normal(len(sh)), 1600.0, 7400.0) * np.exp(-np.linspace(0, 12, len(sh))) * 0.48
    save_wav("step_shale", hall_reverb(sh + sh_grit, 0.18, 0.22), 0.76)

    n = int(SR * 0.22)
    t = np.linspace(0, 0.22, n, endpoint=False)
    sea_st = fft_band(pink_noise(n), 350.0, 5400.0) * np.exp(-t * 16.0) + np.sin(2 * np.pi * (120.0 - 45.0 * t * 4.0) * t) * np.exp(-t * 24.0) * 0.45
    save_wav("step_sea", hall_reverb(sea_st, 0.24, 0.28), 0.74)

    # 38. Apparatus & traversal foley: shortwave radio tune, bulkhead lever clank, ice-pick mantle bite, workbench craft, sonar ping
    n = int(SR * 0.68)
    t = np.linspace(0, 0.68, n, endpoint=False)
    r_stat = fft_band(pink_noise(n), 450.0, 4800.0) * np.sin(np.pi * t / 0.68) * 0.42
    r_het = np.sin(2 * np.pi * np.cumsum(2400.0 - 1820.0 * (t / 0.68) ** 0.85) / SR) * np.sin(np.pi * t / 0.68) * 0.34
    morse = np.zeros(n)
    for b_i in range(4):
        i0 = int((0.26 + b_i * 0.08) * SR)
        ln = int(0.032 * SR)
        morse[i0:i0 + ln] += np.sin(2 * np.pi * 840.0 * np.linspace(0, 0.032, ln, endpoint=False)) * np.hanning(ln) * 0.38
    save_wav("radio_tune", r_stat + r_het + morse, 0.70)

    lv = modal_body(0.38, [(132, 0.72, 16), (385, 0.52, 24), (890, 0.36, 34), (1740, 0.22, 48)], 5.0)
    save_wav("lever_clank", hall_reverb(lv, 0.28, 0.36), 0.82)

    mp = modal_body(0.18, [(1380, 0.52, 45), (2640, 0.36, 62)], 3.0)
    mp_chip = fft_band(RNG.standard_normal(len(mp)), 1800.0, 8400.0) * np.exp(-np.linspace(0, 16, len(mp))) * 0.45
    save_wav("mantle_pick", hall_reverb(mp + mp_chip, 0.20, 0.24), 0.78)

    wc1 = modal_body(0.40, [(1180, 0.55, 38), (2360, 0.32, 52)], 3.0)
    wc2 = np.roll(modal_body(0.40, [(1540, 0.50, 42), (3080, 0.28, 58)], 3.0), int(0.13 * SR))
    wc2[:int(0.13 * SR)] = 0.0
    save_wav("workbench_craft", hall_reverb(wc1 + wc2, 0.18, 0.22), 0.76)

    sn = modal_body(0.55, [(880.0, 0.78, 5.5), (1760.0, 0.24, 8.5)], 3.0)
    save_wav("sonar", hall_reverb(sn, 0.48, 0.82), 0.76)

    print(f"Generated {len([f for f in os.listdir(OUT_DIR) if f.endswith('.wav')])} WAV files in {OUT_DIR}")


if __name__ == "__main__":
    build_all()
