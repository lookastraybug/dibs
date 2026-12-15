// Dibs scene: Up close. Only the Mac, big and real, on a desk. Two voices reach it as sound: yours from the left in blue,
// someone else's from the right in grey. With Dibs on, a glass dome closes over the Mac and the grey words slide off it.
// Laid out in real pixels, so the screen text stays legible on a phone.
(() => {
  const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
  const outExpo = (v) => (v >= 1 ? 1 : 1 - Math.pow(2, -10 * v));
  const outBack = (v) => { const c = 1.5, u = v - 1; return 1 + (c + 1) * u * u * u + c * u * u; };
  const bez = (a, c, b, s) => { const u = 1 - s; return [u * u * a[0] + 2 * u * s * c[0] + s * s * b[0], u * u * a[1] + 2 * u * s * c[1] + s * s * b[1]]; };
  const along = (raw) => clamp(outExpo(clamp(raw) * 0.9 + 0.0001) / outExpo(0.9));

  window.DibsScenes = window.DibsScenes || {};
  window.DibsScenes.close = (stage, opt) => {
    stage.innerHTML = `
      <div class="cx">
        <canvas class="cx-waves"></canvas>
        <div class="cx-desk"></div>
        <div class="cx-mac" id="cxMac">
          <div class="cx-lid"><div class="cx-screen"><div class="cx-menu"><i></i><i></i><i></i></div><div class="cx-doc"><b></b><div class="cx-text" id="cxText"><span class="caret"></span></div></div></div><span class="cx-cam"></span></div>
          <div class="cx-base"><span></span></div>
        </div>
        <div class="cx-dome" id="cxDome"><i class="shine"></i></div>
        <div class="cx-chips" id="cxChips"></div>
      </div>`;
    const root = stage.firstElementChild, waves = root.querySelector('.cx-waves'), mac = root.querySelector('#cxMac'), dome = root.querySelector('#cxDome');
    const text = root.querySelector('#cxText'), layer = root.querySelector('#cxChips'), desk = root.querySelector('.cx-desk');
    let L = null, chips = [], seed = 5, dpr = 1, hit = 0, rings = [], lastRing = { you: -9, them: -9 };
    const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);

    function layout(box) {
      const W = box.W, top = box.top, bot = box.bottom, H = Math.max(160, bot - top), n = box.narrow;
      stage.style.width = W + 'px'; stage.style.height = box.H + 'px'; stage.style.transform = 'none';
      dpr = Math.min(2.5, window.devicePixelRatio || 1);
      waves.width = Math.round(W * dpr); waves.height = Math.round(box.H * dpr); waves.style.width = W + 'px'; waves.style.height = box.H + 'px';
      // the Mac: lid 16:10 plus a thin base; as big as fits with room for the dome
      const mw = Math.round(Math.min(W * (n ? 0.82 : 0.6), (H * 0.66) / 0.66)), lidH = Math.round(mw * 0.62), baseH = Math.max(8, Math.round(mw * 0.035));
      const floor = Math.round(top + H * (n ? 0.86 : 0.84)), cx = Math.round(W / 2), mx = cx - mw / 2, my = floor - lidH - baseH;
      mac.style.left = mx + 'px'; mac.style.top = my + 'px'; mac.style.width = mw + 'px';
      mac.querySelector('.cx-lid').style.height = lidH + 'px'; mac.querySelector('.cx-base').style.height = baseH + 'px';
      desk.style.top = floor + 'px';
      const R = Math.round(Math.min(mw * 0.66, H * 0.92, (floor - top) * 0.98 + 0)), dy = floor - Math.round(R * 0.14);
      dome.style.left = cx - R + 'px'; dome.style.top = dy - R + 'px'; dome.style.width = 2 * R + 'px'; dome.style.height = 2 * R + 'px';
      dome.style.setProperty('--cut', (2 * R - (floor - (dy - R))) + 'px');
      const size = clamp(Math.round(mw / 30), n ? 12 : 14, 19);
      root.style.setProperty('--cx-text', size + 'px');
      L = { W, H: box.H, top, floor, n, cx, mouthY: my + lidH * 0.45, dome: { x: cx, y: dy, r: R }, src: { you: [-30, my + lidH * 0.4], them: [W + 30, my + lidH * 0.4] } };
    }

    function landing() {
      const sr = stage.getBoundingClientRect(), tr = text.getBoundingClientRect(), car = text.querySelector('.caret');
      const cr = car ? car.getBoundingClientRect() : tr;
      return [clamp(cr.left - sr.left, tr.left - sr.left + 16, tr.right - sr.left - 16), cr.top - sr.top + cr.height / 2];
    }

    function say(ev) {
      if (!L) return;
      const el = document.createElement('span');
      el.className = 'cx-chip ' + ev.who; el.textContent = ev.word;
      layer.appendChild(el);
      const inset = L.n ? 24 : Math.min(140, L.W * 0.12);
      const from = ev.who === 'you' ? [inset, L.src.you[1] + (rnd() - 0.5) * 60] : [L.W - inset, L.src.them[1] + (rnd() - 0.5) * 60];
      const to = landing(), ctrl = [(from[0] + to[0]) / 2, Math.min(from[1], to[1]) - 50 - rnd() * 50];
      const c = { el, ev, from, ctrl, to, hit: null, phys: null };
      if (ev.bounce) {
        const D = L.dome;
        for (let s = 0; s <= 1; s += 0.005) { const p = bez(from, ctrl, to, s); if (Math.hypot(p[0] - D.x, p[1] - D.y) <= D.r + 14) { c.hit = { s, at: p }; break; } }
      }
      chips.push(c);
    }

    function stepChips(t, dt) {
      const D = L.dome;
      for (let i = chips.length - 1; i >= 0; i--) {
        const c = chips[i], raw = (t - c.ev.t) / c.ev.fly;
        let x, y, sc = 1, op = 1, rot = 0;
        if (c.hit && along(raw) >= c.hit.s) {
          if (!c.phys) {
            const nx = (c.hit.at[0] - D.x) / (D.r + 14), ny = (c.hit.at[1] - D.y) / (D.r + 14);
            c.phys = { p: c.hit.at.slice(), v: [nx * 260 + (nx > 0 ? 60 : -60), ny * 200 - 140], born: t, rot: 0, rotV: (nx > 0 ? 1 : -1) * (140 + rnd() * 120) };
            hit = 1; rings.push({ x: c.hit.at[0], y: c.hit.at[1], t });
          }
          const P = c.phys;
          if (dt > 0) {
            P.v[1] += 1500 * dt; P.p[0] += P.v[0] * dt; P.p[1] += P.v[1] * dt; P.rot += P.rotV * dt;
            const dx = P.p[0] - D.x, dy = P.p[1] - D.y, d = Math.hypot(dx, dy);
            if (d < D.r + 14 && P.p[1] < L.floor - 10) { P.p[0] = D.x + dx / d * (D.r + 14); P.p[1] = D.y + dy / d * (D.r + 14); P.v[0] += dx / d * 80; }
            if (P.p[1] > L.floor - 12) { P.p[1] = L.floor - 12; P.v[1] *= -0.3; P.v[0] *= 0.7; P.rotV *= 0.5; }
          }
          x = P.p[0]; y = P.p[1]; rot = P.rot; sc = 0.94;
          op = 1 - clamp((t - P.born - 0.9) / 0.5);
          if (op <= 0) { c.el.remove(); chips.splice(i, 1); continue; }
        } else {
          if (raw >= 1) { c.el.remove(); chips.splice(i, 1); continue; }
          [x, y] = bez(c.from, c.ctrl, c.to, along(raw));
          sc = raw < 0.12 ? 0.6 + outBack(raw / 0.12) * 0.4 : raw > 0.8 ? 1 - ((raw - 0.8) / 0.2) * 0.6 : 1;
          op = raw < 0.08 ? raw / 0.08 : raw > 0.86 ? (1 - raw) / 0.14 : 1;
        }
        c.el.style.opacity = op.toFixed(3);
        c.el.style.transform = `translate(${x.toFixed(1)}px,${y.toFixed(1)}px) translate(-50%,-50%) rotate(${rot.toFixed(1)}deg) scale(${sc.toFixed(3)})`;
      }
    }

    // sound: soft arcs that travel from each side toward the Mac while that person talks
    function drawWaves(s) {
      const g = waves.getContext('2d');
      g.setTransform(dpr, 0, 0, dpr, 0, 0); g.clearRect(0, 0, L.W, L.H);
      if (opt.reduce) return;
      for (const who of ['you', 'them']) {
        const talking = who === 'you' ? s.youTalks : s.themTalks && s.themIn > 0.9;
        if (talking && s.clock - lastRing[who] > 0.42) { lastRing[who] = s.clock; rings.push({ who, t: s.clock }); }
      }
      const D = L.dome, lockOn = s.lock > 0.5, blue = getComputedStyle(root).getPropertyValue('--blue').trim() || '#36abf3';
      for (let i = rings.length - 1; i >= 0; i--) {
        const r = rings[i];
        if (!r.who) { // an impact on the glass
          const u = (s.t - r.t) / 0.5; if (u < 0 || u > 1) { rings.splice(i, 1); continue; }
          g.strokeStyle = blue; g.globalAlpha = (1 - u) * 0.6; g.lineWidth = 2;
          const a = Math.atan2(r.y - D.y, r.x - D.x);
          for (const k of [0, 1]) { g.beginPath(); g.arc(D.x, D.y, D.r + 6 + k * 10 + u * 18, a - 0.12 - u * 0.1, a + 0.12 + u * 0.1); g.stroke(); }
          continue;
        }
        const u = (s.clock - r.t) / 2.2; if (u > 1 || u < 0) { rings.splice(i, 1); continue; }
        const src = L.src[r.who], reach = Math.abs(L.cx - src[0]) - L.dome.r * 0.5, rad = 30 + u * reach;
        g.save();
        if (r.who === 'them' && lockOn) { g.beginPath(); g.rect(0, 0, L.W, L.H); g.arc(D.x, D.y, D.r, 0, Math.PI * 2, true); g.clip('evenodd'); }
        g.globalAlpha = Math.sin(u * Math.PI) * (1 - u * 0.5) * (r.who === 'you' ? 0.6 : 0.55);
        g.strokeStyle = r.who === 'you' ? blue : '#b9b9c0'; g.lineWidth = 2.2; g.lineCap = 'round';
        const dir = r.who === 'you' ? 0 : Math.PI;
        const span = Math.min(0.5, 120 / rad); g.beginPath(); g.arc(src[0], src[1], rad, dir - span, dir + span); g.stroke();
        g.restore();
      }
      g.globalAlpha = 1;
    }

    return {
      ownTyped: true,
      layout,
      say,
      clear() { chips.forEach((c) => c.el.remove()); chips = []; seed = 5; rings = rings.filter((r) => r.who); },
      typed(html) {
        text.innerHTML = (html ? html + ' ' : '') + '<span class="caret"></span>';
        text.classList.toggle('over', text.scrollHeight > text.clientHeight + 1);
        text.scrollTop = text.scrollHeight;
      },
      update(s) {
        if (!L) return;
        const k = s.lock;
        hit *= s.dt > 0 ? Math.pow(0.02, s.dt) : 1;
        dome.style.opacity = clamp(k * 1.5).toFixed(3);
        dome.style.transform = `scale(${(opt.reduce ? 1 : 0.85 + 0.15 * outBack(clamp(k))).toFixed(4)})`;
        dome.style.setProperty('--hit', hit.toFixed(3));
        mac.classList.toggle('lock', k > 0.5);
        drawWaves(s);
        stepChips(s.t, s.dt);
      },
      destroy() { stage.innerHTML = ''; },
    };
  };
})();
