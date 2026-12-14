// Dibs homepage: the story. Camera, captions, word tiles, the typed field and autoplay.
// The 3D kitchen itself is built and animated by scene.js.
(() => {
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const still = /[?&]still\b/.test(location.search); // for screenshots: no autoplay
  const world = document.getElementById('world');
  const stage = document.getElementById('stage');
  const story = document.getElementById('story');
  if (!world || !story || !window.SpeakerScene) return;
  const fieldEl = document.getElementById('typed');
  const dock = document.getElementById('dock');
  const modeEl = document.getElementById('mode');
  const modeName = document.getElementById('modeName');
  const caps = [...document.querySelectorAll('.cap')];
  const ending = document.getElementById('ending');

  const scene = SpeakerScene.build(world);
  const { LOCK, MOUTH_YOU, MOUTH_THEM, SCREEN, LIDTOP } = scene.anchors;
  const tileLayer = scene.tileLayer, miniField = scene.miniField;

  // ---------- story timing ----------
  // parts: 0 hero, 1 you dictate, 2 they come in, 3 plain dictation, 4 Dibs, 5 nobody stopped, 6 the end
  const CH = [0, 0.06, 0.17, 0.36, 0.56, 0.77, 0.90, 1.0001];
  const chapterAt = (p) => { for (let i = 0; i < CH.length - 1; i++) if (p < CH[i + 1]) return i; return CH.length - 2; };

  // camera: one view per chapter (yaw, pitch, distance, target), held with a slow drift, eased between chapters
  const VIEWS = [
    [-14, -19, 1180, -50, -250, -20],
    [18, -11, 640, -250, -275, 40],
    [-8, -13, 980, -60, -270, -30],
    [52, -12, 600, -230, -262, 40],
    [-18, -15, 900, -120, -270, -10],
    [28, -21, 1080, -110, -240, -20],
    [36, -26, 1300, -120, -220, -10],
  ];
  const ease = (t) => t * t * (3 - 2 * t);
  const BLEND = 0.035;
  function view(i, l) {
    const v = VIEWS[i];
    return { yaw: v[0] + (l - 0.5) * 6, pitch: v[1], dist: v[2] * (1.02 - l * 0.05), tx: v[3], ty: v[4], tz: v[5] };
  }
  function camAt(p) {
    if (reduce) return { yaw: -12, pitch: -16, dist: 1080, tx: -60, ty: -250, tz: -20 };
    for (let i = 1; i < VIEWS.length; i++) {
      const b = CH[i];
      if (p > b - BLEND && p < b + BLEND) {
        const t = ease((p - (b - BLEND)) / (2 * BLEND)), A = view(i - 1, 1), B = view(i, 0);
        const out = {};
        for (const key in A) out[key] = A[key] + (B[key] - A[key]) * t;
        return out;
      }
    }
    const ch = chapterAt(p);
    const lo = ch === 0 ? 0 : CH[ch] + BLEND, hi = Math.min(1, CH[ch + 1]) - (ch === VIEWS.length - 1 ? 0 : BLEND);
    return view(ch, Math.min(1, Math.max(0, (p - lo) / (hi - lo))));
  }

  // ---------- words ----------
  const YOU = 'Look at the login page and find out why the button stays disabled after I enter my password.'.split(' ');
  const THEM = 'What should we cook tonight with rice, spinach, and leftover chicken?'.split(' ');
  let typed = [];        // [{w, who}]
  let yi = 0, ti = 0;    // next word indexes
  let holdUntil = 0;     // pause after a full sentence
  let fieldMode = '';
  const tiles = [];
  let lastYou = 0, lastThem = 0, hitGlow = 0;

  function renderField() {
    const html = typed.map((t) => t.who === 'them' ? `<span class="t">${t.w}</span>` : t.w).join(' ');
    fieldEl.innerHTML = html + '<span class="caret"></span>';
    miniField.innerHTML = html;
  }
  function staticField(ch) {
    if (ch === 1) typed = YOU.slice(0, 9).map((w) => ({ w, who: 'you' }));
    else if (ch === 2 || ch === 3) {
      const mine = (ws) => ws.map((w) => ({ w, who: 'you' })), theirs = (ws) => ws.map((w) => ({ w, who: 'them' }));
      typed = [...mine(YOU.slice(0, 5)), ...theirs(THEM.slice(0, 5)), ...mine(YOU.slice(5, 10)), ...theirs(THEM.slice(5, 8)), ...mine(YOU.slice(10))];
    }
    else typed = YOU.map((w) => ({ w, who: 'you' }));
    renderField();
  }

  function bez(a, c, b, t) { const u = 1 - t; return [0, 1, 2].map((i) => u * u * a[i] + 2 * u * t * c[i] + t * t * b[i]); }
  function spawn(who, now, lockOn) {
    const el = document.createElement('div');
    el.className = 'tile ' + who;
    const word = who === 'you' ? YOU[yi] : THEM[ti];
    el.textContent = word;
    tileLayer.appendChild(el);
    const from = who === 'you' ? MOUTH_YOU : MOUTH_THEM;
    const to = who === 'you' ? SCREEN : LIDTOP;
    const jitter = () => (Math.random() - 0.5) * 50;
    const ctrl = who === 'you'
      ? [(from[0] + to[0]) / 2 + jitter(), Math.min(from[1], to[1]) - 120 + jitter(), from[2] + 60 + jitter()]
      : [(from[0] + to[0]) / 2 + jitter(), Math.min(from[1], to[1]) - 160 + jitter(), (from[2] + to[2]) / 2 + 80 + jitter()];
    const tile = { el, who, word, t0: now, dur: who === 'you' ? 1500 : 1800, from, ctrl, to, bounce: who === 'them' && lockOn, hit: null };
    if (tile.bounce) {
      // find where the path meets the lock
      for (let s = 0; s <= 1; s += 0.01) {
        const q = bez(from, ctrl, to, s);
        if (Math.hypot(q[0] - LOCK.x, q[1] - LOCK.y, q[2] - LOCK.z) <= LOCK.r) {
          const prev = bez(from, ctrl, to, Math.max(0, s - 0.01));
          const n = [q[0] - LOCK.x, q[1] - LOCK.y, q[2] - LOCK.z].map((v) => v / LOCK.r);
          tile.hit = { s, at: q, v: [(q[0] - prev[0]) * 30, (q[1] - prev[1]) * 30, (q[2] - prev[2]) * 30], n };
          break;
        }
      }
    }
    tiles.push(tile);
    if (who === 'you') yi++; else ti = (ti + 1) % THEM.length;
  }

  function updateTiles(now, cam) {
    const bill = `rotateY(${-cam.yaw}deg) rotateX(${-cam.pitch}deg)`;
    for (let i = tiles.length - 1; i >= 0; i--) {
      const tl = tiles[i];
      const s = (now - tl.t0) / tl.dur;
      let pos, sc = 1, op = 1, spin = 0;
      if (tl.hit && s >= tl.hit.s) {
        // bounce off the lock, then fall to the floor
        const T = (now - tl.t0 - tl.hit.s * tl.dur) / 1000;
        if (!tl.flashed) { tl.flashed = true; hitGlow = 1; }
        const n = tl.hit.n, v = tl.hit.v;
        const dot = v[0] * n[0] + v[1] * n[1] + v[2] * n[2];
        const r = v.map((c, k) => (c - 2 * dot * n[k]) * 0.35);
        pos = [tl.hit.at[0] + r[0] * T, Math.min(-8, tl.hit.at[1] + r[1] * T + 900 * T * T), tl.hit.at[2] + r[2] * T];
        spin = T * 220;
        op = Math.max(0, 1 - Math.max(0, T - 0.9) / 0.6);
        sc = 0.92;
        if (T > 1.6) { tl.el.remove(); tiles.splice(i, 1); continue; }
      } else {
        if (s >= 1) {
          if (!tl.bounce) { typed.push({ w: tl.word, who: tl.who }); renderField(); if (tl.who === 'you' && yi >= YOU.length && !holdUntil) holdUntil = now + 2200; }
          tl.el.remove(); tiles.splice(i, 1); continue;
        }
        pos = bez(tl.from, tl.ctrl, tl.to, s);
        sc = s < 0.15 ? 0.55 + s / 0.15 * 0.45 : s > 0.8 ? 1 - (s - 0.8) / 0.2 * 0.8 : 1;
        op = s < 0.08 ? s / 0.08 : 1;
      }
      tl.el.style.opacity = op;
      tl.el.style.transform = `translate3d(${pos[0]}px,${pos[1]}px,${pos[2]}px) ${bill} translate(-50%,-50%) rotate(${spin}deg) scale(${sc})`;
    }
  }

  // ---------- autoplay ----------
  // After the first scroll the story plays to the end by itself. Scrolling, touch or keys take control;
  // a short while after the person stops, it carries on from wherever they are.
  const SECONDS = [0.8, 2.4, 4.4, 5.4, 6.2, 3.6, 2.2];
  const RESUME_AFTER = 2200;
  const auto = { started: false, finished: false, running: false, p: 0, lastSet: -10, userAt: 0, guardUntil: 0, tick: 0 };
  const span = () => story.offsetHeight - innerHeight;
  const yFor = (p) => story.offsetTop + p * span();
  function userMoved() {
    const now = performance.now();
    if (now < auto.guardUntil) return;
    auto.userAt = now;
    auto.running = false;
  }
  addEventListener('wheel', userMoved, { passive: true });
  addEventListener('touchstart', userMoved, { passive: true });
  addEventListener('touchmove', userMoved, { passive: true });
  addEventListener('keydown', (ev) => { if (['ArrowDown', 'ArrowUp', 'PageDown', 'PageUp', 'Home', 'End', ' '].includes(ev.key)) userMoved(); });
  addEventListener('scroll', () => {
    if (Math.abs(scrollY - auto.lastSet) <= 2) return; // our own scroll
    if (!auto.started) {
      if (reduce || still || scrollY < 4 || progress() > 0.5) return;
      auto.started = true;
      auto.running = true;
      auto.p = progress();
      auto.guardUntil = performance.now() + 900;
      return;
    }
    userMoved();
  }, { passive: true });
  function runAuto(now) {
    const dt = Math.min(0.05, auto.tick ? (now - auto.tick) / 1000 : 0);
    auto.tick = now;
    if (!auto.started || auto.finished) return;
    if (!auto.running) {
      if (now - auto.userAt < RESUME_AFTER) return;
      auto.p = progress();
      if (auto.p >= 0.999) { auto.finished = true; return; }
      auto.running = true;
    }
    const ch = chapterAt(auto.p);
    const len = Math.min(1, CH[ch + 1]) - CH[ch];
    auto.p = Math.min(1, auto.p + dt * len / SECONDS[ch]);
    const y = yFor(auto.p);
    auto.lastSet = y;
    scrollTo(0, y);
    if (auto.p >= 1) auto.finished = true;
  }

  // ---------- frame ----------
  const INTRO_MS = 950;
  let pNow = 0, startAt = performance.now(), narrowMode = false;
  function layout() {
    const vw = innerWidth, vh = innerHeight;
    const narrow = vw <= 820;
    narrowMode = narrow;
    const s = narrow ? Math.min(vw / 740, vh / 1000) : Math.min(vw / 1500, vh / 900) * 1.05;
    stage.style.setProperty('--s', s.toFixed(4));
    stage.style.setProperty('--sx', (narrow ? 0 : vw * 0.12) + 'px');
    stage.style.setProperty('--sy', (narrow ? Math.max(vh * 0.11, 430 - vh * 0.42) : 0) + 'px');
  }
  addEventListener('resize', layout); layout();

  function progress() {
    const r = story.getBoundingClientRect();
    return Math.min(1, Math.max(0, -r.top / (r.height - innerHeight)));
  }

  let lastCh = -1;
  function frame(now) {
    requestAnimationFrame(frame);
    runAuto(now);
    const seen = story.getBoundingClientRect();
    if (seen.bottom <= 0 || seen.top >= innerHeight) return;
    const target = progress();
    pNow += (target - pNow) * (reduce ? 1 : 0.12);
    if (Math.abs(target - pNow) < 0.0002) pNow = target;
    const p = pNow;
    const cam = camAt(p);
    if (narrowMode) cam.tx += 110;
    world.style.transform = `translate3d(0px,0px,${-cam.dist}px) rotateX(${cam.pitch}deg) rotateY(${cam.yaw}deg) translate3d(${-cam.tx}px,${-cam.ty}px,${-cam.tz}px)`;

    const intro = reduce ? 1 : Math.min(1, (now - startAt) / INTRO_MS);
    const ch = chapterAt(p);
    if (ch !== lastCh) {
      caps.forEach((c) => c.classList.toggle('on', +c.dataset.c === ch));
      dock.classList.toggle('on', ch >= 1 && ch <= 5);
      if (ending) ending.classList.toggle('on', ch === 6);
      lastCh = ch;
    }
    const lockOn = ch >= 4 && ch <= 6;
    const mode = ch >= 4 ? 'lock' : 'plain';
    if (mode !== fieldMode) {
      fieldMode = mode;
      modeEl.classList.toggle('lock', mode === 'lock');
      fieldEl.classList.toggle('lock', mode === 'lock');
      modeName.textContent = mode === 'lock' ? 'Dibs' : 'Plain dictation';
      typed = []; yi = 0; ti = 0; holdUntil = 0;
      tiles.forEach((t) => t.el.remove()); tiles.length = 0;
      renderField();
    }
    if (reduce && ch !== frame.lastStatic) { frame.lastStatic = ch; staticField(ch); }

    const themIn = reduce ? (p >= CH[2] ? 1 : 0) : ease(Math.min(1, Math.max(0, (p - CH[2] + 0.005) / 0.04)));
    const youTalks = ch >= 1 && ch <= 5;
    const themTalks = ch >= 2 && ch <= 6;
    if (!reduce && intro >= 1) {
      if (holdUntil && now > holdUntil) { typed = []; yi = 0; holdUntil = 0; renderField(); }
      if (youTalks && yi < YOU.length && !holdUntil && now - lastYou > 380) { lastYou = now; spawn('you', now, lockOn); }
      if (themTalks && themIn > 0.9 && now - lastThem > 470) { lastThem = now; spawn('them', now, lockOn); }
    }
    updateTiles(now, cam);

    const lk = reduce ? (lockOn ? 1 : 0) : Math.min(1, Math.max(0, (p - CH[4]) / 0.035));
    hitGlow *= 0.92;
    scene.update({ now, intro, cam, themIn, youTalks, themTalks, lock: lk, hit: hitGlow, screen: (ch >= 1 ? 0.5 : 0.2) + lk * 0.5 });
  }
  renderField();
  requestAnimationFrame(frame);
})();
