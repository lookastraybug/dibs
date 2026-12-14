// Dibs homepage: the 3D kitchen, built with plain DOM and CSS 3D (no libraries, no WebGL).
//
// Contract with home.js (the story):
//   const scene = SpeakerScene.build(worldEl)
//   scene.anchors   world points in px (floor at y = 0, up is negative y, the camera side is +z):
//                   D (floor depth), LOCK {x, y, z, r}, MOUTH_YOU, MOUTH_THEM, SCREEN, LIDTOP
//   scene.tileLayer element the story appends word tiles to
//   scene.miniField element on the laptop screen; the story sets its innerHTML to the typed text
//   scene.update(s) every frame, with
//     s.now        performance.now()
//     s.intro      0..1, how far the pop-up on load has got
//     s.cam        { yaw, pitch } in degrees, for anything that faces the camera
//     s.themIn     0..1, the second person walking in
//     s.youTalks, s.themTalks   booleans
//     s.lock       0..1, the blue bubble around you
//     s.hit        0..1, a flash when their word bounces off the bubble
//     s.screen     0..1, laptop screen glow
//
// How it is made: a pop-up paper diorama. A board (floor) and a back wall that folds up, with
// cut-paper pieces standing on it. People are layered paper flats (legs, body, head, arms at
// slightly different depths). One light: a warm pendant over the table, plus cool moonlight from
// the window. Faces of boxes are tinted by which way they face that lamp; shadows are painted
// gradients on the floor. Everything that moves per frame moves by transform or opacity only.
window.SpeakerScene = (() => {
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  const smooth = (t) => t * t * (3 - 2 * t);
  const backOut = (t, o) => { const u = t - 1; return 1 + (o + 1) * u * u * u + o * u * u; };
  const reduce = typeof matchMedia === 'function' && matchMedia('(prefers-reduced-motion: reduce)').matches;

  // ---------- colour ----------
  const hx = (c) => { const n = parseInt(c.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255]; };
  // k scales brightness; warm > 0 pushes toward lamp light, warm < 0 toward cool shade
  const tone = (c, k, warm = 0) => {
    const [r, g, b] = hx(c);
    return 'rgb(' + [r * k + warm * 12, g * k + warm * 5, b * k - warm * 9].map((v) => Math.round(clamp(v, 0, 255))).join(',') + ')';
  };

  // a very light paper grain: a small noise tile, rasterised once and repeated
  const GRAIN = `url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='160' height='160'%3E%3Cfilter id='n'%3E%3CfeTurbulence type='fractalNoise' baseFrequency='.8' numOctaves='3' stitchTiles='stitch'/%3E%3CfeColorMatrix values='0 0 0 0 .3 0 0 0 0 .22 0 0 0 0 .13 0 0 0 .5 -.2'/%3E%3C/filter%3E%3Crect width='160' height='160' filter='url(%23n)'/%3E%3C/svg%3E")`;

  const LAMP_X = -90;
  const SHD = 'rgba(58,36,16,0.17)';
  // a cut-paper shape with its own little drop shadow
  const cut = (d, fill, dx = -1.6, dy = 2.6, extra = '') =>
    `<path class="s" d="${d}" fill="${SHD}" transform="translate(${dx} ${dy})"/><path d="${d}" fill="${fill}"${extra}/>`;
  // a rounded limb (a stroke) with its drop shadow
  const limb = (d, w, col, dx = -1.6, dy = 2.6) =>
    `<path class="s" d="${d}" fill="none" stroke="${SHD}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" transform="translate(${dx} ${dy})"/>` +
    `<path d="${d}" fill="none" stroke="${col}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`;
  const line = (d, w, col, op = 1) => `<path d="${d}" fill="none" stroke="${col}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" opacity="${op}"/>`;

  function build(world) {
    // the accent follows the page's --blue
    const ACC = (getComputedStyle(document.documentElement).getPropertyValue('--blue') || '').trim() || '#36abf3';
    const AR = hx(ACC).join(',');
    const lighten = (c, k) => hx(c).map((v) => Math.round(v + (255 - v) * k)).join(',');
    // ---------- building blocks ----------
    function group(parent, t) { const g = document.createElement('div'); g.className = 'g'; if (t) g.style.transform = t; parent.appendChild(g); return g; }
    function plane(parent, w, h, t, bg, cls) {
      const d = document.createElement('div');
      d.className = 'p' + (cls ? ' ' + cls : '');
      d.style.width = w + 'px'; d.style.height = h + 'px';
      d.style.left = (-w / 2) + 'px'; d.style.top = (-h / 2) + 'px';
      if (t) d.style.transform = t;
      if (bg) d.style.background = bg;
      parent.appendChild(d); return d;
    }
    const svg = (w, h, inner, vb) => `<svg viewBox="${vb || `0 0 ${w} ${h}`}" width="${w}" height="${h}">${inner}</svg>`;
    // face tints by which way a face looks relative to the lamp
    function faces(c, x) {
      const lit = x > LAMP_X ? 'left' : 'right', dark = x > LAMP_X ? 'right' : 'left';
      return { top: tone(c, 1.05, 0.5), front: tone(c, 0.92), [lit]: tone(c, 0.86, 0.2), [dark]: tone(c, 0.72, -0.4) };
    }
    // box centred on x,y,z: front (+z), left, right, top (and back if asked). Bottoms are never seen.
    function box(parent, x, y, z, w, h, d, c, o = {}) {
      const f = typeof c === 'string' ? faces(c, o.lx !== undefined ? o.lx : x) : c;
      const g = group(parent, `translate3d(${x}px,${y}px,${z}px)`);
      const r = { g };
      if (f.front) r.front = plane(g, w, h, `translateZ(${d / 2}px)`, f.front);
      if (o.back) r.back = plane(g, w, h, `rotateY(180deg) translateZ(${d / 2}px)`, o.back);
      if (f.right) r.right = plane(g, d, h, `rotateY(90deg) translateZ(${w / 2}px)`, f.right);
      if (f.left) r.left = plane(g, d, h, `rotateY(-90deg) translateZ(${w / 2}px)`, f.left);
      if (f.top) r.top = plane(g, w, d, `rotateX(90deg) translateZ(${h / 2}px)`, f.top);
      return r;
    }
    // faceted cylinder (paper craft), base at y = 0 of the group, facets tinted toward light dir (lx, lz)
    function cylinder(parent, r, h, n, col, lx, lz, bgFn) {
      const g = group(parent);
      const w = 2 * r * Math.tan(Math.PI / n) + 0.8;
      for (let i = 0; i < n; i++) {
        const a = (i + 0.5) * 360 / n, ar = a * Math.PI / 180;
        const nx = Math.sin(ar), nz = Math.cos(ar);
        const k = 0.7 + 0.3 * Math.max(0, nx * lx + nz * lz) + 0.06 * nz;
        const c = tone(col, k, k > 0.9 ? 0.4 : -0.2);
        plane(g, w, h, `translateY(${-h / 2}px) rotateY(${a}deg) translateZ(${r}px)`, bgFn ? bgFn(c) : c);
      }
      return g;
    }
    // regular n-gon (matching the faceted cylinders) as an SVG polygon filling a w x w box
    const ngonPts = (n, w) => Array.from({ length: n }, (_, i) => {
      const a = (i + 0.5) * 2 * Math.PI / n, R = w / 2 / Math.cos(Math.PI / n) * 0.999;
      return `${(w / 2 + R * Math.sin(a)).toFixed(2)},${(w / 2 - R * Math.cos(a)).toFixed(2)}`;
    }).join(' ');
    const disc = (n, w, fill, defs = '') => svg(w, w, `${defs}<polygon points="${ngonPts(n, w)}" fill="${fill}"/>`);
    // flat piece of a figure; art is drawn in the figure's own coordinates (facing +x, floor y = 0).
    // mirror: the figure faces -x in the world. pivot is where it rotates in its own plane.
    function part(parent, bx, by, bw, bh, z, art, pivot, mirror, edgeCol) {
      const e = edgeCol ? part(parent, bx, by, bw, bh, z - 2.4, art.replace(/<defs>[\s\S]*?<\/defs>/g, ''), pivot, mirror) : null;
      if (e) { e.el.classList.add('edge'); e.el.style.setProperty('--edge', edgeCol); }
      const d = document.createElement('div');
      d.className = 'p';
      const x0 = mirror ? -(bx + bw) : bx;
      d.style.cssText = `left:${x0}px;top:${by}px;width:${bw}px;height:${bh}px`;
      const pv = pivot || [bx + bw / 2, by + bh / 2];
      const px = mirror ? -pv[0] : pv[0];
      d.style.transformOrigin = `${px - x0}px ${pv[1] - by}px`;
      d.style.transform = `translateZ(${z}px)`;
      const vb = `${x0} ${by} ${bw} ${bh}`;
      d.innerHTML = svg(bw, bh, mirror ? `<g transform="scale(-1 1)">${art}</g>` : art, vb);
      parent.appendChild(d);
      const sgn = mirror ? -1 : 1;
      return { el: d, edge: e, set(rot, extra = '') { d.style.transform = `translateZ(${z}px) ${extra} rotate(${rot * sgn}deg)`; if (e) e.set(rot, extra); } };
    }

    // pop-up pieces: each folds up from the board after its own delay
    const pops = [];
    function pop(parent, x, y, z, kind, delay, dur = 0.4, extra = '') {
      const g = group(parent);
      pops.push({ g, x, y, z, kind, delay, dur, extra });
      return g;
    }
    function applyPops(intro) {
      for (const P of pops) {
        const t = clamp((intro - P.delay) / P.dur, 0, 1);
        const e = t >= 1 ? 1 : backOut(t, P.kind === 'drop' ? 0.9 : 1.15);
        let tr = `translate3d(${P.x}px,${P.y}px,${P.z}px)`;
        if (P.kind === 'rx') tr += ` rotateX(${(1 - e) * 89}deg)`;
        else if (P.kind === 'rxf') tr += ` rotateX(${-(1 - e) * 89}deg)`;
        else if (P.kind === 'sy') tr += ` scale3d(1,${Math.max(0.002, e)},1)`;
        else if (P.kind === 's') tr += ` scale(${Math.max(0.002, e)})`;
        else if (P.kind === 'drop') tr += ` translateY(${-(1 - e) * 560}px)`;
        P.g.style.transform = tr + P.extra;
      }
    }

    // ---------- the diorama ----------
    const W = 1400, D = 800, H = 640, BZ = 416; // board runs z -416..400 so the wall stands on it
    const fx = (x) => x + W / 2, fz = (z) => z + BZ; // floor px
    const wx = (x) => x + W / 2, wy = (y) => y + H;  // wall px
    const root = group(world);

    // soft shadow of the board on the page: long soft ellipses under the edges the camera can see
    const pageSh = 'radial-gradient(closest-side, rgba(70,52,32,0.15), rgba(70,52,32,0.06) 55%, rgba(70,52,32,0))';
    plane(root, W + 240, 150, `translate3d(0px,29px,${D / 2}px) rotateX(90deg)`, pageSh);
    plane(root, 150, D + 240, `translate3d(${W / 2}px,29px,-8px) rotateX(90deg)`, pageSh);
    plane(root, 150, D + 240, `translate3d(${-W / 2}px,29px,-8px) rotateX(90deg)`, pageSh);

    // ---- floor ----
    const floor = plane(root, W, D + 16, `translate3d(0px,0px,${-8}px) rotateX(90deg)`, [
      // wall crease
      `linear-gradient(180deg, rgba(0,0,0,0) 0 16px, rgba(72,46,22,0.22) 16px, rgba(72,46,22,0.07) 42px, rgba(72,46,22,0) 90px)`,
      // falls off away from the lamp
      `radial-gradient(1150px 820px at ${fx(LAMP_X)}px ${fz(40)}px, rgba(52,34,18,0) 32%, rgba(52,34,18,0.18) 100%)`,
      // planks
      `repeating-linear-gradient(90deg, rgba(120,84,48,0.11) 0 1px, rgba(0,0,0,0) 1px 70px)`,
      GRAIN,
      '#dfcdb3',
    ].join(','));
    // moonlight through the window panes onto the floor
    const kx = 0.3, kz = 0.55;
    const panes = [[-630, -505, 262, 387], [-495, -370, 262, 387], [-630, -505, 397, 520], [-495, -370, 397, 520]];
    const quad = (x0, x1, h0, h1) => [[x0 + h0 * kx, -400 + h0 * kz], [x1 + h0 * kx, -400 + h0 * kz], [x1 + h1 * kx, -400 + h1 * kz], [x0 + h1 * kx, -400 + h1 * kz]]
      .map(([x, z]) => `${fx(x).toFixed(1)},${fz(z).toFixed(1)}`).join(' ');
    const moonPolys = panes.map((p) => `<polygon points="${quad(...p)}"/>`).join('');
    const ell = (x, z, rx, rz, a, id) => `<ellipse cx="${fx(x)}" cy="${fz(z)}" rx="${rx}" ry="${rz}" fill="url(#${id})" opacity="${a}"/>`;
    floor.innerHTML = svg(W, D + 16, `
      <defs>
        <radialGradient id="scSh"><stop offset="0" stop-color="#3c2410" stop-opacity=".34"/><stop offset=".55" stop-color="#3c2410" stop-opacity=".2"/><stop offset="1" stop-color="#3c2410" stop-opacity="0"/></radialGradient>
        <radialGradient id="scSh2"><stop offset="0" stop-color="#2a1808" stop-opacity=".55"/><stop offset="1" stop-color="#2a1808" stop-opacity="0"/></radialGradient>
        <linearGradient id="scMoon" gradientUnits="userSpaceOnUse" x1="0" y1="${fz(-262)}" x2="0" y2="${fz(-110)}"><stop offset="0" stop-color="#eef3ff" stop-opacity=".15"/><stop offset="1" stop-color="#eef3ff" stop-opacity=".03"/></linearGradient>
        <linearGradient id="scAO" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3c2410" stop-opacity=".3"/><stop offset="1" stop-color="#3c2410" stop-opacity="0"/></linearGradient>
        <pattern id="scRugP" width="28" height="28" patternUnits="userSpaceOnUse"><path d="M14 4 L24 14 L14 24 L4 14 Z" fill="none" stroke="#a8765f" stroke-width="1.2" opacity=".45"/></pattern>
      </defs>
      <g fill="url(#scMoon)" stroke="url(#scMoon)" stroke-opacity=".5" stroke-width="7" stroke-linejoin="round">${moonPolys}</g><g fill="url(#scMoon)">${moonPolys}</g>
      <rect x="${fx(334)}" y="${fz(-252)}" width="${fx(700) - fx(334)}" height="42" fill="url(#scAO)"/>
      <g>
        <rect x="${fx(-430)}" y="${fz(-118)}" width="620" height="352" rx="12" fill="#b98a72"/>
        <rect x="${fx(-430) + 14}" y="${fz(-118) + 14}" width="592" height="324" rx="6" fill="none" stroke="#e8d8c4" stroke-width="2.5"/>
        <rect x="${fx(-430) + 26}" y="${fz(-118) + 26}" width="568" height="300" rx="4" fill="#c49a83"/>
        <rect x="${fx(-430) + 26}" y="${fz(-118) + 26}" width="568" height="300" rx="4" fill="url(#scRugP)"/>
        <rect x="${fx(-430)}" y="${fz(-118)}" width="620" height="352" rx="12" fill="none" stroke="#a57660" stroke-width="2"/>
      </g>
      ${ell(-80, 44, 285, 158, 1, 'scSh')}
      ${ell(-398, 42, 110, 54, 0.9, 'scSh')}
      ${[[-292, -62], [132, -62], [-292, 142], [132, 142]].map(([x, z]) => ell(x + 2, z + 1, 14, 9, 0.9, 'scSh2')).join('')}
      ${[[-402, 8], [-402, 72], [-315, 8], [-315, 72]].map(([x, z]) => ell(x - 2, z, 10, 7, 0.8, 'scSh2')).join('')}
      ${[[-245, 26], [-239, 54]].map(([x, z]) => ell(x, z, 30, 8, 0.8, 'scSh2')).join('')}
    `);
    // lamp pool and lock glow on the floor (they fade, so they are their own layers)
    const floorPool = document.createElement('div');
    floorPool.className = 'fill';
    floorPool.style.background = `radial-gradient(480px 330px at ${fx(LAMP_X)}px ${fz(44)}px, rgba(255,224,165,0.38), rgba(255,224,165,0.12) 55%, rgba(255,224,165,0) 100%)`;
    floor.appendChild(floorPool);
    const floorGlow = document.createElement('div');
    floorGlow.className = 'fill';
    floorGlow.style.cssText = `opacity:0;background:radial-gradient(230px 230px at ${fx(-228)}px ${fz(40)}px, rgba(${AR},0.26), rgba(${AR},0.08) 60%, rgba(${AR},0) 100%)`;
    floor.appendChild(floorGlow);

    // board edges: paper-board thickness, lit on the top lip
    const edge = (c) => tone(c, 0.9);
    plane(root, W, 28, `translate3d(0px,14px,${D / 2}px)`, edge('#d2bea2'));
    plane(root, D + 16, 28, `translate3d(${W / 2}px,14px,-8px) rotateY(90deg)`, edge('#bfab90'));
    plane(root, D + 16, 28, `translate3d(${-W / 2}px,14px,-8px) rotateY(-90deg)`, edge('#c4b095'));

    // ---- back wall (pops up) ----
    const wallG = pop(root, 0, 0, -400, 'rx', 0, 0.42);
    const wall = plane(wallG, W, H, `translate3d(0px,${-H / 2}px,0px)`, [
      `linear-gradient(180deg, rgba(70,46,22,0.2) 0%, rgba(70,46,22,0.05) 30%, rgba(70,46,22,0) 52%)`,
      `radial-gradient(1000px 640px at ${wx(LAMP_X)}px ${wy(-330)}px, rgba(52,34,18,0) 30%, rgba(52,34,18,0.24) 100%)`,
      `radial-gradient(330px 300px at ${wx(-500)}px ${wy(-390)}px, rgba(150,175,230,0.2), rgba(150,175,230,0) 100%)`,
      `linear-gradient(0deg, rgba(60,38,18,0.2) 0, rgba(60,38,18,0) 70px)`,
      GRAIN,
      '#efe5d6',
    ].join(','));
    const wallPool = document.createElement('div');
    wallPool.className = 'fill';
    wallPool.style.background = `radial-gradient(560px 360px at ${wx(LAMP_X)}px ${wy(-300)}px, rgba(255,212,145,0.38), rgba(255,212,145,0.12) 50%, rgba(255,212,145,0) 100%)`;
    wall.appendChild(wallPool);
    // window opening, tiled splashback and skirting are painted on the wall
    const winX = wx(-630), winY = wy(-520), winW = 260, winH = 258;
    const lit = [[18, 196, 5, 7], [30, 214, 5, 7], [64, 182, 5, 7], [76, 182, 5, 7], [64, 222, 5, 7], [112, 204, 5, 7], [150, 176, 5, 7], [150, 192, 5, 7], [190, 210, 5, 7], [226, 186, 5, 7], [238, 220, 5, 7], [102, 236, 5, 7]];
    const wallArt = document.createElement('div');
    wallArt.className = 'fill';
    wallArt.innerHTML = svg(W, H, `
      <defs>
        <linearGradient id="scSky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0d1630"/><stop offset=".62" stop-color="#1d2b50"/><stop offset="1" stop-color="#3b4a70"/></linearGradient>
        <radialGradient id="scHalo"><stop offset="0" stop-color="#fff3d6" stop-opacity=".5"/><stop offset=".4" stop-color="#fff3d6" stop-opacity=".12"/><stop offset="1" stop-color="#fff3d6" stop-opacity="0"/></radialGradient>
        <pattern id="scTile" width="30" height="16" patternUnits="userSpaceOnUse" x="${wx(334)}" y="${wy(-330)}"><rect width="30" height="16" fill="#f5f0e8"/><path d="M0 .5 H30 M.5 0 V8 M15.5 8 V16 M0 8.5 H30" stroke="#e2d9cc" stroke-width="1"/></pattern>
        <linearGradient id="scTileShade" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#5a3c1e" stop-opacity="0"/><stop offset="1" stop-color="#5a3c1e" stop-opacity=".14"/></linearGradient>
      </defs>
      <g transform="translate(${winX} ${winY})">
        <rect width="${winW}" height="${winH}" fill="url(#scSky)"/>
        <circle cx="62" cy="58" r="56" fill="url(#scHalo)"/>
        <circle cx="62" cy="58" r="15" fill="#f6eed8"/>
        <circle cx="57" cy="54" r="3.2" fill="#e6dcc2"/><circle cx="67" cy="63" r="2.2" fill="#e6dcc2"/>
        <g fill="#dfe5f5">
          <circle cx="150" cy="30" r="1.3"/><circle cx="200" cy="64" r="1.1"/><circle cx="228" cy="22" r="1.5"/><circle cx="118" cy="96" r="1"/>
          <circle cx="24" cy="120" r="1"/><circle cx="176" cy="112" r="1.2"/><circle cx="242" cy="128" r="1"/><circle cx="96" cy="22" r="1"/>
        </g>
        <path d="M0 258 V170 H22 V150 H44 V176 H70 V140 H92 V164 H118 V128 H138 V160 H160 V146 H186 V172 H206 V136 H232 V166 H260 V258 Z" fill="#2c3b62"/>
        <path d="M0 258 V196 H14 V178 H40 V206 H58 V172 H86 V232 H104 V196 H124 V210 H142 V168 H166 V202 H182 V184 H214 V214 H222 V176 H250 V198 H260 V258 Z" fill="#18213c"/>
        <g fill="#f3c977">${lit.map(([x, y, w, h], i) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" opacity="${[0.95, 0.6, 0.85, 0.5, 0.75][i % 5]}"/>`).join('')}</g>
        <rect width="${winW}" height="10" fill="#000" opacity=".28"/><rect width="9" height="${winH}" fill="#000" opacity=".2"/>
      </g>
      <rect x="${winX - 18 + 5}" y="${winY - 18 + 7}" width="${winW + 36}" height="${winH + 36}" fill="none" stroke="#5a3c1e" stroke-opacity=".12" stroke-width="10"/>
      <rect x="${wx(334)}" y="${wy(-330)}" width="${wx(700) - wx(334)}" height="${wy(-190) - wy(-330)}" fill="url(#scTile)"/>
      <rect x="${wx(334)}" y="${wy(-330)}" width="${wx(700) - wx(334)}" height="${wy(-190) - wy(-330)}" fill="url(#scTileShade)"/>
      <rect x="${wx(334)}" y="${wy(-330) - 3}" width="${wx(700) - wx(334)}" height="3" fill="#dcd2c4"/>
      <rect x="0" y="${H - 14}" width="${W}" height="14" fill="#f5eee3"/><rect x="0" y="${H - 15}" width="${W}" height="1.5" fill="#d9cdbb"/>
      <rect x="${wx(470 - 125) + 3}" y="${wy(-444) + 4}" width="250" height="7" fill="#5a3c1e" opacity=".13" rx="3"/>
      <circle cx="${wx(150) + 3}" cy="${wy(-470) + 5}" r="31" fill="#5a3c1e" opacity=".12"/>
    `);
    wall.appendChild(wallArt);
    // wall thickness
    plane(wallG, W, 16, `translate3d(0px,${-H}px,-8px) rotateX(90deg)`, '#f8f2e8');
    plane(wallG, 16, H, `translate3d(${W / 2}px,${-H / 2}px,-8px) rotateY(90deg)`, '#dbcfbe');
    plane(wallG, 16, H, `translate3d(${-W / 2}px,${-H / 2}px,-8px) rotateY(-90deg)`, '#e1d6c6');

    // window frame stands a little off the wall, curtains a little more
    const frame = plane(wallG, winW + 36, winH + 36, `translate3d(-500px,${-391}px,6px)`, null);
    frame.innerHTML = svg(winW + 36, winH + 36, `
      <path fill-rule="evenodd" d="M0 0 H${winW + 36} V${winH + 36} H0 Z M18 18 V${winH + 18} H${winW + 18} V18 Z" fill="#f8f3ea"/>
      <rect x="18" y="18" width="${winW}" height="3" fill="#e0d6c8"/><rect x="18" y="18" width="3" height="${winH}" fill="#e6ddd0"/>
      <rect x="${18 + winW / 2 - 4}" y="18" width="8" height="${winH}" fill="#f8f3ea"/><rect x="${18 + winW / 2 + 4}" y="18" width="2" height="${winH}" fill="#000" opacity=".22"/>
      <rect x="18" y="${18 + winH / 2 - 4}" width="${winW}" height="8" fill="#f8f3ea"/><rect x="18" y="${18 + winH / 2 + 4}" width="${winW}" height="2" fill="#000" opacity=".22"/>
      <rect x="${winW + 34}" y="0" width="2" height="${winH + 36}" fill="#d9cfc0"/>`);
    box(wallG, -500, -240, 14, 336, 9, 28, { top: '#fbf6ee', front: '#e7ddcf', left: '#efe7dc', right: '#ddd2c3' });
    // curtains: soft folds, hung from a thin rod
    const curtain = (flip) => svg(78, 336, `
      <defs><linearGradient id="scCur${flip ? 'R' : 'L'}" x1="0" y1="0" x2="1" y2="0">
        <stop offset="0" stop-color="#dcd0bd"/><stop offset=".2" stop-color="#dcd0bd"/><stop offset=".2" stop-color="#eae1d2"/><stop offset=".4" stop-color="#eae1d2"/><stop offset=".4" stop-color="#dcd0bd"/><stop offset=".6" stop-color="#dcd0bd"/><stop offset=".6" stop-color="#eae1d2"/><stop offset=".8" stop-color="#eae1d2"/><stop offset=".8" stop-color="#dcd0bd"/>
      </linearGradient></defs>
      <g transform="${flip ? 'translate(78 0) scale(-1 1)' : ''}">
        <path d="M6 4 H72 C70 120 66 220 70 300 C72 316 70 330 66 334 C48 330 30 336 14 332 C8 320 6 300 8 280 C10 200 8 100 6 4 Z" fill="${SHD}" transform="translate(3 4)"/>
        <path d="M6 4 H72 C70 120 66 220 70 300 C72 316 70 330 66 334 C48 330 30 336 14 332 C8 320 6 300 8 280 C10 200 8 100 6 4 Z" fill="url(#scCur${flip ? 'R' : 'L'})"/>
        <path d="M6 4 H72 V14 H6 Z" fill="#cdbfa9"/>
        <g fill="#8d8479">${[12, 28, 44, 60].map((x) => `<circle cx="${x}" cy="6" r="2.4"/>`).join('')}</g>
      </g>`);
    plane(wallG, 78, 336, `translate3d(-666px,-400px,12px)`, null).innerHTML = curtain(false);
    plane(wallG, 78, 336, `translate3d(-334px,-400px,12px)`, null).innerHTML = curtain(true);
    box(wallG, -500, -567, 14, 408, 4, 4, { top: '#7b7268', front: '#6e665d' });
    // plant on the sill: two crossed cut-outs so it reads from any side
    const plantArt = (s) => svg(64, 84, `
      <path d="M32 82 C30 66 24 54 12 46" ${'fill="none" stroke="#5d8a62" stroke-width="2.4"'}/>
      ${cut('M32 60 C18 58 6 46 6 30 C18 32 30 42 32 60 Z', '#6e9c72', s, 2)}
      ${cut('M32 62 C44 56 56 40 54 22 C42 28 32 44 32 62 Z', '#5f8d64', s, 2)}
      ${cut('M32 58 C28 42 30 20 38 6 C44 22 40 42 32 58 Z', '#7eab80', s, 2)}
      ${cut('M20 64 H44 L41 84 H23 Z', '#c98a68', s, 2)}<rect x="19" y="62" width="26" height="5" rx="1.5" fill="#b77555"/>`);
    const plantG = group(wallG, 'translate3d(-428px,-245px,14px)');
    plane(plantG, 64, 84, 'translateY(-42px)', null, 'two').innerHTML = plantArt(-1.5);
    plane(plantG, 64, 84, 'translateY(-42px) rotateY(90deg)', null, 'two').innerHTML = plantArt(-1.5);

    // kitchen wall: open shelf with jars, utensil rail, a clock
    box(wallG, 470, -444, 17, 250, 8, 34, '#e4d6c2', { lx: 470 });
    const shelfItems = plane(wallG, 236, 90, `translate3d(470px,${-448 - 45}px,16px)`, null);
    shelfItems.innerHTML = svg(236, 90, `
      ${cut('M10 50 Q10 44 16 44 H38 Q44 44 44 50 V86 Q44 90 40 90 H14 Q10 90 10 86 Z', 'rgba(226,236,238,.92)', 1.6, 2.4)}
      <rect x="13" y="62" width="28" height="26" rx="3" fill="#ead9a4"/><rect x="12" y="37" width="30" height="9" rx="2" fill="#b98a56"/>
      ${cut('M52 34 Q52 28 58 28 H72 Q78 28 78 34 V86 Q78 90 74 90 H56 Q52 90 52 86 Z', 'rgba(226,236,238,.92)', 1.6, 2.4)}
      <rect x="55" y="54" width="20" height="34" rx="3" fill="#b3593f"/><rect x="54" y="21" width="26" height="9" rx="2" fill="#b98a56"/>
      ${cut('M90 70 H146 C146 82 136 90 118 90 C100 90 90 82 90 70 Z', '#9db39c', 1.6, 2.4)}
      ${cut('M94 58 H142 C142 68 134 74 118 74 C102 74 94 68 94 58 Z', '#f1ebe1', 1.6, 2.4)}
      ${cut('M98 48 H138 C138 56 130 60 118 60 C106 60 98 56 98 48 Z', '#d77d5f', 1.6, 2.4)}
      ${cut('M160 40 C160 30 164 26 164 16 H170 C170 26 174 30 174 40 V86 Q174 90 170 90 H164 Q160 90 160 86 Z', '#a4ad5c', 1.6, 2.4)}<rect x="163" y="10" width="8" height="8" rx="1.5" fill="#3f3a35"/>
      ${cut('M184 66 H226 L222 90 H188 Z', '#c98a68', 1.6, 2.4)}
      ${cut('M205 66 C196 50 186 46 182 34 C194 36 204 48 205 66 Z', '#6e9c72', 1.6, 2.4)}
      ${cut('M205 66 C210 48 222 40 230 38 C228 52 218 62 205 66 Z', '#5f8d64', 1.6, 2.4)}
      ${cut('M205 66 C202 50 204 34 210 24 C214 38 212 54 205 66 Z', '#7eab80', 1.6, 2.4)}`);
    const rail = plane(wallG, 200, 110, `translate3d(470px,-370px,4px)`, null);
    rail.innerHTML = svg(200, 110, `
      ${cut('M6 8 H194 V12 H6 Z', '#8f8578', 2, 3)}<circle cx="6" cy="10" r="4" fill="#7c7367"/><circle cx="194" cy="10" r="4" fill="#7c7367"/>
      ${line('M40 12 V20 M80 12 V20 M120 12 V20 M160 12 V20', 1.6, '#7c7367')}
      ${limb('M40 22 V80', 4, '#9a9fa6', 2, 3)}${cut('M40 78 C28 78 26 96 40 98 C54 96 52 78 40 78 Z', '#a7acb3', 2, 3)}
      ${limb('M80 22 V64', 4, '#b98a56', 2, 3)}${cut('M72 64 H88 V92 Q80 98 72 92 Z', '#ae7f4d', 2, 3)}
      ${limb('M120 22 V56', 3.5, '#9a9fa6', 2, 3)}<g fill="none" stroke="#9a9fa6" stroke-width="1.6"><path d="M120 56 C108 70 110 92 120 96 C130 92 132 70 120 56 Z"/><path d="M120 56 C114 72 115 90 120 96 C125 90 126 72 120 56 Z"/></g>
      ${limb('M160 22 V70', 4, '#b98a56', 2, 3)}${cut('M160 66 C150 70 150 92 160 94 C170 92 170 70 160 66 Z', '#c0925c', 2, 3)}`);
    const clock = plane(wallG, 64, 64, `translate3d(150px,-470px,3px)`, null);
    clock.innerHTML = svg(64, 64, `
      <circle cx="32" cy="32" r="30" fill="#3a3734"/><circle cx="32" cy="32" r="26.5" fill="#fbf8f2"/>
      <g stroke="#3a3734" stroke-width="2" stroke-linecap="round">${Array.from({ length: 12 }, (_, i) => { const a = i * Math.PI / 6; return `<path d="M${32 + 21 * Math.sin(a)} ${32 - 21 * Math.cos(a)} L${32 + 24 * Math.sin(a)} ${32 - 24 * Math.cos(a)}"/>`; }).join('')}</g>
      ${line(`M32 32 L${32 + 12 * Math.sin(-1.22)} ${32 - 12 * Math.cos(-1.22)}`, 3, '#2b2927')}
      ${line(`M32 32 L${32 + 19 * Math.sin(4.19)} ${32 - 19 * Math.cos(4.19)}`, 2, '#2b2927')}
      `);
    const secHand = plane(wallG, 64, 64, 'translate3d(150px,-470px,4px)', null);
    secHand.innerHTML = svg(64, 64, `<path d="M32 39 L32 9" stroke="#d5573c" stroke-width="1.4" stroke-linecap="round"/><circle cx="32" cy="32" r="2.4" fill="#d5573c"/>`);

    // ---- kitchen counter (pops up) ----
    const counterG = pop(root, 0, 0, 0, 'sy', 0.12, 0.42);
    const CAB = '#b4c3ad';
    const cab = box(counterG, 515, -89, -326, 350, 178, 148, { front: CAB, left: tone(CAB, 0.88, 0.2) });
    cab.front.innerHTML = svg(350, 178, `
      <defs><linearGradient id="scCabL" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#fff" stop-opacity=".12"/><stop offset="1" stop-color="#2c3a26" stop-opacity=".12"/></linearGradient>
      <linearGradient id="scCabB" x1="0" y1="0" x2="0" y2="1"><stop offset=".7" stop-color="#2c3a26" stop-opacity="0"/><stop offset="1" stop-color="#2c3a26" stop-opacity=".16"/></linearGradient>
      <linearGradient id="scOven" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3a3f45"/><stop offset="1" stop-color="#23272c"/></linearGradient></defs>
      <g fill="none" stroke="#8fa087" stroke-width="1.4">
        <rect x="6" y="8" width="98" height="38" rx="2"/><rect x="6" y="52" width="98" height="112" rx="2"/>
        <rect x="246" y="8" width="47" height="156" rx="2"/><rect x="299" y="8" width="45" height="156" rx="2"/>
      </g>
      <rect x="112" y="6" width="126" height="160" rx="3" fill="#d8dadd"/><rect x="112" y="6" width="126" height="22" rx="3" fill="#e9ebed"/>
      <g fill="#8e939a">${[138, 162, 188, 212].map((x) => `<circle cx="${x}" cy="17" r="4.5"/>`).join('')}</g>
      <rect x="120" y="36" width="110" height="124" rx="3" fill="#30343a"/><rect x="126" y="40" width="98" height="5" rx="2.5" fill="#c3c7cc"/>
      <rect x="132" y="58" width="86" height="88" rx="4" fill="#15181c"/>
      <g fill="#c7a46b"><rect x="44" y="25" width="22" height="4" rx="2"/><rect x="88" y="62" width="4" height="22" rx="2"/><rect x="284" y="62" width="4" height="22" rx="2"/><rect x="304" y="62" width="4" height="22" rx="2"/></g>
      <rect y="166" width="350" height="12" fill="#5e6b58"/>
      `);
    cab.left.innerHTML = `<div class="fill" style="background:linear-gradient(0deg,#5e6b58 0 12px,rgba(0,0,0,0) 12px)"></div>`;
    const ct = box(counterG, 515, -184, -324, 364, 12, 156, '#ece6dc', { lx: 515 });
    ct.top.style.background = `${GRAIN}, #ece5da`;
    ct.top.innerHTML = svg(364, 156, `
      <rect x="78" y="24" width="150" height="104" rx="8" fill="#2a2c31"/><rect x="78" y="24" width="150" height="104" rx="8" fill="none" stroke="#4a4d54" stroke-width="2"/>
      <circle cx="116" cy="74" r="30" fill="none" stroke="#c8513a" stroke-width="3" opacity=".75"/><circle cx="116" cy="74" r="22" fill="none" stroke="#c8513a" stroke-width="2" opacity=".45"/>
      <circle cx="190" cy="74" r="24" fill="none" stroke="#45484f" stroke-width="2.5"/><circle cx="190" cy="74" r="16" fill="none" stroke="#45484f" stroke-width="1.5"/>
      `);
    // a pot on the stove (faceted enamel), steam above it
    const potG = pop(root, 450, -190, -330, 's', 0.42, 0.36);
    cylinder(potG, 36, 42, 12, '#cf6248', -0.95, 0.3, (c) => `linear-gradient(180deg, #efe6da 0 4px, ${c} 4px)`);
    plane(potG, 80, 80, 'translateY(-43px) rotateX(90deg)', null).innerHTML = disc(12, 80, '#bb523d');
    box(potG, 0, -48, 0, 14, 8, 14, '#3a3634', { lx: 450 });
    for (const sx of [-1, 1]) plane(potG, 16, 9, `translate3d(${sx * 41}px,-32px,0px)`, '#3a3634').style.borderRadius = '4px';
    const steamG = group(root);
    const steamEls = [];
    for (let i = 0; i < 3; i++) {
      const w = document.createElement('div');
      w.className = 'p steam';
      w.style.cssText = `left:${-20 + (i - 1) * 16}px;top:-96px;width:40px;height:96px;animation-delay:${(-i * 1.1).toFixed(2)}s`;
      w.innerHTML = svg(40, 96, `<path d="M20 92 C10 74 30 62 20 44 C12 30 26 18 20 4" fill="none" stroke="#fff" stroke-width="6" stroke-linecap="round" opacity=".85"/>`);
      steamG.appendChild(w); steamEls.push(w);
    }

    // ---- table (pops up), with laptop, mug and a notebook ----
    const tableG = pop(root, -80, 0, 40, 'rx', 0.2, 0.42);
    const OAK = '#cda375';
    const top = box(tableG, 0, -153, 0, 460, 14, 240, OAK, { lx: -80 });
    top.top.style.background = [
      `repeating-linear-gradient(90deg, rgba(120,78,36,0.07) 0 2px, rgba(0,0,0,0) 2px 23px, rgba(120,78,36,0.05) 23px 24px, rgba(0,0,0,0) 24px 57px)`,
      GRAIN, tone(OAK, 1.04, 0.4)].join(',');
    top.top.innerHTML = `<div style="position:absolute;left:286px;top:168px;width:76px;height:56px;transform:rotate(-9deg)">${svg(76, 56, `
        <rect x="1" y="3" width="72" height="52" rx="3" fill="${SHD}"/><rect width="72" height="52" rx="3" fill="#3f5b73"/><rect x="5" y="0" width="67" height="52" rx="2" fill="#fbf8f1"/>
        ${line('M14 12 H62 M14 20 H58 M14 28 H62 M14 36 H44', 1.2, '#c9c3b8')}<path d="M24 46 L70 40" stroke="#2b2b2e" stroke-width="2.4" stroke-linecap="round"/>`)}</div>`;
    top.front.style.background = tone(OAK, 0.86);
    for (const [lx, lz] of [[-212, -102], [212, -102], [-212, 102], [212, 102]]) box(tableG, lx, -73, lz, 12, 146, 12, '#bf9566', { lx: -80 + lx, noTop: true });
    for (const z of [-100, 100]) plane(tableG, 400, 12, `translate3d(0px,-140px,${z + 6}px)`, tone(OAK, 0.78));

    // laptop: keyboard, trackpad, a glowing screen that faces you
    const lap = group(tableG, 'translate3d(-70px,-160px,0px) rotateY(-90deg)');
    const AL = '#d7dae0';
    const base = box(lap, 0, -5, 0, 200, 10, 140, { top: AL, front: '#bfc3ca', right: '#c7cad1' }, { back: '#c3c6cd' });
    base.top.style.background = AL;
    base.top.innerHTML = `<div style="position:absolute;left:12px;top:9px;right:12px;height:64px;border-radius:5px;background:#9ea2aa;padding:3px">
        <div style="width:100%;height:100%;border-radius:3px;background:repeating-linear-gradient(90deg,rgba(0,0,0,0) 0 12px,#9ea2aa 12px 14px),repeating-linear-gradient(180deg,rgba(0,0,0,0) 0 10.5px,#9ea2aa 10.5px 12px),#34373c"></div></div>
      <div style="position:absolute;left:68px;top:84px;width:64px;height:44px;border-radius:5px;background:#cfd2d8;box-shadow:inset 0 0 0 1px #c2c5cc"></div>`;
    const hinge = group(lap, 'translate3d(0px,-10px,-70px)');
    const lid = group(hinge, 'rotateX(12deg)');
    const screen = plane(lid, 200, 132, 'translate3d(0px,-66px,1px)', '#16171b');
    screen.style.borderRadius = '7px 7px 2px 2px';
    screen.innerHTML = `<div class="scr">
        <div class="scr-bar"><i></i><i></i><i></i></div>
        <div class="scr-doc"><b></b><b></b><b style="width:46%"></b></div>
        <div id="miniField"></div></div>`;
    const screenLight = plane(lid, 186, 112, 'translate3d(0px,-68px,1.6px)', 'rgba(255,255,255,0)');
    plane(lid, 200, 132, 'translate3d(0px,-66px,-1px) rotateY(180deg)', '#d0d3d9').style.borderRadius = '7px 7px 2px 2px';
    plane(lid, 196, 2.4, 'translate3d(0px,-132px,0px) rotateX(90deg)', '#b4b8bf');

    const mugG = pop(tableG, 175, -160, 20, 's', 0.5, 0.32);
    cylinder(mugG, 13, 30, 10, '#f3efe8', -0.9, 0.4, (c) => `linear-gradient(180deg, ${c} 0 72%, #3f78a8 72% 80%, ${c} 80%)`);
    plane(mugG, 28, 28, 'translateY(-30px) rotateX(90deg)', null).innerHTML = disc(10, 28, 'url(#scCof)', `<defs><radialGradient id="scCof"><stop offset=".74" stop-color="#5a3825"/><stop offset=".8" stop-color="#efe9e0"/></radialGradient></defs>`);
    const handle = plane(mugG, 16, 20, 'translate3d(17px,-15px,0px)', null, 'two');
    handle.innerHTML = svg(16, 20, `<path d="M2 3 C14 2 15 18 2 17" fill="none" stroke="#e6e0d6" stroke-width="4.5" stroke-linecap="round"/>`);

    // ---- pendant lamp (drops in) ----
    const lampG = pop(root, LAMP_X, 0, 40, 'drop', 0.28, 0.5);
    const SH_TOP = -500, SH_H = 58, RT = 15, RB = 64, NF = 12;
    const cordBg = 'linear-gradient(180deg, rgba(46,44,42,0) 0%, rgba(46,44,42,0.5) 30%, #2e2c2a 62%)';
    plane(lampG, 2, 520, `translate3d(0px,${SH_TOP - 260}px,0px)`, cordBg);
    plane(lampG, 2, 520, `translate3d(0px,${SH_TOP - 260}px,0px) rotateY(90deg)`, cordBg);
    const slant = Math.hypot(SH_H, RB - RT), tilt = Math.atan2(RB - RT, SH_H) * 180 / Math.PI;
    const wb = 2 * RB * Math.tan(Math.PI / NF) + 1.2, wt = 2 * RT * Math.tan(Math.PI / NF) + 0.6;
    for (let i = 0; i < NF; i++) {
      const a = (i + 0.5) * 360 / NF, ar = a * Math.PI / 180;
      const k = 0.62 + 0.3 * Math.max(0, Math.sin(ar) * -0.55 + Math.cos(ar) * 0.8) + 0.08 * Math.cos(ar);
      const c = tone('#33403c', k + 0.1);
      const f = plane(lampG, wb, slant, `translate3d(0px,${SH_TOP + SH_H / 2}px,0px) rotateY(${a}deg) translateZ(${(RT + RB) / 2}px) rotateX(${tilt}deg)`, null);
      f.innerHTML = svg(wb, slant, `<defs><linearGradient id="scF${i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${c}"/><stop offset=".93" stop-color="${c}"/><stop offset=".93" stop-color="#e3c38f"/><stop offset="1" stop-color="#e3c38f"/></linearGradient></defs>
        <polygon points="${(wb - wt) / 2},0 ${(wb + wt) / 2},0 ${wb},${slant} 0,${slant}" fill="url(#scF${i})"/>`);
    }
    plane(lampG, 2 * RB, 2 * RB, `translate3d(0px,${SH_TOP + SH_H - 1}px,0px) rotateX(-90deg)`, null).innerHTML = disc(NF, 2 * RB, 'url(#scBulb)', `<defs><radialGradient id="scBulb"><stop offset=".22" stop-color="#fffaf0"/><stop offset=".4" stop-color="#ffe6b5"/><stop offset="1" stop-color="#f6cf8e"/></radialGradient></defs>`);
    plane(lampG, 2 * RT + 2, 2 * RT + 2, `translate3d(0px,${SH_TOP}px,0px) rotateX(90deg)`, null).innerHTML = disc(NF, 2 * RT + 2, '#3c4a46');
    box(lampG, 0, SH_TOP - 8, 0, 14, 16, 14, '#b8925a', { lx: LAMP_X });
    const lampGlow = plane(lampG, 300, 240, null, 'radial-gradient(closest-side, rgba(255,226,170,0.32), rgba(255,226,170,0.1) 45%, rgba(255,226,170,0) 100%)');

    // ---- people: layered paper flats in flat matte colours, no faces; each limb is one bent piece ----
    const Y = { skin: '#e7b893', skinSh: '#cd9a76', hair: '#33261f', sw: ACC, swSh: tone(ACC, 0.86), swFar: tone(ACC, 0.76), edge: tone(ACC, 0.6), pant: '#3b4762', pantF: '#30394f', shoe: '#2d2d31', sole: '#e9e2d6' };
    const T = { skin: '#a9734f', skinSh: '#8f5e40', hair: '#221a17', sw: '#b3b7be', swSh: '#9fa3ab', swFar: '#90949c', apron: '#d9c7a3', apronSh: '#c4b08b', apronDk: '#9f8862', pant: '#4a4d55', pantF: '#3c3f46', shoe: '#2b2a2c', sole: '#e6e0d6' };
    // a head in profile, facing +x: skull, brow, nose, lips, chin, then an ear and hair
    const HEAD = 'M 12 -289 C 24 -289 33 -292 36 -298 C 38 -302 37 -305 37 -308 C 40 -309 44 -312 44 -316 C 44 -319 38 -324 36 -330 C 35 -348 22 -360 4 -360 C -16 -360 -30 -346 -30 -326 C -30 -312 -24 -300 -14 -294 C -6 -290 4 -289 12 -289 Z';
    const headArt = (C, hair) => `${cut(HEAD, C.skin)}<path d="M -6 -328 C 0 -330 4 -324 3 -318 C 2 -313 -2 -312 -5 -314 Z" fill="${C.skinSh}"/>${hair}`;
    const youHair = cut('M 32 -340 C 34 -356 22 -368 2 -369 C -18 -369 -33 -356 -34 -336 C -35 -320 -31 -306 -25 -298 L -18 -300 C -16 -308 -12 -316 -10 -322 L -6 -331 C 0 -333 4 -330 6 -322 L 9 -322 C 10 -334 20 -340 32 -340 Z', Y.hair);
    const themHair = cut('M 36 -337 C 37 -355 22 -367 2 -367 C -18 -367 -33 -353 -32 -334 C -32 -322 -29 -311 -25 -304 L -17 -305 C -17 -315 -14 -325 -8 -330 C 2 -336 16 -339 28 -339 C 31 -339 34 -338 36 -337 Z', T.hair) +
      cut('M -9 -317 C -5 -309 3 -304 13 -303 C 21 -302 30 -303 37 -305 C 38 -300 36 -294 32 -291 C 26 -287 16 -286 8 -287 C -2 -289 -10 -296 -12 -304 C -12 -310 -11 -314 -9 -317 Z', T.hair, -1, 1.5);
    const hand = (col) => cut('M 142 -186 C 152 -191 166 -189 176 -181 C 182 -176 182 -171 176 -170 L 146 -170 C 140 -172 138 -182 142 -186 Z', col);
    const shoe = (C, ox) => `<g transform="translate(${ox} 0)">${cut('M 74 -22 C 74 -30 86 -32 94 -26 L 116 -14 C 124 -10 124 0 116 0 L 76 0 C 70 0 70 -12 74 -22 Z', C.shoe)}<path d="M 70 -4 H 122.6 C 123 -1.5 121.5 0 118 0 H 74 C 71 0 70 -1.5 70 -4 Z" fill="${C.sole}"/></g>`;

    // you: sitting at the table, facing +x (toward the laptop)
    const YOU_X = -342, YOU_Z = 40;
    const youRoot = group(root, `translate3d(${YOU_X}px,0px,${YOU_Z}px)`);
    const youG = pop(youRoot, 0, 0, 0, 'rx', 0.3, 0.42);
    // the chair: four legs, a seat, two back posts and two rails, all solid
    const WOOD = '#8d6c52';
    for (const [x, z] of [[-58, -33], [-58, 33], [26, -33], [26, 33]]) box(youG, x, -48, z, 7, 96, 7, WOOD, { lx: YOU_X + x });
    box(youG, -16, -100, 0, 98, 8, 76, WOOD, { lx: YOU_X - 16 });
    const backG = group(youG, 'translate3d(-58px,-104px,0px) rotateZ(-7deg)');
    for (const z of [-33, 33]) box(backG, 0, -68, z, 7, 136, 7, WOOD, { lx: YOU_X - 66 });
    box(backG, 0, -116, 0, 6, 32, 73, WOOD, { lx: YOU_X - 66 });
    box(backG, 0, -72, 0, 6, 10, 73, WOOD, { lx: YOU_X - 66 });

    const yFarLeg = part(youG, -56, -146, 186, 150, -14, `${limb('M -30 -120 L 76 -123 L 80 -22', 29, Y.pantF)}${shoe(Y, 0)}`);
    const youUpper = group(youG);
    const yFarArm = part(youUpper, -14, -280, 172, 120, -26, limb('M 8 -252 L 54 -197 L 138 -180', 22, Y.swFar), [8, -252]);
    const yFarHand = part(youUpper, 130, -198, 54, 34, -26.6, `<g transform="translate(-6 -1)">${hand(Y.skinSh)}</g>`, [138, -178]);
    const yTorso = part(youUpper, -66, -306, 126, 206, 0, `
      ${cut('M 2 -300 L 22 -300 L 24 -266 L 0 -266 Z', Y.skinSh)}
      ${cut('M -48 -104 C -54 -150 -48 -205 -36 -238 C -28 -260 -10 -272 10 -272 C 30 -272 44 -262 48 -244 C 52 -222 46 -186 42 -160 C 39 -140 44 -120 52 -104 Z', Y.sw)}
      <path d="M -48 -104 C -54 -150 -48 -205 -36 -238 C -31 -252 -23 -262 -12 -268 C -24 -246 -32 -200 -33 -152 C -34 -130 -32 -116 -30 -104 Z" fill="${Y.swSh}"/>
      <path d="M -4 -271 C 4 -277 18 -277 26 -271 C 18 -267 4 -267 -4 -271 Z" fill="${Y.swFar}"/>`, [0, -110], false, Y.edge);
    const yNearLeg = part(youG, -54, -146, 190, 150, 14, `${limb('M -28 -119 L 82 -121 L 87 -22', 30, Y.pant)}${shoe(Y, 6)}`);
    const YS = (a) => `<g transform="translate(10 -292) scale(1.12) translate(-10 292)">${a}</g>`;
    const yHead = part(youUpper, -50, -386, 112, 110, 2, YS(headArt(Y, youHair)), [10, -292], false, '#6b4a3a');
    const yNearArm = part(youUpper, -8, -280, 170, 120, 26, limb('M 12 -250 L 60 -194 L 144 -178', 23, Y.sw), [12, -250]);
    const yNearHand = part(youUpper, 136, -196, 54, 32, 26.6, hand(Y.skin), [146, -178]);

    // them: standing by the stove, facing -x (toward the table), holding a wooden spoon
    const THEM_X = 382, THEM_Z = -110;
    const themRoot = group(root);
    const themShadow = plane(themRoot, 190, 70, 'translate3d(46px,-0.6px,0px) rotateX(90deg)', 'radial-gradient(closest-side, rgba(50,30,12,0.3), rgba(50,30,12,0.12) 60%, rgba(50,30,12,0))');
    const themG = pop(themRoot, 0, 0, 0, 'rx', 0.38, 0.42);
    const themWalk = group(themG);
    const M = true;
    const tFarArm = part(themWalk, -20, -376, 66, 150, -22, `${limb('M 4 -354 L 0 -284 L 24 -254', 20, T.swFar)}${cut('M 18 -250 a 8 8 0 1 0 16 0 a 8 8 0 1 0 -16 0', T.skinSh)}`, [4, -354], M);
    const tFarLeg = part(themWalk, -46, -232, 92, 236, -11, `${limb('M -4 -210 L -9 -118 L -13 -24', 28, T.pantF)}${shoe(T, -96)}`, [-4, -212], M);
    const tTorso = part(themWalk, -48, -398, 98, 208, 0, `
      ${cut('M 1 -394 L 23 -394 L 25 -366 L -1 -366 Z', T.skinSh)}
      ${cut('M -32 -198 C -37 -250 -36 -312 -29 -350 C -22 -372 -6 -381 10 -381 C 28 -380 41 -368 43 -346 C 46 -312 43 -262 39 -198 Z', T.sw)}
      <path d="M -32 -198 C -37 -250 -36 -312 -29 -350 C -25 -362 -18 -371 -8 -376 C -20 -352 -24 -300 -23 -250 C -22 -230 -21 -212 -20 -198 Z" fill="${T.swSh}"/>
      <path d="M -3 -373 C 5 -380 19 -380 27 -373 C 19 -369 5 -369 -3 -373 Z" fill="${T.swFar}"/>`, [0, -210], M, '#7c828d');
    const tNearLeg = part(themWalk, -36, -232, 96, 236, 11, `${limb('M 4 -210 L 10 -118 L 8 -24', 28, T.pant)}${shoe(T, -76)}`, [4, -212], M);
    const tApron = part(themWalk, -46, -384, 100, 244, 13, `
      ${line('M 18 -341 C 12 -356 6 -366 1 -377', 4, T.apronDk)}
      ${cut('M 14 -342 C 10 -300 8 -250 6 -204 L 4 -150 C 18 -144 34 -144 48 -150 L 46 -204 C 44 -250 42 -300 38 -342 Z', T.apron)}
      ${line('M 6 -232 L -30 -232', 4.5, T.apronDk)}
      ${cut('M 16 -214 L 40 -214 L 40 -190 C 40 -186 38 -184 34 -184 L 22 -184 C 18 -184 16 -186 16 -190 Z', T.apronSh, -1, 1.5)}`, [0, -210], M);
    const TS = (a) => `<g transform="translate(10 -382) scale(1.06) translate(-10 382)"><g transform="translate(0 -90)">${a}</g></g>`;
    const tHead = part(themWalk, -44, -470, 100, 100, 2, TS(headArt(T, themHair)), [10, -382], M, '#5a3c2b');
    const tNearUpper = part(themWalk, -10, -376, 44, 112, 22, limb('M 8 -356 L 14 -286', 20, T.sw), [8, -356], M);
    const tNearFore = part(themWalk, 0, -392, 116, 124, 22.6, `
      ${limb('M 50 -290 L 99 -368', 5, '#c99b62', 1.2, 2.4)}${cut('M 95 -375 a 7 10.5 32 1 0 14 0 a 7 10.5 32 1 0 -14 0', '#b98853', 1.2, 2.4)}
      ${limb('M 14 -286 L 56 -306', 20, T.sw)}
      ${cut('M 54 -314 C 58 -320 68 -320 72 -313 C 75 -307 72 -300 65 -299 C 58 -298 53 -303 54 -314 Z', T.skin)}`, [14, -286], M);
    const themParts = [tFarArm, tFarLeg, tTorso, tNearLeg, tApron, tHead, tNearUpper, tNearFore].flatMap((q) => (q.edge ? [q, q.edge] : [q]));

    // ---- the lock: a glass dome around you that sinks into the floor and is cut off there ----
    const LOCK = { x: -236, y: -156, z: 40, r: 300 };
    const R2 = LOCK.r * 2;
    // the dome lives in a second, identical 3D world drawn on top of the kitchen, so the browser never has to
    // cut every plane it passes through; it is see-through, and its floor cut is done with a clip below
    const world2 = document.createElement('div');
    world2.className = 'world';
    world.parentNode.appendChild(world2);
    const bubbleG = group(world2);
    const bubble = plane(bubbleG, R2, R2, null, null, 'two');
    bubble.innerHTML = `<div class="fill" style="border-radius:50%;background:radial-gradient(circle closest-side, rgba(${AR},0) 0 58%, rgba(${AR},0.05) 76%, rgba(${AR},0.15) 90%, rgba(${lighten(ACC, 0.45)},0.42) 97.6%, rgba(${lighten(ACC, 0.9)},0.85) 99.2%, rgba(${AR},0) 100%)"></div>` +
      `<div class="fill">${svg(R2, R2, `
      <defs><linearGradient id="scSpec" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".9"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient></defs>
      <g transform="translate(${R2} 0) scale(-1 1)">
      <path d="M ${R2 * 0.14} ${R2 * 0.42} A ${R2 * 0.38} ${R2 * 0.38} 0 0 1 ${R2 * 0.44} ${R2 * 0.12} A ${R2 * 0.42} ${R2 * 0.42} 0 0 0 ${R2 * 0.14} ${R2 * 0.42} Z" fill="url(#scSpec)" opacity=".6"/>
      <path d="M ${R2 * 0.115} ${R2 * 0.36} A ${R2 * 0.43} ${R2 * 0.43} 0 0 1 ${R2 * 0.36} ${R2 * 0.085}" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" opacity=".75"/></g>`)}</div>` +
      `<div class="fill" style="opacity:0;border-radius:50%;background:radial-gradient(circle closest-side, rgba(${AR},0) 0 70%, rgba(${AR},0.18) 88%, rgba(${lighten(ACC, 0.6)},0.7) 98%, rgba(${AR},0) 100%)"></div>`;
    const flash = bubble.lastElementChild;
    function domeClip(yawD, pitchD, sc) {
      const yw = yawD * Math.PI / 180, al = -pitchD * Math.PI / 180;
      const R = [Math.cos(yw), 0, Math.sin(yw)], Dn = [-Math.sin(al) * Math.sin(yw), Math.cos(al), Math.sin(al) * Math.cos(yw)];
      const r = LOCK.r, h = -LOCK.y / sc, v0 = h / Math.cos(al);
      if (v0 >= r) return 'none';
      const rf = Math.sqrt(r * r - h * h), a0 = Math.asin(v0 / r);
      const pts = [];
      // circle: from the right crossing, up over the top, to the left crossing (v down is positive)
      for (let i = 0; i <= 40; i++) {
        const a = a0 - i / 40 * (Math.PI + 2 * a0);
        pts.push([r * Math.cos(a), r * Math.sin(a)]);
      }
      // floor circle, front half: the points that come out lowest on screen
      const ring = [];
      for (let i = 0; i < 72; i++) {
        const f = i / 72 * 2 * Math.PI, d = [rf * Math.cos(f), h, rf * Math.sin(f)];
        ring.push([d[0] * R[0] + d[2] * R[2], d[0] * Dn[0] + d[1] * Dn[1] + d[2] * Dn[2]]);
      }
      const Rt = pts[0];
      const front = ring.filter((q) => q[1] >= v0 - 0.5).sort((a, b) => a[0] - b[0]);
      for (const q of front) pts.push(q);
      pts.push(Rt);
      return 'polygon(' + pts.map(([u, v]) => `${(r + u).toFixed(1)}px ${(r + v).toFixed(1)}px`).join(',') + ')';
    }
    // where the dome meets the floor: a ring of light, slowly turning
    const ringR = Math.sqrt(LOCK.r * LOCK.r - LOCK.y * LOCK.y);
    const ringG = group(root);
    const RR = ringR + 6, circ = 2 * Math.PI * ringR;
    const ring = plane(ringG, RR * 2, RR * 2, 'rotateX(90deg)', null, 'two');
    ring.innerHTML = svg(RR * 2, RR * 2, `
      <circle cx="${RR}" cy="${RR}" r="${ringR}" fill="none" stroke="rgba(${AR},0.3)" stroke-width="8"/>
      <circle cx="${RR}" cy="${RR}" r="${ringR}" fill="none" stroke="rgb(${lighten(ACC, 0.45)})" stroke-width="2"/>
      <circle cx="${RR}" cy="${RR}" r="${ringR}" fill="none" stroke="#fff" stroke-width="2.4" stroke-linecap="round" stroke-dasharray="${circ * 0.16} ${circ * 0.34}"/>`);

    // screen glow: soft light in front of the screen
    const glowG = group(root);
    const screenGlow = plane(glowG, 240, 190, null, 'radial-gradient(closest-side, rgba(220,236,250,0.3), rgba(220,236,250,0.08) 55%, rgba(220,236,250,0))');

    // tiles layer
    const tileLayer = group(root);

    const anchors = {
      D,
      LOCK,
      MOUTH_YOU: [YOU_X + 42, -306, YOU_Z + 3],
      MOUTH_THEM: [THEM_X - 41, -394, THEM_Z + 3],
      SCREEN: [-108, -236, 40],
      LIDTOP: [-84, -296, 40],
      // flat tops a falling word can land on: table, counter (x0, x1, z0, z1, y)
      SURFACES: [[-310, 150, -80, 160, -160], [333, 697, -402, -246, -190]],
    };
    const miniField = screen.querySelector('#miniField');

    // ---------- per frame ----------
    let lastIntro = -1, lastThemIn = -1, lastLock = -1, lastCut = -1, lastSec = -1;
    function update(s) {
      const cam = s.cam;
      const t = reduce ? 0 : s.now / 1000;
      const bill = `rotateY(${-cam.yaw}deg) rotateX(${-cam.pitch}deg)`;
      if (s.intro !== lastIntro) {
        lastIntro = s.intro;
        applyPops(s.intro);
        const k = (d, dur) => smooth(clamp((s.intro - d) / dur, 0, 1));
        lid.style.transform = `rotateX(${-90 + 102 * backOut(clamp((s.intro - 0.5) / 0.4, 0, 1), 0.8)}deg)`;
        const on = k(0.55, 0.35);
        floorPool.style.opacity = wallPool.style.opacity = on;
        lampGlow.style.opacity = on;
        steamG.style.visibility = s.intro > 0.7 ? 'visible' : 'hidden';
      }
      steamG.style.transform = `translate3d(450px,-198px,-330px) ${bill}`;
      lampGlow.style.transform = `translate3d(0px,-436px,0px) ${bill}`;

      // you: breathing, a little nod while talking, typing hands
      const br = Math.sin(t * 1.9);
      const talkY = s.youTalks && !reduce ? 1 : 0;
      youUpper.style.transform = `translate3d(0px,${(-br * 0.9).toFixed(2)}px,0px)`;
      yTorso.set(br * 0.35);
      yHead.set(talkY * (1.6 * Math.sin(t * 4.3) + 0.9 * Math.sin(t * 7.1)) - 1.5);
      const tp = reduce ? 0 : 1;
      yNearHand.set(tp * Math.max(0, Math.sin(t * 11)) * -3.5);
      yFarHand.set(tp * Math.max(0, Math.sin(t * 11 + 2.2)) * -3.5);
      yNearArm.set(tp * Math.sin(t * 1.9) * 0.4);
      yFarArm.set(tp * Math.sin(t * 1.9 + 0.4) * 0.4);

      // them: walk in, then talk and wave the spoon
      const tin = s.themIn;
      const walk = tin < 1 ? Math.min(1, (1 - tin) * 5) : 0;
      const ph = (1 - tin) * 320 / 46 * Math.PI;
      // until they walk in, nothing of theirs needs updating
      if (tin > 0.001 || lastThemIn > 0.001 || lastThemIn === -1) {
        themRoot.style.transform = `translate3d(${THEM_X + (1 - tin) * 320}px,0px,${THEM_Z}px)`;
        themWalk.style.transform = `translate3d(0px,${(-Math.abs(Math.sin(ph)) * 5 * walk).toFixed(2)}px,0px)`;
        tNearLeg.set(Math.sin(ph) * 16 * walk);
        tFarLeg.set(-Math.sin(ph) * 16 * walk);
        if (tin !== lastThemIn) {
          lastThemIn = tin;
          const op = clamp(tin * 1.6, 0, 1);
          for (const p of themParts) p.el.style.opacity = op;
          themShadow.style.opacity = op;
          themRoot.style.visibility = tin > 0.001 ? 'visible' : 'hidden';
      }
      const talkT = s.themTalks && !reduce && tin > 0.9 ? 1 : 0;
      const bt = Math.sin(t * 1.7 + 1);
      tTorso.set(bt * 0.3);
      tApron.set(bt * 0.3);
      tHead.set(talkT * (2 * Math.sin(t * 3.9) + 1 * Math.sin(t * 6.3)) + bt * 0.4);
      const g1 = talkT ? Math.sin(t * 2.6) : 0;
      // the forearm bends at the elbow and swings with the upper arm from the shoulder, so the elbow never opens up
      const arm = walk * Math.sin(ph) * -10 + g1 * 4 + bt * 0.5;
      tNearUpper.set(arm);
      tNearFore.set(talkT * (Math.sin(t * 5.2) * 6 - 3), `translate(6px,-70px) rotate(${-arm}deg) translate(-6px,70px)`);
      tFarArm.set(walk * Math.sin(ph) * 10 + bt * 0.6);
      }

      // lock dome and ring
      if (s.lock > 0.001) world2.style.transform = world.style.transform;
      const lk = s.lock;
      if (lk !== lastLock) {
        lastLock = lk;
        bubble.style.opacity = ring.style.opacity = lk;
        floorGlow.style.opacity = lk;
        bubbleG.style.visibility = ringG.style.visibility = lk > 0.001 ? 'visible' : 'hidden';
      }
      if (lk > 0.001) {
        const sc = Math.max(0.001, backOut(clamp(lk, 0, 1), 0.6));
        bubbleG.style.transform = `translate3d(${LOCK.x}px,${LOCK.y}px,${LOCK.z}px) ${bill} scale(${sc})`;
        // the dome faces the camera. Cut it where it meets the floor: the circle above the floor line, then the
        // front half of the floor circle as seen from the camera (orthographic, close enough at this distance)
        const key = `${cam.yaw.toFixed(1)},${cam.pitch.toFixed(1)},${sc.toFixed(3)}`;
        if (key !== lastCut) { lastCut = key; bubble.style.clipPath = domeClip(cam.yaw, cam.pitch, sc); }
        flash.style.opacity = (s.hit * lk).toFixed(3);
        ringG.style.transform = `translate3d(${LOCK.x}px,-0.6px,${LOCK.z}px) rotateY(${(t * 24) % 360}deg) scale(${sc})`;
      }

      // the clock's second hand ticks with the real time
      if (!reduce) {
        const ms = Date.now() % 60000, sec = Math.floor(ms / 1000), f = Math.min(1, (ms % 1000) / 140);
        const a = (sec - 1 + (1 - (1 - f) * (1 - f))) * 6;
        if (a !== lastSec) { lastSec = a; secHand.style.transform = `translate3d(150px,-470px,4px) rotate(${a.toFixed(2)}deg)`; }
      }

      glowG.style.transform = `translate3d(-128px,-236px,40px) ${bill}`;
      screenGlow.style.opacity = s.screen;
      screenLight.style.opacity = 0.35 + s.screen * 0.65;
    }

    return { anchors, tileLayer, miniField, update };
  }
  return { build };
})();
