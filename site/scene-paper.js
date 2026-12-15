// Dibs scene: Paper 3D. The pop-up paper kitchen from the current site (scene.js), driven by the shared story engine.
(() => {
  const ease = (t) => t * t * (3 - 2 * t);
  const VIEWS = [ // yaw, pitch, dist, look-at x y z: one camera per step, then a wide one to end on
    [18, -11, 640, -250, -275, 40],
    [-8, -13, 980, -60, -270, -30],
    [52, -12, 600, -230, -262, 40],
    [-18, -15, 900, -120, -270, -10],
    [28, -21, 1080, -110, -240, -20],
  ];
  const BLEND = 0.8, G = 1500, HALF = 16;

  window.DibsScenes.paper = (stage, opt) => {
    stage.innerHTML = '<div class="stage3d"><div class="world"></div></div>';
    const world = stage.querySelector('.world');
    const scene = window.SpeakerScene.build(world);
    const { LOCK, MOUTH_YOU, MOUTH_THEM, SCREEN, LIDTOP, SURFACES } = scene.anchors;
    const tileLayer = scene.tileLayer, tiles = [];
    let hitGlow = 0, seed = 11;
    const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
    const bez = (a, c, b, t) => { const u = 1 - t; return [0, 1, 2].map((i) => u * u * a[i] + 2 * u * t * c[i] + t * t * b[i]); };

    function view(i, l) { const v = VIEWS[i]; return { yaw: v[0] + (l - 0.5) * 6, pitch: v[1], dist: v[2] * (1.02 - l * 0.05), tx: v[3], ty: v[4], tz: v[5] }; }
    function camAt(t, cuts) {
      if (opt.reduce) return { yaw: -12, pitch: -16, dist: 1080, tx: -60, ty: -250, tz: -20 };
      for (let i = 1; i < VIEWS.length; i++) {
        const b = cuts[i];
        if (t > b - BLEND && t < b + BLEND) {
          const k = ease((t - (b - BLEND)) / (2 * BLEND)), A = view(i - 1, 1), B = view(i, 0), out = {};
          for (const key in A) out[key] = A[key] + (B[key] - A[key]) * k;
          return out;
        }
      }
      let i = 0; while (i < VIEWS.length - 1 && t >= cuts[i + 1]) i++;
      const lo = i === 0 ? 0 : cuts[i] + BLEND, hi = cuts[i + 1] - (i === VIEWS.length - 1 ? 0 : BLEND);
      return view(i, Math.min(1, Math.max(0, (t - lo) / (hi - lo))));
    }

    function say(ev) {
      const el = document.createElement('div');
      el.className = 'tile ' + ev.who;
      el.textContent = ev.word;
      tileLayer.appendChild(el);
      const from = ev.who === 'you' ? MOUTH_YOU : MOUTH_THEM, to = ev.who === 'you' ? SCREEN : LIDTOP;
      const jit = () => (rnd() - 0.5) * 50;
      const ctrl = ev.who === 'you'
        ? [(from[0] + to[0]) / 2 + jit(), Math.min(from[1], to[1]) - 120 + jit(), from[2] + 60 + jit()]
        : [(from[0] + to[0]) / 2 + jit(), Math.min(from[1], to[1]) - 160 + jit(), (from[2] + to[2]) / 2 + 80 + jit()];
      const tile = { el, ev, from, ctrl, to, hit: null, phys: null };
      if (ev.bounce) {
        for (let s = 0; s <= 1; s += 0.01) {
          const q = bez(from, ctrl, to, s);
          if (Math.hypot(q[0] - LOCK.x, q[1] - LOCK.y, q[2] - LOCK.z) <= LOCK.r) {
            const prev = bez(from, ctrl, to, Math.max(0, s - 0.01)), k = 1 / 0.01 / ev.fly;
            tile.hit = { s, at: q, v: [0, 1, 2].map((i) => (q[i] - prev[i]) * k), n: [q[0] - LOCK.x, q[1] - LOCK.y, q[2] - LOCK.z].map((v) => v / LOCK.r) };
            break;
          }
        }
      }
      tiles.push(tile);
    }
    function surfaceUnder(x, z, bottom) {
      for (const [x0, x1, z0, z1, y] of SURFACES) if (x > x0 && x < x1 && z > z0 && z < z1 && bottom <= y + 2) return y;
      return 0;
    }
    function physics(P, dt, t) {
      if (P.rest || dt <= 0) return;
      P.v[1] += G * dt;
      const before = P.p[1] + HALF;
      for (let k = 0; k < 3; k++) P.p[k] += P.v[k] * dt;
      const d = [P.p[0] - LOCK.x, P.p[1] - LOCK.y, P.p[2] - LOCK.z], dist = Math.hypot(d[0], d[1], d[2]);
      if (dist < LOCK.r + 8 && P.p[1] < 0) {
        const n = d.map((c) => c / dist), vn = P.v[0] * n[0] + P.v[1] * n[1] + P.v[2] * n[2], C = [LOCK.x, LOCK.y, LOCK.z];
        for (let k = 0; k < 3; k++) P.p[k] = C[k] + n[k] * (LOCK.r + 8);
        if (vn < 0) for (let k = 0; k < 3; k++) P.v[k] += (-1.5 * vn + 60) * n[k];
        hitGlow = Math.max(hitGlow, 0.35);
      }
      if (P.p[2] < -384) { P.p[2] = -384; P.v[2] = Math.abs(P.v[2]) * 0.4; }
      if (P.p[2] > 384) { P.p[2] = 384; P.v[2] = -Math.abs(P.v[2]) * 0.4; }
      if (Math.abs(P.p[0]) > 680) { P.p[0] = Math.sign(P.p[0]) * 680; P.v[0] *= -0.4; }
      const top = surfaceUnder(P.p[0], P.p[2], before);
      if (P.p[1] + HALF >= top) {
        P.p[1] = top - HALF; P.v[1] = -P.v[1] * 0.32; P.v[0] *= 0.55; P.v[2] *= 0.55;
        if (Math.abs(P.v[1]) < 90) { P.rest = true; P.restAt = t; P.top = top; P.spin = ((P.spin % 360) + 540) % 360 - 180; }
      }
      P.spin += P.spinV * dt;
    }
    function updateTiles(t, dt, cam) {
      const bill = `rotateY(${-cam.yaw}deg) rotateX(${-cam.pitch}deg)`;
      for (let i = tiles.length - 1; i >= 0; i--) {
        const tl = tiles[i], s = (t - tl.ev.t) / tl.ev.fly;
        let pos, sc = 1, op = 1, spin = 0, orient = bill;
        if (tl.hit && s >= tl.hit.s) {
          if (!tl.phys) {
            hitGlow = 1;
            const n = tl.hit.n, v = tl.hit.v, dot = v[0] * n[0] + v[1] * n[1] + v[2] * n[2];
            const r = v.map((c, k) => (c - 2 * dot * n[k]) * 0.45 + n[k] * 260);
            r[1] -= 120;
            tl.phys = { p: tl.hit.at.slice(), v: r, rest: false, born: t, spin: 0, spinV: (rnd() < 0.5 ? -1 : 1) * (160 + rnd() * 160), lie: (rnd() - 0.5) * 40 };
          }
          const P = tl.phys;
          physics(P, dt, t);
          const flat = P.rest ? Math.min(1, (t - P.restAt) / 0.26) : 0, f = flat * flat * (3 - 2 * flat);
          pos = [P.p[0], P.rest ? P.top - HALF + (HALF - 1.5) * f : P.p[1], P.p[2]];
          spin = P.rest ? P.spin + (P.lie - P.spin) * f : P.spin;
          orient = `rotateY(${-cam.yaw}deg) rotateX(${(-cam.pitch * (1 - f) + 90 * f).toFixed(2)}deg)`;
          sc = 0.92;
          op = Math.max(0, 1 - Math.max(0, (P.rest ? t - P.restAt : 0) - 1.1, t - P.born - 3) / 0.5);
          if (op <= 0) { tl.el.remove(); tiles.splice(i, 1); continue; }
        } else {
          if (s >= 1) { tl.el.remove(); tiles.splice(i, 1); continue; }
          pos = bez(tl.from, tl.ctrl, tl.to, Math.max(0, s));
          sc = s < 0.15 ? 0.55 + (s / 0.15) * 0.45 : s > 0.8 ? 1 - ((s - 0.8) / 0.2) * 0.8 : 1;
          op = s < 0.08 ? Math.max(0, s / 0.08) : 1;
        }
        tl.el.style.opacity = op;
        tl.el.style.transform = `translate3d(${pos[0]}px,${pos[1]}px,${pos[2]}px) ${orient} translate(-50%,-50%) rotate(${spin}deg) scale(${sc})`;
      }
    }

    return {
      layout(box) {
        const s = box.narrow ? Math.min(box.W / 860, box.H / 760) : Math.min(box.W / 1260, box.H / 820);
        stage.style.width = '1400px'; stage.style.height = '860px';
        stage.style.transform = `translate(${(box.W / 2 - 700 * s).toFixed(1)}px, ${(box.H / 2 - 430 * s - box.H * (box.narrow ? 0.02 : 0.03)).toFixed(1)}px) scale(${s.toFixed(4)})`;
      },
      typed(html) { scene.miniField.innerHTML = html; scene.miniField.scrollTop = scene.miniField.scrollHeight; },
      say,
      clear() { tiles.forEach((x) => x.el.remove()); tiles.length = 0; seed = 11; },
      update(s) {
        const cuts = [0, s.starts[1], s.starts[2], s.starts[3], s.total - 2.6, s.total];
        const cam = camAt(s.t, cuts);
        world.style.transform = `translate3d(0px,0px,${-cam.dist}px) rotateX(${cam.pitch}deg) rotateY(${cam.yaw}deg) translate3d(${-cam.tx}px,${-cam.ty}px,${-cam.tz}px)`;
        if (!opt.reduce) updateTiles(s.t, s.dt, cam);
        hitGlow *= s.dt > 0 ? Math.pow(0.007, s.dt) : 1;
        const intro = opt.reduce || s.loops > 0 ? 1 : Math.min(1, s.clock / 0.95);
        scene.update({ now: s.clock * 1000, intro, cam, themIn: s.themIn, youTalks: s.youTalks, themTalks: s.themTalks, lock: s.lock, hit: hitGlow, screen: 0.5 + s.lock * 0.5 });
      },
      destroy() { stage.innerHTML = ''; },
    };
  };
})();
