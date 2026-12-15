// Dibs scene: Voices. No room, no people drawn: two voices as live waveforms, and the window they type into.
// Product first: what the Mac hears on one side, what gets typed on the other. With Dibs on, a sheet of glass
// stands between them and only your words pass. Laid out in real pixels, so text stays legible on a phone.
(() => {
  const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
  const outExpo = (v) => (v >= 1 ? 1 : 1 - Math.pow(2, -10 * v));
  const outBack = (v) => { const c = 1.4, u = v - 1; return 1 + (c + 1) * u * u * u + c * u * u; };
  const bez = (a, c, b, s) => { const u = 1 - s; return [u * u * a[0] + 2 * u * s * c[0] + s * s * b[0], u * u * a[1] + 2 * u * s * c[1] + s * s * b[1]]; };
  const BARS = 30;
  const along = (raw) => clamp(outExpo(clamp(raw) * 0.92 + 0.0001) / outExpo(0.92)); // how far along its path a word is

  const PERSON = '<svg viewBox="0 0 40 40" aria-hidden="true"><circle cx="20" cy="15" r="7"/><path d="M7 36c1.5-7.5 6.6-11 13-11s11.5 3.5 13 11z"/></svg>';

  window.DibsScenes = window.DibsScenes || {};
  window.DibsScenes.voices = (stage, opt) => {
    stage.innerHTML = `
      <div class="vx">
        <div class="vx-lane you" id="vxYou"><span class="vx-av">${PERSON}</span><canvas></canvas></div>
        <div class="vx-lane them" id="vxThem"><span class="vx-av">${PERSON}</span><canvas></canvas></div>
        <div class="vx-glass" id="vxGlass"><i></i></div>
        <div class="vx-win" id="vxWin">
          <div class="vx-bar"><i></i><i></i><i></i></div>
          <div class="vx-doc"><b></b><b class="s"></b><div class="vx-text" id="vxText"><span class="caret"></span></div></div>
        </div>
        <div class="vx-chips" id="vxChips"></div>
      </div>`;
    const $ = (id) => stage.querySelector('#' + id);
    const root = stage.firstElementChild, you = $('vxYou'), them = $('vxThem'), glass = $('vxGlass'), win = $('vxWin'), text = $('vxText'), layer = $('vxChips');
    const cv = { you: you.querySelector('canvas'), them: them.querySelector('canvas') };
    const amp = { you: 0, them: 0 };
    let L = null, chips = [], seed = 11, dpr = 1, flash = 0, now = 0;
    const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);

    function layout(box) {
      const W = box.W, top = box.top, bot = box.bottom, H = Math.max(160, bot - top), n = box.narrow;
      stage.style.width = W + 'px'; stage.style.height = box.H + 'px'; stage.style.transform = 'none';
      dpr = Math.min(2.5, window.devicePixelRatio || 1);
      const G = Math.min(W - (n ? 32 : 48), 1040), gx = (W - G) / 2;
      let lane, win0, gl, axis;
      if (!n) {
        const lw = Math.round(G * 0.38), lh = Math.round(clamp(H * 0.16, 64, 100)), wx = gx + Math.round(G * 0.49), ww = G - Math.round(G * 0.49);
        const wh = Math.round(Math.min(H - 24, ww * 0.92, 520)), wy = Math.round(top + (H - wh) / 2), cy = wy + wh / 2, gap = Math.round(lh * 0.34);
        lane = { you: [gx, Math.round(cy - gap / 2 - lh), lw, lh], them: [gx, Math.round(cy + gap / 2), lw, lh] };
        win0 = [wx, wy, ww, wh];
        const gxm = Math.round((gx + lw + wx) / 2);
        gl = [gxm - 7, Math.round(cy - lh * 1.7), 14, Math.round(lh * 3.4)];
        axis = 'x';
      } else {
        const lw = Math.round((G - 10) / 2), lh = Math.round(clamp(H * 0.15, 52, 70));
        const ly = top + 6, wy = Math.round(ly + lh + Math.max(34, H * 0.1)), wh = Math.round(clamp(bot - wy - 4, 120, G * 0.72));
        lane = { you: [gx, ly, lw, lh], them: [gx + lw + 10, ly, lw, lh] };
        win0 = [gx, wy, G, wh];
        gl = [gx + 10, Math.round((ly + lh + wy) / 2) - 6, G - 20, 12];
        axis = 'y';
      }
      const place = (el, r) => { el.style.left = r[0] + 'px'; el.style.top = r[1] + 'px'; el.style.width = r[2] + 'px'; el.style.height = r[3] + 'px'; };
      place(you, lane.you); place(them, lane.them); place(win, win0); place(glass, gl);
      root.classList.toggle('narrow', n);
      for (const who of ['you', 'them']) {
        const c = cv[who], r = c.getBoundingClientRect();
        c.width = Math.max(1, Math.round(r.width * dpr)); c.height = Math.max(1, Math.round(r.height * dpr));
      }
      L = { lane, win: win0, gl, axis, n, size: n ? 15 : clamp(Math.round(win0[2] / 26), 16, 21) };
      root.style.setProperty('--vx-text', L.size + 'px');
    }

    // where a spoken word leaves its lane, and where it lands in the window
    function exitOf(who) {
      const r = L.lane[who];
      return L.axis === 'x' ? [r[0] + r[2] - 10, r[1] + r[3] / 2] : [r[0] + r[2] / 2, r[1] + r[3] - 6];
    }
    function landing() {
      const tr = text.getBoundingClientRect(), sr = stage.getBoundingClientRect(), car = text.querySelector('.caret');
      const cr = car ? car.getBoundingClientRect() : tr;
      return [clamp(cr.left - sr.left, tr.left - sr.left + 20, tr.right - sr.left - 20), cr.top - sr.top + cr.height / 2];
    }

    function say(ev) {
      if (!L) return;
      const el = document.createElement('span');
      el.className = 'vx-chip ' + ev.who; el.textContent = ev.word;
      layer.appendChild(el);
      const from = exitOf(ev.who), to = landing();
      const bend = (rnd() - 0.5) * (L.n ? 40 : 70);
      const ctrl = L.axis === 'x' ? [(from[0] + to[0]) / 2, Math.min(from[1], to[1]) - 30 + bend] : [(from[0] + to[0]) / 2 + bend, (from[1] + to[1]) / 2];
      const c = { el, ev, from, ctrl, to, hit: null, phys: null };
      if (ev.bounce) { // where the path meets the glass
        const g = L.axis === 'x' ? L.gl[0] : L.gl[1];
        for (let s = 0; s <= 1; s += 0.01) { const p = bez(from, ctrl, to, s); if ((L.axis === 'x' ? p[0] : p[1]) >= g - 14) { c.hit = { s, at: p }; break; } }
      }
      chips.push(c);
    }

    function stepChips(t, dt) {
      for (let i = chips.length - 1; i >= 0; i--) {
        const c = chips[i], raw = (t - c.ev.t) / c.ev.fly;
        let x, y, sc = 1, op = 1, rot = 0;
        if (c.hit && along(raw) >= c.hit.s) {
          if (!c.phys) {
            const back = L.axis === 'x' ? [-260 - rnd() * 120, -120 - rnd() * 80] : [(rnd() - 0.5) * 260, -220 - rnd() * 80];
            c.phys = { p: c.hit.at.slice(), v: back, born: t, rot: 0, rotV: (rnd() < 0.5 ? -1 : 1) * (120 + rnd() * 140) };
            flash = 1;
          }
          const P = c.phys;
          if (dt > 0) { P.v[1] += 1400 * dt; P.p[0] += P.v[0] * dt; P.p[1] += P.v[1] * dt; P.rot += P.rotV * dt; }
          x = P.p[0]; y = P.p[1]; rot = P.rot; sc = 0.92;
          op = 1 - clamp((t - P.born - 0.25) / 0.55);
          if (op <= 0) { c.el.remove(); chips.splice(i, 1); continue; }
        } else {
          if (raw >= 1) { c.el.remove(); chips.splice(i, 1); continue; }
          [x, y] = bez(c.from, c.ctrl, c.to, along(raw));
          sc = raw < 0.12 ? 0.6 + outBack(raw / 0.12) * 0.4 : raw > 0.82 ? 1 - ((raw - 0.82) / 0.18) * 0.55 : 1;
          op = raw < 0.06 ? raw / 0.06 : raw > 0.88 ? (1 - raw) / 0.12 : 1;
        }
        c.el.style.opacity = op.toFixed(3);
        c.el.style.transform = `translate(${x.toFixed(1)}px,${y.toFixed(1)}px) translate(-50%,-50%) rotate(${rot.toFixed(1)}deg) scale(${sc.toFixed(3)})`;
      }
    }

    function wave(who, talking, t, dt) {
      const k = dt > 0 ? 1 - Math.pow(0.0005, dt) : 1;
      amp[who] += ((talking ? 1 : 0.06) - amp[who]) * (opt.reduce ? 1 : k);
      const c = cv[who], g = c.getContext('2d'), w = c.width, h = c.height;
      g.clearRect(0, 0, w, h);
      const pad = 4 * dpr, bw = Math.max(2 * dpr, (w - pad * 2) / BARS * 0.5), step = (w - pad * 2) / BARS;
      g.fillStyle = who === 'you' ? getComputedStyle(root).getPropertyValue('--blue') || '#36abf3' : '#b9b9c0';
      for (let i = 0; i < BARS; i++) {
        const f = opt.reduce ? 0.5 : 0.5 + 0.5 * Math.sin(t * (who === 'you' ? 9.1 : 7.3) + i * 0.9) * Math.sin(t * 3.7 + i * 0.37 + (who === 'you' ? 0 : 2));
        const env = Math.sin((i + 0.5) / BARS * Math.PI);
        const bh = Math.max(bw, (0.12 + 0.88 * amp[who] * f * env) * h * 0.78);
        const x = pad + i * step + (step - bw) / 2, y = (h - bh) / 2;
        g.beginPath(); g.roundRect(x, y, bw, bh, bw / 2); g.fill();
      }
    }

    return {
      ownTyped: true,
      layout,
      say,
      clear() { chips.forEach((c) => c.el.remove()); chips = []; seed = 11; },
      typed(html) {
        text.innerHTML = (html ? html + ' ' : '') + '<span class="caret"></span>';
        const over = text.scrollHeight > text.clientHeight + 1;
        text.scrollTop = text.scrollHeight; text.classList.toggle('over', over);
      },
      update(s) {
        now = s.t;
        if (!L) return;
        const tin = opt.reduce ? 1 : s.themIn;
        them.style.opacity = tin.toFixed(3);
        them.style.transform = L.axis === 'x' ? `translateY(${((1 - tin) * 18).toFixed(1)}px)` : `translateX(${((1 - tin) * 18).toFixed(1)}px)`;
        you.classList.toggle('on', s.youTalks); them.classList.toggle('on', s.themTalks);
        wave('you', s.youTalks, s.clock, s.dt); wave('them', s.themTalks, s.clock, s.dt);
        const k = s.lock;
        flash *= s.dt > 0 ? Math.pow(0.03, s.dt) : 1;
        glass.style.opacity = clamp(k * 1.4).toFixed(3);
        glass.style.transform = L.axis === 'x' ? `scaleY(${(opt.reduce ? 1 : 0.6 + 0.4 * outBack(clamp(k))).toFixed(3)})` : `scaleX(${(opt.reduce ? 1 : 0.6 + 0.4 * outBack(clamp(k))).toFixed(3)})`;
        glass.style.setProperty('--flash', flash.toFixed(3));
        win.classList.toggle('lock', k > 0.5);
        stepChips(s.t, s.dt);
      },
      destroy() { stage.innerHTML = ''; },
    };
  };
})();
