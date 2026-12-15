// Dibs, flat scenes: shared helpers. Spoken words fly as chips from a mouth to where they get typed;
// with Dibs on, the other person's words hit the bubble, fall, land and lie there.
window.DibsScenes = window.DibsScenes || {};

// Fit a flat scene of w0 x h0 into the space above the dock. crop = [x0, x1] shows only that slice on narrow screens.
// side (narrow only): when the height limits the scale and more than the slice fits, where the extra goes (0 right of the slice, 1 left of it, 0.5 both).
window.DibsFit = (stage, box, w0, h0, crop, anchor, always, chip, side = 0.5) => {
  const x0 = (box.narrow || always) && crop ? crop[0] : 0, x1 = (box.narrow || always) && crop ? crop[1] : w0;
  const availH = Math.max(80, box.bottom - box.top);
  const s = Math.min((box.W * (box.narrow ? 1 : 0.95)) / (x1 - x0), availH / h0);
  let left = (box.W - (x1 - x0) * s) / 2 - x0 * s;
  if (box.narrow) {
    const seen = box.W / s; // scene units across the screen
    left = -s * (seen >= w0 ? (w0 - seen) / 2 : Math.min(w0 - seen, Math.max(0, x0 - (seen - (x1 - x0)) * side)));
  }
  const top = box.top + (availH - h0 * s) * (box.narrow ? 1 : anchor === undefined ? 0.62 : anchor);
  stage.style.width = w0 + 'px';
  stage.style.height = h0 + 'px';
  stage.style.transform = `translate(${left.toFixed(1)}px, ${top.toFixed(1)}px) scale(${s.toFixed(4)})`;
  stage.style.setProperty('--inv', Math.min(1.9, Math.max(1, (chip || 0.86) / s)).toFixed(3));
  return s;
};

window.DibsWords2D = (layer, cfg) => {
  // cfg: mouth(who), target(who) -> [x, y]; arc {you, them}; bubble {x, y, r}; surfaces [[x0, x1, y]]; floor; walls [x0, x1]; onHit(x, y, power)
  const chips = [];
  let seed = 7;
  const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  const bez = (a, c, b, s) => { const u = 1 - s; return [u * u * a[0] + 2 * u * s * c[0] + s * s * b[0], u * u * a[1] + 2 * u * s * c[1] + s * s * b[1]]; };
  const clamp = (v) => Math.min(1, Math.max(0, v)), ease = (v) => v * v * (3 - 2 * v);
  const G = 1500, HALF = cfg.half || 14, K = Object.assign({ keep: 0.42, push: 230, lift: 110 }, cfg.bounce);

  function say(ev) {
    const el = document.createElement('div');
    el.className = 'chip ' + ev.who;
    el.textContent = ev.word;
    layer.appendChild(el);
    const from = cfg.mouth(ev.who), to = cfg.target(ev.who);
    const ctrl = [(from[0] + to[0]) / 2 + (rnd() - 0.5) * 60 + (cfg.lean ? cfg.lean[ev.who] : 0), Math.min(from[1], to[1]) - cfg.arc[ev.who] + (rnd() - 0.5) * 44];
    const c = { el, ev, from, ctrl, to, hit: null, phys: null };
    if (ev.bounce) {
      const B = cfg.bubble;
      for (let s = 0; s <= 1; s += 0.01) {
        const p = bez(from, ctrl, to, s), d = Math.hypot(p[0] - B.x, p[1] - B.y);
        if (d <= B.r + 8) {
          const prev = bez(from, ctrl, to, Math.max(0, s - 0.01)), k = 1 / 0.01 / ev.fly;
          c.hit = { s, at: p, v: [(p[0] - prev[0]) * k, (p[1] - prev[1]) * k], n: [(p[0] - B.x) / d, (p[1] - B.y) / d] };
          break;
        }
      }
    }
    chips.push(c);
  }

  function surfaceUnder(x, bottomBefore) {
    for (const [x0, x1, y] of cfg.surfaces || []) if (x > x0 && x < x1 && bottomBefore <= y + 2) return y;
    return cfg.floor;
  }

  function update(t, dt) {
    for (let i = chips.length - 1; i >= 0; i--) {
      const c = chips[i], s = (t - c.ev.t) / c.ev.fly;
      let x, y, sc = 1, op = 1, rot = 0;
      if (c.hit && s >= c.hit.s) {
        if (!c.phys) {
          const { n, v } = c.hit, dot = v[0] * n[0] + v[1] * n[1];
          c.phys = {
            p: c.hit.at.slice(),
            v: [(v[0] - 2 * dot * n[0]) * K.keep + n[0] * K.push, (v[1] - 2 * dot * n[1]) * K.keep + n[1] * K.push - K.lift],
            rest: false, restAt: 0, born: t, rot: 0,
            rotV: (rnd() < 0.5 ? -1 : 1) * (150 + rnd() * 170), lie: (rnd() - 0.5) * 14,
          };
          if (cfg.onHit) cfg.onHit(c.hit.at[0], c.hit.at[1], 1);
        }
        const P = c.phys, B = cfg.bubble;
        if (!P.rest && dt > 0) {
          P.v[1] += G * dt;
          const before = P.p[1] + HALF;
          P.p[0] += P.v[0] * dt; P.p[1] += P.v[1] * dt;
          const dx = P.p[0] - B.x, dy = P.p[1] - B.y, d = Math.hypot(dx, dy);
          if (d < B.r + 12 && (!cfg.bubbleFloor || P.p[1] < cfg.bubbleFloor)) { // slide off the bubble, never through it
            const nx = dx / d, ny = dy / d, vn = P.v[0] * nx + P.v[1] * ny;
            P.p[0] = B.x + nx * (B.r + 12); P.p[1] = B.y + ny * (B.r + 12);
            if (vn < 0) { P.v[0] += (-1.5 * vn + 50) * nx; P.v[1] += (-1.5 * vn + 50) * ny; if (cfg.onHit) cfg.onHit(P.p[0], P.p[1], 0.3); }
          }
          if (P.p[0] < cfg.walls[0]) { P.p[0] = cfg.walls[0]; P.v[0] = Math.abs(P.v[0]) * 0.4; }
          if (P.p[0] > cfg.walls[1]) { P.p[0] = cfg.walls[1]; P.v[0] = -Math.abs(P.v[0]) * 0.4; }
          const top = surfaceUnder(P.p[0], before);
          if (P.p[1] + HALF >= top) {
            P.p[1] = top - HALF; P.v[1] = -P.v[1] * 0.34; P.v[0] *= 0.6;
            if (Math.abs(P.v[1]) < 90) { P.rest = true; P.restAt = t; P.rot = ((P.rot % 360) + 540) % 360 - 180; }
          }
          P.rot += P.rotV * dt;
        }
        x = P.p[0]; y = P.p[1];
        const f = P.rest ? ease(clamp((t - P.restAt) / 0.25)) : 0;
        rot = P.rest ? P.rot + (P.lie - P.rot) * f : P.rot;
        y += P.rest ? f * 2 : 0;
        sc = 0.94;
        op = Math.max(0, 1 - Math.max(0, (P.rest ? t - P.restAt : 0) - 1.3, t - P.born - 3.4) / 0.5);
        if (op <= 0) { c.el.remove(); chips.splice(i, 1); continue; }
      } else {
        if (s >= 1) { c.el.remove(); chips.splice(i, 1); continue; }
        [x, y] = bez(c.from, c.ctrl, c.to, Math.max(0, s));
        sc = s < 0.15 ? 0.5 + (s / 0.15) * 0.5 : s > 0.8 ? 1 - ((s - 0.8) / 0.2) * 0.7 : 1;
        op = s < 0.08 ? Math.max(0, s / 0.08) : s > 0.9 ? (1 - s) / 0.1 : 1;
        rot = (c.ctrl[0] - (c.from[0] + c.to[0]) / 2) * 0.1 * Math.sin(Math.max(0, s) * Math.PI);
      }
      c.el.style.opacity = op.toFixed(3);
      c.el.style.transform = `translate(${x.toFixed(1)}px,${y.toFixed(1)}px) translate(-50%,-50%) rotate(${rot.toFixed(1)}deg) scale(${sc.toFixed(3)})`;
    }
  }

  return { say, update, clear() { chips.forEach((c) => c.el.remove()); chips.length = 0; seed = 7; } };
};
