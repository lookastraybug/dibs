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
  const { LOCK, MOUTH_YOU, MOUTH_THEM, SCREEN, LIDTOP, SURFACES } = scene.anchors;
  const tileLayer = scene.tileLayer, miniField = scene.miniField;

  // ---------- story timing ----------
  // parts: 0 hero, 1 you dictate, 2 they come in, 3 plain dictation, 4 Dibs, 5 nobody stopped, 6 the end
  const CH = [0, 0.06, 0.15, 0.29, 0.45, 0.72, 0.88, 1.0001];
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
  const YOU = 'Look at the login page and find out why the button stays disabled after I enter my password. It started after the last update.'.split(' ');
  const THEM = 'What should we cook tonight with rice, spinach, and leftover chicken?'.split(' ');
  let typed = [];        // [{w, who}]
  let yi = 0, ti = 0;    // next word indexes
  let fieldMode = '';
  const tiles = [];
  let lastYou = 0, lastThem = 0, hitGlow = 0;

  function renderField() {
    const html = typed.map((t) => t.who === 'them' ? `<span class="t">${t.w}</span>` : t.w).join(' ');
    fieldEl.innerHTML = `<div class="tx">${html}<span class="caret"></span></div>`;
    const tx = fieldEl.firstChild;
    tx.scrollTop = tx.scrollHeight;
    tx.classList.toggle('over', tx.scrollHeight > tx.clientHeight + 1);
    miniField.innerHTML = html;
    miniField.scrollTop = miniField.scrollHeight;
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
          const k = 1 / 0.01 / (tile.dur / 1000);
          tile.hit = { s, at: q, v: [(q[0] - prev[0]) * k, (q[1] - prev[1]) * k, (q[2] - prev[2]) * k], n };
          break;
        }
      }
    }
    tiles.push(tile);
    if (who === 'you') yi++; else ti = (ti + 1) % THEM.length;
  }

  // a word that bounced off the lock falls, bounces off the dome and lands on whatever is under it, then lies flat
  const G = 1500, HALF = 16;
  function surfaceUnder(x, z, bottom) {
    for (const [x0, x1, z0, z1, y] of SURFACES) if (x > x0 && x < x1 && z > z0 && z < z1 && bottom <= y + 2) return y;
    return 0;
  }
  function physics(tl, dt, now) {
    const P = tl.phys;
    if (!P.rest) {
      P.v[1] += G * dt;
      const before = P.p[1] + HALF;
      for (let k = 0; k < 3; k++) P.p[k] += P.v[k] * dt;
      // the dome
      const d = [P.p[0] - LOCK.x, P.p[1] - LOCK.y, P.p[2] - LOCK.z], dist = Math.hypot(d[0], d[1], d[2]);
      if (dist < LOCK.r + 8 && P.p[1] < 0) {
        const n = d.map((c) => c / dist), vn = P.v[0] * n[0] + P.v[1] * n[1] + P.v[2] * n[2];
        for (let k = 0; k < 3; k++) P.p[k] = LOCK[['x', 'y', 'z'][k]] + n[k] * (LOCK.r + 8);
        if (vn < 0) for (let k = 0; k < 3; k++) P.v[k] += (-1.5 * vn + 60) * n[k];
        hitGlow = Math.max(hitGlow, 0.35);
      }
      // the walls of the box
      if (P.p[2] < -384) { P.p[2] = -384; P.v[2] = Math.abs(P.v[2]) * 0.4; }
      if (P.p[2] > 384) { P.p[2] = 384; P.v[2] = -Math.abs(P.v[2]) * 0.4; }
      if (Math.abs(P.p[0]) > 680) { P.p[0] = Math.sign(P.p[0]) * 680; P.v[0] *= -0.4; }
      // what is underneath
      const top = surfaceUnder(P.p[0], P.p[2], before);
      if (P.p[1] + HALF >= top) {
        P.p[1] = top - HALF;
        P.v[1] = -P.v[1] * 0.32; P.v[0] *= 0.55; P.v[2] *= 0.55;
        if (Math.abs(P.v[1]) < 90) { P.rest = true; P.restAt = now; P.top = top; P.spin = ((P.spin % 360) + 540) % 360 - 180; }
      }
      P.spin += P.spinV * dt;
    } else {
      P.flat = Math.min(1, (now - P.restAt) / 260);
    }
  }

  let lastTick = 0;
  function updateTiles(now, cam) {
    const dt = Math.min(0.05, lastTick ? (now - lastTick) / 1000 : 0);
    lastTick = now;
    const bill = `rotateY(${-cam.yaw}deg) rotateX(${-cam.pitch}deg)`;
    for (let i = tiles.length - 1; i >= 0; i--) {
      const tl = tiles[i];
      const s = (now - tl.t0) / tl.dur;
      let pos, sc = 1, op = 1, spin = 0, orient = bill;
      if (tl.hit && s >= tl.hit.s) {
        if (!tl.phys) {
          hitGlow = 1;
          const n = tl.hit.n, v = tl.hit.v;
          const dot = v[0] * n[0] + v[1] * n[1] + v[2] * n[2];
          // bounce off and away from the dome
          const r = v.map((c, k) => (c - 2 * dot * n[k]) * 0.45 + n[k] * 260);
          r[1] -= 120;
          tl.phys = { p: tl.hit.at.slice(), v: r, rest: false, flat: 0, spin: 0, spinV: (Math.random() < 0.5 ? -1 : 1) * (160 + Math.random() * 160), lie: (Math.random() - 0.5) * 40 };
        }
        physics(tl, dt, now);
        const P = tl.phys, f = P.flat * P.flat * (3 - 2 * P.flat);
        pos = [P.p[0], P.rest ? P.top - HALF + (HALF - 1.5) * f : P.p[1], P.p[2]];
        spin = P.rest ? P.spin + (P.lie - P.spin) * f : P.spin;
        orient = `rotateY(${-cam.yaw}deg) rotateX(${(-cam.pitch * (1 - f) + 90 * f).toFixed(2)}deg)`;
        sc = 0.92;
        const restFor = P.rest ? (now - P.restAt) / 1000 : 0, life = (now - tl.t0) / 1000 - tl.hit.s * tl.dur / 1000;
        op = Math.max(0, 1 - Math.max(0, restFor - 1.1, life - 3) / 0.5);
        if (op <= 0) { tl.el.remove(); tiles.splice(i, 1); continue; }
      } else {
        if (s >= 1) {
          if (!tl.bounce) { typed.push({ w: tl.word, who: tl.who }); renderField(); }
          tl.el.remove(); tiles.splice(i, 1); continue;
        }
        pos = bez(tl.from, tl.ctrl, tl.to, s);
        sc = s < 0.15 ? 0.55 + s / 0.15 * 0.45 : s > 0.8 ? 1 - (s - 0.8) / 0.2 * 0.8 : 1;
        op = s < 0.08 ? s / 0.08 : 1;
      }
      tl.el.style.opacity = op;
      tl.el.style.transform = `translate3d(${pos[0]}px,${pos[1]}px,${pos[2]}px) ${orient} translate(-50%,-50%) rotate(${spin}deg) scale(${sc})`;
    }
  }

  // ---------- autoplay ----------
  // After the first scroll the story plays to the end by itself. Scrolling, touch or keys take control;
  // a short while after the person stops, it carries on from wherever they are.
  const SECONDS = [0.8, 2.2, 3.0, 3.6, 6.4, 3.6, 2.2];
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
    const dt = Math.min(0.1, auto.tick ? (now - auto.tick) / 1000 : 0);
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
      typed = []; yi = 0; ti = 0;
      tiles.forEach((t) => t.el.remove()); tiles.length = 0;
      renderField();
    }
    if (reduce && ch !== frame.lastStatic) { frame.lastStatic = ch; staticField(ch); }

    const themIn = reduce ? (p >= CH[2] ? 1 : 0) : ease(Math.min(1, Math.max(0, (p - CH[2] + 0.005) / 0.04)));
    const youTalks = ch >= 1 && ch <= 5;
    const themTalks = ch >= 2 && ch <= 6;
    if (!reduce && intro >= 1) {
      if (youTalks && yi < YOU.length && now - lastYou > 380) { lastYou = now; spawn('you', now, lockOn); }
      if (themTalks && themIn > 0.9 && now - lastThem > 470) { lastThem = now; spawn('them', now, lockOn); }
    }
    updateTiles(now, cam);

    const lk = reduce ? (lockOn ? 1 : 0) : Math.min(1, Math.max(0, (p - CH[4]) / 0.035));
    hitGlow *= 0.92;
    scene.update({ now, intro, cam, themIn, youTalks: youTalks && (reduce || yi < YOU.length), themTalks, lock: lk, hit: hitGlow, screen: (ch >= 1 ? 0.5 : 0.2) + lk * 0.5 });
  }
  renderField();
  requestAnimationFrame(frame);

  // glass buttons: the light inside follows the pointer
  document.querySelectorAll('.button').forEach((el) => {
    el.addEventListener('pointermove', (e) => {
      const r = el.getBoundingClientRect();
      el.style.setProperty('--mx', `${e.clientX - r.left}px`);
      el.style.setProperty('--my', `${e.clientY - r.top}px`);
    });
    el.addEventListener('pointerleave', () => { el.style.removeProperty('--mx'); el.style.removeProperty('--my'); });
  });
})();
