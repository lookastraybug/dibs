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
      `radial-gradient(1150px 820px at ${fx(LAMP_X)}px ${fz(40)}px, rgba(52,34,18,0) 32%, rgba(52,34,18,0.24) 100%)`,
      // planks
      `repeating-linear-gradient(90deg, rgba(120,84,48,0.11) 0 1px, rgba(0,0,0,0) 1px 70px)`,
      `repeating-linear-gradient(90deg, rgba(255,255,255,0.05) 0 70px, rgba(120,84,48,0.035) 70px 140px, rgba(255,255,255,0.0) 140px 210px)`,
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
    floorPool.style.background = `radial-gradient(480px 330px at ${fx(LAMP_X)}px ${fz(44)}px, rgba(255,224,165,0.5), rgba(255,224,165,0.18) 55%, rgba(255,224,165,0) 100%)`;
    floor.appendChild(floorPool);
    const floorGlow = document.createElement('div');
    floorGlow.className = 'fill';
    floorGlow.style.cssText = `opacity:0;background:radial-gradient(250px 200px at ${fx(-228)}px ${fz(40)}px, rgba(54,171,243,0.30), rgba(54,171,243,0.10) 60%, rgba(54,171,243,0) 100%)`;
    floor.appendChild(floorGlow);

    // board edges: paper-board thickness, lit on the top lip
    const edge = (c) => `linear-gradient(180deg, ${tone(c, 1.1, 0.4)} 0 2px, ${tone(c, 0.94)} 2px, ${tone(c, 0.86)} 100%)`;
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
    wallPool.style.background = `radial-gradient(560px 360px at ${wx(LAMP_X)}px ${wy(-300)}px, rgba(255,212,145,0.62), rgba(255,212,145,0.2) 50%, rgba(255,212,145,0) 100%)`;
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
    plane(wallG, 16, H, `translate3d(${W / 2}px,${-H / 2}px,-8px) rotateY(90deg)`, 'linear-gradient(180deg,#e3d8c8,#d6c9b6)');
    plane(wallG, 16, H, `translate3d(${-W / 2}px,${-H / 2}px,-8px) rotateY(-90deg)`, 'linear-gradient(180deg,#e9dfd0,#dacdbb)');

    // window frame stands a little off the wall, curtains a little more
    const frame = plane(wallG, winW + 36, winH + 36, `translate3d(-500px,${-391}px,6px)`, null);
    frame.innerHTML = svg(winW + 36, winH + 36, `
      <path fill-rule="evenodd" d="M0 0 H${winW + 36} V${winH + 36} H0 Z M18 18 V${winH + 18} H${winW + 18} V18 Z" fill="#f8f3ea"/>
      <rect x="18" y="18" width="${winW}" height="3" fill="#e0d6c8"/><rect x="18" y="18" width="3" height="${winH}" fill="#e6ddd0"/>
      <rect x="${18 + winW / 2 - 4}" y="18" width="8" height="${winH}" fill="#f8f3ea"/><rect x="${18 + winW / 2 + 4}" y="18" width="2" height="${winH}" fill="#000" opacity=".22"/>
      <rect x="18" y="${18 + winH / 2 - 4}" width="${winW}" height="8" fill="#f8f3ea"/><rect x="18" y="${18 + winH / 2 + 4}" width="${winW}" height="2" fill="#000" opacity=".22"/>
      <rect x="0" y="0" width="${winW + 36}" height="2" fill="#fff" opacity=".7"/>
      <rect x="${winW + 34}" y="0" width="2" height="${winH + 36}" fill="#d9cfc0"/>`);
    box(wallG, -500, -240, 14, 336, 9, 28, { top: '#fbf6ee', front: '#e7ddcf', left: '#efe7dc', right: '#ddd2c3' });
    // curtains: soft folds, hung from a thin rod
    const curtain = (flip) => svg(78, 336, `
      <defs><linearGradient id="scCur${flip ? 'R' : 'L'}" x1="0" y1="0" x2="1" y2="0">
        <stop offset="0" stop-color="#d7cab6"/><stop offset=".16" stop-color="#ece2d2"/><stop offset=".3" stop-color="#d9ccb8"/><stop offset=".46" stop-color="#efe6d7"/><stop offset=".62" stop-color="#d6c8b3"/><stop offset=".8" stop-color="#ebe1d1"/><stop offset="1" stop-color="#d2c4ae"/>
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
      <circle cx="32" cy="32" r="2.4" fill="#d5573c"/>`);

    // ---- kitchen counter (pops up) ----
    const counterG = pop(root, 0, 0, 0, 'sy', 0.12, 0.42);
    const CAB = '#b4c3ad';
    const cab = box(counterG, 515, -89, -326, 350, 178, 148, { front: CAB, left: tone(CAB, 0.88, 0.2) });
    cab.front.innerHTML = svg(350, 178, `
      <defs><linearGradient id="scCabL" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#fff" stop-opacity=".12"/><stop offset="1" stop-color="#2c3a26" stop-opacity=".12"/></linearGradient>
      <linearGradient id="scCabB" x1="0" y1="0" x2="0" y2="1"><stop offset=".7" stop-color="#2c3a26" stop-opacity="0"/><stop offset="1" stop-color="#2c3a26" stop-opacity=".16"/></linearGradient>
      <linearGradient id="scOven" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3a3f45"/><stop offset="1" stop-color="#23272c"/></linearGradient></defs>
      <rect width="350" height="178" fill="url(#scCabL)"/>
      <g fill="none" stroke="#8fa087" stroke-width="1.4">
        <rect x="6" y="8" width="98" height="38" rx="2"/><rect x="6" y="52" width="98" height="112" rx="2"/>
        <rect x="246" y="8" width="47" height="156" rx="2"/><rect x="299" y="8" width="45" height="156" rx="2"/>
      </g>
      <g fill="#c9d5c2" opacity=".55"><rect x="6" y="8" width="98" height="2"/><rect x="6" y="52" width="98" height="2"/><rect x="246" y="8" width="47" height="2"/><rect x="299" y="8" width="45" height="2"/></g>
      <rect x="112" y="6" width="126" height="160" rx="3" fill="#d8dadd"/><rect x="112" y="6" width="126" height="22" rx="3" fill="#e9ebed"/>
      <g fill="#8e939a">${[138, 162, 188, 212].map((x) => `<circle cx="${x}" cy="17" r="4.5"/>`).join('')}</g>
      <rect x="120" y="36" width="110" height="124" rx="3" fill="url(#scOven)"/><rect x="126" y="40" width="98" height="5" rx="2.5" fill="#c3c7cc"/>
      <rect x="132" y="58" width="86" height="88" rx="4" fill="#15181c"/><rect x="132" y="58" width="86" height="40" rx="4" fill="#fff" opacity=".05"/>
      <g fill="#c7a46b"><rect x="44" y="25" width="22" height="4" rx="2"/><rect x="88" y="62" width="4" height="22" rx="2"/><rect x="284" y="62" width="4" height="22" rx="2"/><rect x="304" y="62" width="4" height="22" rx="2"/></g>
      <rect y="166" width="350" height="12" fill="#5e6b58"/>
      <rect width="350" height="178" fill="url(#scCabB)"/>`);
    cab.left.innerHTML = `<div class="fill" style="background:linear-gradient(0deg,#5e6b58 0 12px,rgba(0,0,0,0) 12px)"></div>`;
    const ct = box(counterG, 515, -184, -324, 364, 12, 156, '#ece6dc', { lx: 515 });
    ct.top.style.background = `${GRAIN}, linear-gradient(90deg, rgba(255,236,200,0.22), rgba(0,0,0,0.04)), #efe9df`;
    ct.top.innerHTML = svg(364, 156, `
      <rect x="78" y="24" width="150" height="104" rx="8" fill="#2a2c31"/><rect x="78" y="24" width="150" height="104" rx="8" fill="none" stroke="#4a4d54" stroke-width="2"/>
      <circle cx="116" cy="74" r="30" fill="none" stroke="#c8513a" stroke-width="3" opacity=".75"/><circle cx="116" cy="74" r="22" fill="none" stroke="#c8513a" stroke-width="2" opacity=".45"/>
      <circle cx="190" cy="74" r="24" fill="none" stroke="#45484f" stroke-width="2.5"/><circle cx="190" cy="74" r="16" fill="none" stroke="#45484f" stroke-width="1.5"/>
      <rect x="84" y="30" width="138" height="30" rx="6" fill="#fff" opacity=".05"/>`);
    // a pot on the stove (faceted enamel), steam above it
    const potG = pop(root, 450, -190, -330, 's', 0.42, 0.36);
    cylinder(potG, 36, 42, 12, '#cf6248', -0.95, 0.3, (c) => `linear-gradient(180deg, #f1e8dc 0 4px, ${c} 4px, ${c} 88%, rgba(0,0,0,0.12) 100%), ${c}`);
    plane(potG, 80, 80, 'translateY(-43px) rotateX(90deg)', null).innerHTML = disc(12, 80, 'url(#scLid)', `<defs><radialGradient id="scLid"><stop offset=".6" stop-color="#c25640"/><stop offset=".64" stop-color="#a94632"/><stop offset=".93" stop-color="#bd543e"/><stop offset="1" stop-color="#8f3b2a"/></radialGradient></defs>`);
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
      `radial-gradient(230px 150px at 220px 122px, rgba(255,232,186,0.55), rgba(255,232,186,0) 100%)`,
      `repeating-linear-gradient(90deg, rgba(120,78,36,0.07) 0 2px, rgba(0,0,0,0) 2px 23px, rgba(120,78,36,0.05) 23px 24px, rgba(0,0,0,0) 24px 57px)`,
      GRAIN, tone(OAK, 1.04, 0.4)].join(',');
    top.top.innerHTML = `<div class="fill" style="background:radial-gradient(120px 90px at 92px 120px, rgba(150,205,250,0.3), rgba(150,205,250,0))"></div>` +
      `<div style="position:absolute;left:286px;top:168px;width:76px;height:56px;transform:rotate(-9deg)">${svg(76, 56, `
        <rect x="1" y="3" width="72" height="52" rx="3" fill="${SHD}"/><rect width="72" height="52" rx="3" fill="#3f5b73"/><rect x="5" y="0" width="67" height="52" rx="2" fill="#fbf8f1"/>
        ${line('M14 12 H62 M14 20 H58 M14 28 H62 M14 36 H44', 1.2, '#c9c3b8')}<path d="M24 46 L70 40" stroke="#2b2b2e" stroke-width="2.4" stroke-linecap="round"/>`)}</div>`;
    top.front.style.background = `linear-gradient(180deg, ${tone(OAK, 1.08, 0.5)} 0 1.5px, ${tone(OAK, 0.9)} 1.5px, ${tone(OAK, 0.8)} 100%)`;
    for (const [lx, lz] of [[-212, -102], [212, -102], [-212, 102], [212, 102]]) box(tableG, lx, -73, lz, 12, 146, 12, '#bf9566', { lx: -80 + lx, noTop: true });
    for (const z of [-100, 100]) plane(tableG, 400, 12, `translate3d(0px,-140px,${z + 6}px)`, tone(OAK, 0.78));

    // laptop: keyboard, trackpad, a glowing screen that faces you
    const lap = group(tableG, 'translate3d(-70px,-160px,0px) rotateY(-90deg)');
    const AL = '#d7dae0';
    const base = box(lap, 0, -5, 0, 200, 10, 140, { top: AL, front: '#bfc3ca', right: '#c7cad1' }, { back: '#c3c6cd' });
    base.top.style.background = `linear-gradient(0deg, rgba(160,205,245,0.0) 40%, rgba(160,205,245,0.22) 100%), ${AL}`;
    base.top.innerHTML = `<div style="position:absolute;left:12px;top:9px;right:12px;height:64px;border-radius:5px;background:#9ea2aa;padding:3px">
        <div style="width:100%;height:100%;border-radius:3px;background:repeating-linear-gradient(90deg,rgba(0,0,0,0) 0 12px,#9ea2aa 12px 14px),repeating-linear-gradient(180deg,rgba(0,0,0,0) 0 10.5px,#9ea2aa 10.5px 12px),linear-gradient(180deg,#3b3e44,#2c2f34)"></div></div>
      <div style="position:absolute;left:68px;top:84px;width:64px;height:44px;border-radius:5px;background:#cfd2d8;box-shadow:inset 0 0 0 1px #c2c5cc"></div>`;
    const hinge = group(lap, 'translate3d(0px,-10px,-70px)');
    const lid = group(hinge, 'rotateX(12deg)');
    const screen = plane(lid, 200, 132, 'translate3d(0px,-66px,1px)', '#16171b');
    screen.style.borderRadius = '7px 7px 2px 2px';
    screen.innerHTML = `<div class="scr">
        <div class="scr-bar"><i></i><i></i><i></i></div>
        <div class="scr-doc"><b></b><b></b><b style="width:46%"></b></div>
        <div id="miniField"></div></div>`;
    const screenLight = plane(lid, 186, 112, 'translate3d(0px,-68px,1.6px)', 'radial-gradient(closest-side, rgba(255,255,255,0.5), rgba(220,238,255,0.12) 70%, rgba(220,238,255,0))');
    plane(lid, 200, 132, 'translate3d(0px,-66px,-1px) rotateY(180deg)', 'linear-gradient(160deg,#dfe2e7,#c4c8cf)').style.borderRadius = '7px 7px 2px 2px';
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
      f.innerHTML = svg(wb, slant, `<defs><linearGradient id="scF${i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${tone('#33403c', k + 0.35, 0.3)}"/><stop offset=".14" stop-color="${c}"/><stop offset=".92" stop-color="${c}"/><stop offset=".96" stop-color="#e9c58a"/><stop offset="1" stop-color="#fff0cf"/></linearGradient></defs>
        <polygon points="${(wb - wt) / 2},0 ${(wb + wt) / 2},0 ${wb},${slant} 0,${slant}" fill="url(#scF${i})"/>`);
    }
    plane(lampG, 2 * RB, 2 * RB, `translate3d(0px,${SH_TOP + SH_H - 1}px,0px) rotateX(-90deg)`, null).innerHTML = disc(NF, 2 * RB, 'url(#scBulb)', `<defs><radialGradient id="scBulb"><stop offset=".22" stop-color="#fffaf0"/><stop offset=".4" stop-color="#ffe6b5"/><stop offset="1" stop-color="#f6cf8e"/></radialGradient></defs>`);
    plane(lampG, 2 * RT + 2, 2 * RT + 2, `translate3d(0px,${SH_TOP}px,0px) rotateX(90deg)`, null).innerHTML = disc(NF, 2 * RT + 2, '#3c4a46');
    box(lampG, 0, SH_TOP - 8, 0, 14, 16, 14, '#b8925a', { lx: LAMP_X });
    const lampGlow = plane(lampG, 300, 240, null, 'radial-gradient(closest-side, rgba(255,226,170,0.5), rgba(255,226,170,0.16) 45%, rgba(255,226,170,0) 100%)');

    // ---- people: layered paper flats ----
    const Y = { skin: '#efc19d', skinSh: '#d9a481', skinDeep: '#c4896a', hair: '#35261f', hairHi: '#5a4439', sw: '#36abf3', swSh: '#2391db', swDeep: '#1b7bc0', swHi: '#86cff9', pantN: '#36445f', pantF: '#2a344a', shoe: '#2b2b30', sole: '#efe9e0' };
    const T = { skin: '#bd8662', skinSh: '#a57052', skinDeep: '#8d5b3f', hair: '#221b18', hairHi: '#433630', sw: '#b8bdc6', swSh: '#9ca2ad', swDeep: '#878d98', swHi: '#d8dbe0', apron: '#d2bc96', apronSh: '#b8a07a', apronDk: '#9b835f', pantN: '#43464e', pantF: '#34373e', shoe: '#2b2a2c', sole: '#ebe5dc' };
    const FACE = 'M 8 -290 C 18 -289 28 -290 33 -295 C 36 -298 37 -302 36 -305 C 38 -307 38 -310 36 -312 C 41 -313 46 -315 45 -319 C 44 -323 38 -326 37 -331 C 37 -340 32 -352 20 -356 C 4 -361 -18 -356 -24 -340 C -28 -328 -26 -310 -18 -300 C -12 -293 -2 -290 8 -290 Z';
    const headArt = (C, id, hair) => `
      <defs><linearGradient id="${id}" gradientUnits="userSpaceOnUse" x1="-26" y1="0" x2="44" y2="0"><stop offset="0" stop-color="${C.skinSh}"/><stop offset=".55" stop-color="${C.skin}"/><stop offset="1" stop-color="${tone(C.skin, 1.05, 0.3)}"/></linearGradient></defs>
      ${cut(FACE, `url(#${id})`)}
      <path d="M 34 -296 C 26 -291 16 -290 8 -290" fill="none" stroke="${C.skinDeep}" stroke-width="1.2" opacity=".35"/>
      <ellipse cx="22" cy="-309" rx="6" ry="3.6" fill="#e2735a" opacity=".16"/>
      <path d="M 37.5 -313.5 C 40.5 -313.6 43.5 -315.5 44.6 -318.5" fill="none" stroke="${C.skinDeep}" stroke-width="1.2" opacity=".6"/>
      <ellipse cx="27.5" cy="-325" rx="2.6" ry="3.4" fill="#2a211d"/>
      <path d="M 23.5 -328.6 C 26 -330.2 29.4 -330 31.4 -327.8" fill="none" stroke="#2a211d" stroke-width="1.3" stroke-linecap="round"/>
      <path d="M 21 -334.5 Q 26.5 -337.6 32 -335" fill="none" stroke="${C.hair}" stroke-width="2.2" stroke-linecap="round"/>
      ${hair}
      ${cut('M -2 -327 C 4 -327 6 -320 5 -315 C 4 -310 0 -308 -3 -310 Z', C.skinSh, -1, 1.5)}
      <path d="M 0 -322 C 3 -320 3 -315 0 -313" fill="none" stroke="${C.skinDeep}" stroke-width="1.3" stroke-linecap="round"/>`;
    const youHair = `${cut('M 40 -335 C 40 -352 26 -364 5 -364 C -16 -364 -32 -352 -33 -334 C -34 -321 -31 -309 -25 -299 C -22 -297 -19 -299 -18 -303 C -16 -310 -13 -317 -8 -321 L -3 -313 L -2 -324 C 3 -331 10 -335 19 -337 C 25 -338 29 -335 33 -331 C 35 -333 38 -333 40 -335 Z', Y.hair)}
      <path d="M -20 -351 C -8 -360 10 -361 25 -354 C 10 -357 -5 -356 -20 -351 Z" fill="${Y.hairHi}"/>
      <path d="M 24 -348 C 30 -346 35 -342 38 -336" fill="none" stroke="${Y.hairHi}" stroke-width="1.4" opacity=".7"/>
      <path d="M -26 -330 C -24 -318 -22 -310 -21 -304" fill="none" stroke="${Y.hairHi}" stroke-width="1.2" opacity=".5"/>`;
    const themHair = `${cut('M -22 -369 m -14 0 a 14 14 0 1 0 28 0 a 14 14 0 1 0 -28 0', T.hair)}
      ${cut('M 38 -334 C 37 -352 22 -364 2 -363 C -18 -362 -31 -349 -31 -332 C -31 -318 -27 -306 -20 -298 C -17 -306 -13 -316 -9 -322 C -3 -330 8 -336 18 -338 C 26 -339 33 -337 38 -334 Z', T.hair)}
      <path d="M -18 -352 C -6 -360 10 -361 24 -355 C 10 -357 -4 -356 -18 -352 Z" fill="${T.hairHi}"/>
      <path d="M -27 -364 C -22 -372 -16 -374 -12 -372" fill="none" stroke="${T.hairHi}" stroke-width="1.6"/>
      <rect x="-16" y="-362" width="6" height="12" rx="2" fill="#c8553d" transform="rotate(-30 -13 -356)"/>`;
    const mouthArt = `<ellipse cx="33.4" cy="-306.6" rx="3.4" ry="2.7" fill="#6f3a30"/>`;
    const hand = (C) => `${cut('M 144 -186 C 154 -191 168 -189 178 -181 C 184 -176 185 -171 179 -170 L 148 -170 C 142 -171 140 -182 144 -186 Z', C.skin)}
      <path d="M 152 -184 C 158 -187 164 -186 167 -182 C 162 -181 157 -181 152 -184 Z" fill="${C.skinSh}"/>
      ${line('M 166 -176 L 176 -174', 1, C.skinDeep, 0.45)}`;
    const shoe = (C, ox) => `<g transform="translate(${ox} 0)">${cut('M 74 -22 C 74 -30 86 -32 94 -26 L 116 -14 C 124 -10 124 0 116 0 L 76 0 C 70 0 70 -12 74 -22 Z', C.shoe)}
      <path d="M 70 -5 L 122.5 -5 C 123 -2 122 0 118 0 L 74 0 C 71 0 70 -2 70 -5 Z" fill="${C.sole}"/>
      ${line('M 90 -24 L 96 -18 M 96 -21 L 102 -16', 1.2, '#55555c')}</g>`;

    // you: sitting at the table, facing +x (toward the laptop)
    const YOU_X = -342, YOU_Z = 40;
    const youRoot = group(root, `translate3d(${YOU_X}px,0px,${YOU_Z}px)`);
    const youG = pop(youRoot, 0, 0, 0, 'rx', 0.3, 0.42);
    const chairSide = (c, cs) => `${limb('M -60 -2 L -58 -100 L -71 -238', 8, c)}${limb('M 27 -2 L 27 -100', 8, c)}${limb('M -62 -99 L 33 -99', 9, c)}${limb('M -58 -44 L 27 -44', 5, cs)}
      ${line('M -58 -6 L -57 -96 M 25 -6 V -96', 1.4, '#fff', 0.14)}`;
    part(youG, -82, -250, 120, 254, -34, chairSide('#6f523d', '#5f4533'));
    const CH = '#8c684d';
    plane(youG, 100, 78, 'translate3d(-15px,-104px,0px) rotateX(90deg)', `linear-gradient(90deg, ${tone(CH, 1.0)}, ${tone(CH, 1.12, 0.5)}), ${CH}`);
    plane(youG, 78, 9, 'translate3d(34px,-99.5px,0px) rotateY(90deg)', tone(CH, 0.9), 'two');
    plane(youG, 72, 26, 'translate3d(-69px,-224px,0px) rotateY(90deg)', `linear-gradient(180deg, ${tone(CH, 1.08, 0.4)}, ${tone(CH, 0.86)})`, 'two').style.borderRadius = '3px';
    plane(youG, 72, 12, 'translate3d(-65.5px,-180px,0px) rotateY(90deg)', tone(CH, 0.86), 'two').style.borderRadius = '2px';
    const yFarLeg = part(youG, -56, -146, 186, 150, -14, `${limb('M -34 -121 L 76 -124', 33, Y.pantF)}${limb('M 76 -124 L 80 -20', 25, Y.pantF)}${shoe(Y, 0)}`);
    const youUpper = group(youG);
    const yFarArm = part(youUpper, -12, -280, 172, 120, -26, `${limb('M 8 -254 L 56 -196', 26, Y.swDeep)}${limb('M 56 -196 L 141 -179', 21, Y.swDeep)}${limb('M 135 -180.2 L 141 -179', 22, tone(Y.swDeep, 0.85))}`, [8, -254]);
    const yFarHand = part(youUpper, 130, -198, 54, 34, -26.6, `<g transform="translate(-6 -1)">${hand({ skin: Y.skinSh, skinSh: Y.skinDeep, skinDeep: Y.skinDeep })}</g>`, [138, -178]);
    const yTorso = part(youUpper, -66, -306, 126, 206, 0, `
      <defs><linearGradient id="scYt" gradientUnits="userSpaceOnUse" x1="-56" y1="0" x2="52" y2="0"><stop offset="0" stop-color="${Y.swSh}"/><stop offset=".55" stop-color="${Y.sw}"/><stop offset="1" stop-color="#4fb8f6"/></linearGradient></defs>
      ${cut('M 1 -302 L 23 -302 L 25 -270 L -1 -270 Z', Y.skinSh)}
      ${cut('M -50 -104 C -57 -150 -51 -200 -39 -236 C -31 -260 -12 -276 10 -276 C 30 -276 45 -264 49 -246 C 53 -222 47 -186 41 -160 C 37 -140 43 -120 53 -104 Z', 'url(#scYt)')}
      <path d="M -50 -104 C -57 -150 -51 -200 -39 -236 C -33 -252 -23 -264 -9 -271 C -23 -250 -34 -202 -36 -152 C -37 -132 -35 -116 -32 -104 Z" fill="${Y.swSh}" opacity=".75"/>
      <path d="M -6 -272 C 10 -279 32 -277 44 -263 C 28 -269 10 -269 -6 -272 Z" fill="${Y.swHi}" opacity=".85"/>
      <path d="M -51 -104 L 53 -104 C 51 -108 50 -112 49 -114 C 18 -112 -20 -112 -52 -114 Z" fill="${Y.swDeep}" opacity=".35"/>
      <path d="M -4 -273 C 4 -280 18 -280 27 -273 C 18 -269 4 -269 -4 -273 Z" fill="${Y.swDeep}"/>
      ${line('M 24 -150 C 31 -146 37 -140 41 -132', 1.6, Y.swDeep, 0.35)}`, [0, -110], false, '#176aa6');
    const yNearLeg = part(youG, -54, -146, 190, 150, 14, `${limb('M -32 -120 L 82 -122', 33, Y.pantN)}${limb('M 82 -122 L 88 -20', 25, Y.pantN)}
      ${line('M -24 -133 L 74 -135', 4, '#5d6d8c', 0.45)}${line('M 92 -108 L 95 -40', 3, '#5d6d8c', 0.3)}${shoe(Y, 6)}`);
    const YS = (a) => `<g transform="translate(10 -292) scale(1.12) translate(-10 292)">${a}</g>`;
    const yHead = part(youUpper, -50, -386, 112, 110, 2, YS(headArt(Y, 'scYf', youHair)), [10, -292], false, '#7a5243');
    const yMouth = part(youUpper, 28, -315, 16, 13, 2.8, YS(mouthArt), [36.2, -308.4]);
    const yFaceLight = part(youUpper, 2, -372, 52, 86, 3.2, `<defs><linearGradient id="scYl" gradientUnits="userSpaceOnUse" x1="10" y1="0" x2="44" y2="0"><stop offset="0" stop-color="#a6d8ff" stop-opacity="0"/><stop offset="1" stop-color="#bfe3ff" stop-opacity=".55"/></linearGradient></defs>${YS(`<path d="${FACE}" fill="url(#scYl)"/>`)}`, [10, -292]);
    const yNearArm = part(youUpper, -8, -280, 170, 120, 26, `${limb('M 12 -252 L 62 -194', 27, Y.sw)}${limb('M 62 -194 L 148 -177', 22, Y.sw)}
      ${line('M 16 -262 L 58 -210', 3, Y.swHi, 0.65)}${line('M 66 -203 L 140 -187', 2.5, Y.swHi, 0.5)}${limb('M 141 -178.4 L 148 -177', 23, Y.swSh)}
      ${line('M 52 -198 C 58 -192 66 -190 72 -191', 1.6, Y.swDeep, 0.45)}`, [12, -252]);
    const yNearHand = part(youUpper, 136, -196, 54, 32, 26.6, hand(Y), [146, -178]);

    // them: standing by the stove, facing -x (toward the table), holding a wooden spoon
    const THEM_X = 382, THEM_Z = -110;
    const themRoot = group(root);
    const themShadow = plane(themRoot, 190, 70, 'translate3d(46px,-0.6px,0px) rotateX(90deg)', 'radial-gradient(closest-side, rgba(50,30,12,0.3), rgba(50,30,12,0.12) 60%, rgba(50,30,12,0))');
    const themG = pop(themRoot, 0, 0, 0, 'rx', 0.38, 0.42);
    const themWalk = group(themG);
    const M = true;
    const tFarArm = part(themWalk, -20, -376, 66, 150, -22, `${limb('M 4 -356 L 0 -284', 22, T.swDeep)}${limb('M 0 -284 L 28 -248', 18, T.swDeep)}${cut('M 24 -250 m -8 0 a 8 8 0 1 0 16 0 a 8 8 0 1 0 -16 0', T.skinSh)}`, [4, -356], M);
    const tFarLeg = part(themWalk, -46, -232, 92, 236, -11, `${limb('M -4 -212 L -10 -118', 30, T.pantF)}${limb('M -10 -118 L -14 -20', 25, T.pantF)}${shoe(T, -96)}`, [-4, -212], M);
    const tTorso = part(themWalk, -46, -396, 92, 206, 0, `
      <defs><linearGradient id="scTt" gradientUnits="userSpaceOnUse" x1="-34" y1="0" x2="40" y2="0"><stop offset="0" stop-color="${T.swSh}"/><stop offset=".55" stop-color="${T.sw}"/><stop offset="1" stop-color="${tone(T.sw, 1.06, 0.3)}"/></linearGradient></defs>
      ${cut('M 1 -392 L 23 -392 L 25 -366 L -1 -366 Z', T.skinSh)}
      ${cut('M -30 -198 C -35 -250 -34 -310 -27 -350 C -21 -370 -6 -379 9 -379 C 25 -378 36 -367 38 -346 C 41 -312 39 -262 35 -198 Z', 'url(#scTt)')}
      <path d="M -30 -198 C -35 -250 -34 -310 -27 -350 C -23 -362 -16 -371 -6 -376 C -18 -352 -22 -300 -21 -250 C -20 -230 -19 -212 -18 -198 Z" fill="${T.swSh}" opacity=".7"/>
      <path d="M -2 -375 C 12 -381 30 -377 37 -362 C 24 -369 10 -371 -2 -375 Z" fill="${T.swHi}"/>
      <path d="M -3 -371 C 5 -378 19 -378 27 -371 C 19 -367 5 -367 -3 -371 Z" fill="${T.swDeep}"/>`, [0, -210], M, '#7c828d');
    const tNearLeg = part(themWalk, -36, -232, 96, 236, 11, `${limb('M 4 -212 L 10 -118', 30, T.pantN)}${limb('M 10 -118 L 8 -20', 25, T.pantN)}${line('M 18 -200 L 22 -130', 3, '#666a74', 0.4)}${shoe(T, -76)}`, [4, -212], M);
    const tApron = part(themWalk, -46, -384, 100, 244, 13, `
      ${line('M 18 -341 C 12 -356 6 -366 1 -377', 4, T.apronDk)}
      ${cut('M 14 -342 C 10 -300 8 -250 6 -204 L 4 -150 C 18 -144 34 -144 48 -150 L 46 -204 C 44 -250 42 -300 38 -342 Z', T.apron)}
      <path d="M 14 -342 H 38 L 38.6 -336 H 13.6 Z" fill="${T.apronSh}"/>
      ${line('M 6 -232 L -30 -232', 4.5, T.apronDk)}${cut('M -30 -232 C -38 -240 -42 -232 -38 -226 C -36 -222 -32 -226 -30 -232 Z', T.apronDk)}${line('M -32 -230 L -36 -210 M -31 -230 L -28 -212', 3, T.apronDk)}
      ${cut('M 16 -214 L 40 -214 L 40 -190 C 40 -186 38 -184 34 -184 L 22 -184 C 18 -184 16 -186 16 -190 Z', T.apronSh, -1, 1.5)}
      ${line('M 22 -300 C 20 -260 20 -220 18 -160 M 34 -296 C 34 -260 36 -220 36 -160', 1.2, T.apronSh, 0.7)}`, [0, -210], M);
    const TS = (a) => `<g transform="translate(10 -382) scale(1.06) translate(-10 382)"><g transform="translate(0 -90)">${a}</g></g>`;
    const tHead = part(themWalk, -44, -470, 100, 100, 2, TS(headArt(T, 'scTf', themHair)), [10, -382], M, '#6e4a35');
    const tMouth = part(themWalk, 27, -404, 16, 13, 2.8, TS(mouthArt), [34.8, -397.5], M);
    const tNearUpper = part(themWalk, -10, -376, 44, 112, 22, `${limb('M 8 -358 L 14 -286', 23, T.sw)}${line('M 15 -350 L 21 -292', 2.5, T.swHi, 0.8)}`, [8, -358], M);
    const tNearFore = part(themWalk, 0, -392, 116, 124, 22.6, `
      ${limb('M 50 -290 L 99 -368', 5, '#c99b62', 1.2, 2.4)}${cut('M 102 -375 m -7 0 a 7 10.5 32 1 0 14 0 a 7 10.5 32 1 0 -14 0', '#b98853', 1.2, 2.4)}
      ${limb('M 14 -286 L 58 -306', 19, T.sw)}${line('M 20 -294 L 54 -310', 2.2, T.swHi, 0.7)}${limb('M 52 -303.4 L 58 -306', 20, T.swSh)}
      ${cut('M 56 -314 C 60 -320 70 -320 74 -313 C 77 -307 74 -300 67 -299 C 60 -298 55 -303 56 -314 Z', T.skin)}
      ${line('M 66 -312 L 73 -310 M 65 -306 L 72 -304', 1, T.skinDeep, 0.5)}`, [14, -286], M);
    const themParts = [tFarArm, tFarLeg, tTorso, tNearLeg, tApron, tHead, tMouth, tNearUpper, tNearFore].flatMap((q) => (q.edge ? [q, q.edge] : [q]));

    // ---- the lock: a glass bubble that faces you, a light ring where it meets the table ----
    const LOCK = { x: -228, y: -272, z: 40, r: 210 };
    const bubbleG = group(root);
    const R2 = LOCK.r * 2;
    const bubble = plane(bubbleG, R2, R2, null, 'radial-gradient(circle closest-side, rgba(54,171,243,0) 0 58%, rgba(54,171,243,0.05) 76%, rgba(84,186,246,0.16) 90%, rgba(150,214,252,0.42) 97.6%, rgba(235,248,255,0.85) 99.2%, rgba(54,171,243,0) 100%)', 'two bubble');
    const spec = plane(bubbleG, R2, R2, 'translateZ(1px)', null, 'two');
    spec.innerHTML = svg(R2, R2, `
      <defs><linearGradient id="scSpec" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".9"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
      <linearGradient id="scSpec2" x1="1" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#bfe6ff" stop-opacity=".7"/><stop offset="1" stop-color="#bfe6ff" stop-opacity="0"/></linearGradient></defs>
      <path d="M ${R2 * 0.14} ${R2 * 0.42} A ${R2 * 0.38} ${R2 * 0.38} 0 0 1 ${R2 * 0.44} ${R2 * 0.12} A ${R2 * 0.42} ${R2 * 0.42} 0 0 0 ${R2 * 0.14} ${R2 * 0.42} Z" fill="url(#scSpec)" opacity=".75"/>
      <path d="M ${R2 * 0.115} ${R2 * 0.36} A ${R2 * 0.43} ${R2 * 0.43} 0 0 1 ${R2 * 0.36} ${R2 * 0.085}" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" opacity=".8"/>
      <ellipse cx="${R2 * 0.27}" cy="${R2 * 0.23}" rx="${R2 * 0.035}" ry="${R2 * 0.02}" transform="rotate(-42 ${R2 * 0.27} ${R2 * 0.23})" fill="#fff" opacity=".9"/>
      <path d="M ${R2 * 0.9} ${R2 * 0.6} A ${R2 * 0.44} ${R2 * 0.44} 0 0 1 ${R2 * 0.6} ${R2 * 0.9}" fill="none" stroke="url(#scSpec2)" stroke-width="5" stroke-linecap="round"/>`);
    const flash = plane(bubbleG, R2, R2, 'translateZ(1.5px)', 'radial-gradient(circle closest-side, rgba(54,171,243,0) 0 70%, rgba(54,171,243,0.18) 88%, rgba(160,220,255,0.7) 98%, rgba(54,171,243,0) 100%)', 'two');
    flash.style.opacity = 0;
    const RING_Y = -161.5, ringR = Math.sqrt(LOCK.r * LOCK.r - (LOCK.y - RING_Y) ** 2);
    const ringG = group(root);
    const ring = plane(ringG, ringR * 2 + 8, ringR * 2 + 8, 'rotateX(90deg)', null, 'two');
    const RR = ringR + 4, circ = 2 * Math.PI * ringR;
    ring.innerHTML = svg(RR * 2, RR * 2, `
      <circle cx="${RR}" cy="${RR}" r="${ringR}" fill="none" stroke="#36abf3" stroke-opacity=".28" stroke-width="7"/>
      <circle cx="${RR}" cy="${RR}" r="${ringR}" fill="none" stroke="#7cc8f7" stroke-width="2"/>
      <circle cx="${RR}" cy="${RR}" r="${ringR}" fill="none" stroke="#fff" stroke-width="2.4" stroke-linecap="round" stroke-dasharray="${circ * 0.16} ${circ * 0.34}"/>`);

    // screen glow: soft light in front of the screen
    const glowG = group(root);
    const screenGlow = plane(glowG, 240, 190, null, 'radial-gradient(closest-side, rgba(150,210,250,0.4), rgba(150,210,250,0.12) 55%, rgba(150,210,250,0))');

    // tiles layer
    const tileLayer = group(root);

    const anchors = {
      D,
      LOCK,
      MOUTH_YOU: [YOU_X + 40, -308, YOU_Z + 3],
      MOUTH_THEM: [THEM_X - 40, -397, THEM_Z + 3],
      SCREEN: [-108, -236, 40],
      LIDTOP: [-84, -296, 40],
    };
    const miniField = screen.querySelector('#miniField');

    // ---------- per frame ----------
    let lastIntro = -1, lastThemIn = -1, lastLock = -1;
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
      yMouth.set(-1.5, `scaleY(${talkY ? (0.25 + 0.75 * Math.abs(Math.sin(t * 9.3) * Math.sin(t * 3.7 + 1))).toFixed(2) : 0.28})`);
      yFaceLight.set(talkY * (1.6 * Math.sin(t * 4.3) + 0.9 * Math.sin(t * 7.1)) - 1.5);
      yFaceLight.el.style.opacity = clamp(s.screen, 0, 1) * 0.9;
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
      tMouth.set(talkT * (2 * Math.sin(t * 3.9) + 1 * Math.sin(t * 6.3)) + bt * 0.4, `scaleY(${talkT ? (0.25 + 0.75 * Math.abs(Math.sin(t * 8.7) * Math.sin(t * 3.1))).toFixed(2) : 0.28})`);
      const g1 = talkT ? Math.sin(t * 2.6) : 0;
      tNearUpper.set(walk * Math.sin(ph) * -10 + g1 * 4 + bt * 0.5);
      tNearFore.set(walk * Math.sin(ph) * -10 + g1 * 4 + talkT * (Math.sin(t * 5.2) * 6 - 3) + bt * 0.5);
      tFarArm.set(walk * Math.sin(ph) * 10 + bt * 0.6);
      }

      // lock bubble and ring
      const lk = s.lock;
      if (lk !== lastLock) {
        lastLock = lk;
        bubble.style.opacity = spec.style.opacity = ring.style.opacity = lk;
        floorGlow.style.opacity = lk;
        bubbleG.style.visibility = ringG.style.visibility = lk > 0.001 ? 'visible' : 'hidden';
      }
      if (lk > 0.001) {
        const sc = Math.max(0.001, backOut(clamp(lk, 0, 1), 0.6));
        bubbleG.style.transform = `translate3d(${LOCK.x}px,${LOCK.y}px,${LOCK.z}px) ${bill} scale(${sc})`;
        const fl = s.hit * lk;
        flash.style.opacity = fl.toFixed(3);
        flash.style.visibility = fl > 0.01 ? 'visible' : 'hidden';
        ringG.style.transform = `translate3d(${LOCK.x}px,${RING_Y}px,${LOCK.z}px) rotateY(${(t * 24) % 360}deg) scale(${sc})`;
      } else flash.style.visibility = 'hidden';

      glowG.style.transform = `translate3d(-128px,-236px,40px) ${bill}`;
      screenGlow.style.opacity = s.screen;
      screenLight.style.opacity = 0.35 + s.screen * 0.65;
    }

    return { anchors, tileLayer, miniField, update };
  }
  return { build };
})();
