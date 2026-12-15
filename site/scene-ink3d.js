// Dibs scenes: Ink line with depth. The same kitchen as a small 3D world, drawn with one pen on a canvas.
//   ink3d:  the room from outside; the camera moves around it with the story.
//   inkshoulder: the same room from just behind your shoulder: you, the screen, and the other person beyond.
// No libraries: points are projected by hand and drawn back to front in a fixed order.
(() => {
  const INK = '#1d1d1f', BLUE = '#36abf3', TONE = '#e4e3df', DARK = '#3a3a3c', WHITE = '#fff';
  const TAU = Math.PI * 2, RAD = Math.PI / 180;
  const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
  const ease = (v) => v * v * (3 - 2 * v);
  const back = (v) => { const c = 1.6, u = v - 1; return 1 + (c + 1) * u * u * u + c * u * u; };
  const lerp = (a, b, k) => a + (b - a) * k;
  const mix = (A, B, k) => [lerp(A[0], B[0], k), lerp(A[1], B[1], k), lerp(A[2], B[2], k)];
  const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
  const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
  const mul = (a, k) => [a[0] * k, a[1] * k, a[2] * k];
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const norm = (a) => { const l = Math.hypot(a[0], a[1], a[2]) || 1; return [a[0] / l, a[1] / l, a[2] / l]; };

  // the world: x to the right, y up from the floor, z from the back wall towards the viewer
  const DOME = { c: [330, 146, 260], r: 238 };
  const SCREEN = [472, 190, 260], MOUTH_YOU = [310, 244, 260];
  const COOK_AT_STOVE = [866, 0, 152], COOK_AT_TABLE = [704, 0, 262];
  const SURFACES = [[298, 602, 180, 340, 148], [782, 978, 0, 102, 148]]; // x0 x1 z0 z1 top
  const NEAR = 24;

  function hull(pts) { // convex hull of 2D points
    const p = pts.slice().sort((a, b) => a[0] - b[0] || a[1] - b[1]);
    const cr = (o, a, b) => (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);
    const lo = [], up = [];
    for (const q of p) { while (lo.length > 1 && cr(lo[lo.length - 2], lo[lo.length - 1], q) <= 0) lo.pop(); lo.push(q); }
    for (let i = p.length - 1; i >= 0; i--) { const q = p[i]; while (up.length > 1 && cr(up[up.length - 2], up[up.length - 1], q) <= 0) up.pop(); up.push(q); }
    lo.pop(); up.pop();
    return lo.concat(up);
  }
  // a rounded rectangle as 2D points
  function rrect(x0, y0, x1, y1, r) {
    const out = [], cs = [[x1 - r, y1 - r, 0], [x0 + r, y1 - r, 90], [x0 + r, y0 + r, 180], [x1 - r, y0 + r, 270]];
    for (const [cx, cy, a0] of cs) for (let i = 0; i <= 4; i++) { const a = (a0 + i * 22.5) * RAD; out.push([cx + Math.cos(a) * r, cy + Math.sin(a) * r]); }
    return out;
  }
  const CRESCENT = typeof Path2D === 'function' ? new Path2D('M7 -13a15 15 0 1 0 10 25a13.5 13.5 0 0 1 -10 -25z') : null;
  const LEAVES = typeof Path2D === 'function' ? ['M0 0C-4 -16 -14 -22 -20 -25C-21 -12 -12 -2 0 0Z', 'M0 0C2 -18 12 -26 21 -29C21 -14 12 -4 0 0Z', 'M0 0C-3 -14 -1 -27 2 -36C8 -25 6 -10 0 0Z'].map((d) => new Path2D(d)) : [];

  const make = (mode) => (stage, opt) => {
    stage.innerHTML = '<canvas class="ink3d"></canvas>';
    const cv = stage.firstElementChild, ctx = cv.getContext('2d');
    const FONT = getComputedStyle(document.body).fontFamily || 'sans-serif';
    let W = 10, H = 10, dpr = 1, box = null;
    let pos = [0, 0, 1], fwd = [0, 0, -1], right = [1, 0, 0], up = [0, 1, 0], F = 1000, CX = 0, CY = 0, LW = 2.4, LD = 1.6;

    // ---------- pen ----------
    const toCam = (p) => { const d = sub(p, pos); return [dot(d, right), dot(d, up), dot(d, fwd)]; };
    const to2 = (c) => { const k = F / c[2]; return [CX + c[0] * k, CY - c[1] * k, c[2], k]; };
    const P = (p) => { const c = toCam(p); if (c[2] < 1) c[2] = 1; return to2(c); };
    function clipPoly(cs) { // keep the part of a polygon in front of the camera
      const out = [];
      for (let i = 0; i < cs.length; i++) {
        const a = cs[i], b = cs[(i + 1) % cs.length], ia = a[2] >= NEAR, ib = b[2] >= NEAR;
        if (ia) out.push(a);
        if (ia !== ib) { const k = (NEAR - a[2]) / (b[2] - a[2]); out.push([lerp(a[0], b[0], k), lerp(a[1], b[1], k), NEAR]); }
      }
      return out;
    }
    function trace(q, close) { ctx.beginPath(); for (let i = 0; i < q.length; i++) i ? ctx.lineTo(q[i][0], q[i][1]) : ctx.moveTo(q[i][0], q[i][1]); if (close) ctx.closePath(); }
    function paint(fill, stroke, lw) {
      if (fill) { ctx.fillStyle = fill; ctx.fill(); }
      if (stroke !== null) { ctx.strokeStyle = stroke || INK; ctx.lineWidth = lw || LW; ctx.stroke(); }
    }
    function face(pts, fill, stroke, lw) { // a flat closed shape in the world
      const q = clipPoly(pts.map(toCam)).map(to2);
      if (q.length < 3) return;
      trace(q, true); paint(fill, stroke, lw);
    }
    function line(pts, stroke, lw, alpha) { // an open line in the world
      ctx.strokeStyle = stroke || INK; ctx.lineWidth = lw || LW;
      if (alpha !== undefined) ctx.globalAlpha = alpha;
      const cs = pts.map(toCam);
      ctx.beginPath();
      let pen = false;
      for (let i = 0; i < cs.length - 1; i++) {
        let a = cs[i], b = cs[i + 1];
        if (a[2] < NEAR && b[2] < NEAR) { pen = false; continue; }
        if (a[2] < NEAR) { const k = (NEAR - a[2]) / (b[2] - a[2]); a = [lerp(a[0], b[0], k), lerp(a[1], b[1], k), NEAR]; pen = false; }
        const cut = b[2] < NEAR;
        if (cut) { const k = (NEAR - a[2]) / (b[2] - a[2]); b = [lerp(a[0], b[0], k), lerp(a[1], b[1], k), NEAR]; }
        const A = to2(a), B = to2(b);
        if (!pen) ctx.moveTo(A[0], A[1]);
        ctx.lineTo(B[0], B[1]);
        pen = !cut;
      }
      ctx.stroke();
      if (alpha !== undefined) ctx.globalAlpha = 1;
    }
    function boxAt(x0, x1, y0, y1, z0, z1, fill, stroke) { // an upright box: only the sides that face the camera
      const f = fill === undefined ? WHITE : fill;
      const see = { px: pos[0] > x1, nx: pos[0] < x0, py: pos[1] > y1, ny: pos[1] < y0, pz: pos[2] > z1, nz: pos[2] < z0 };
      if (see.nx) face([[x0, y0, z0], [x0, y0, z1], [x0, y1, z1], [x0, y1, z0]], f, stroke);
      if (see.px) face([[x1, y0, z0], [x1, y0, z1], [x1, y1, z1], [x1, y1, z0]], f, stroke);
      if (see.nz) face([[x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0]], f, stroke);
      if (see.pz) face([[x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]], f, stroke);
      if (see.ny) face([[x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1]], f, stroke);
      if (see.py) face([[x0, y1, z0], [x1, y1, z0], [x1, y1, z1], [x0, y1, z1]], f, stroke);
      return see;
    }
    function blob(list, fill, edge) { // thick round lines as one shape: every outline first, then every fill, so joints read as one piece
      const qs = [];
      for (const [pts, w] of list) { const cs = pts.map(toCam); if (cs.some((c) => c[2] < NEAR)) return; qs.push([cs.map(to2), w]); }
      ctx.lineCap = 'round'; ctx.lineJoin = 'round';
      for (let pass = 0; pass < 2; pass++) {
        ctx.strokeStyle = pass ? fill : edge || INK;
        for (const [q, w] of qs) for (let i = 0; i < q.length - 1; i++) {
          ctx.lineWidth = w * (q[i][3] + q[i + 1][3]) / 2 + (pass ? 0 : LW * 2);
          ctx.beginPath(); ctx.moveTo(q[i][0], q[i][1]); ctx.lineTo(q[i + 1][0], q[i + 1][1]); ctx.stroke();
        }
      }
    }
    const tube = (pts, w, fill, edge) => blob([[pts, w]], fill, edge);
    function ball(c, r, fill, stroke, lw) {
      const m = toCam(c); if (m[2] < NEAR) return null;
      const q = to2(m);
      ctx.beginPath(); ctx.arc(q[0], q[1], r * q[3], 0, TAU); paint(fill, stroke, lw);
      return q;
    }
    const ring = (x, y, z, r, n = 22) => Array.from({ length: n }, (_, i) => [x + Math.cos((i / n) * TAU) * r, y, z + Math.sin((i / n) * TAU) * r]);
    function solid(x, z, prof, fill, noCap) { // something turned on a lathe: [radius, height] steps up an upright axis
      const pts = []; for (const [r, y] of prof) pts.push(...ring(x, y, z, r));
      const cs = pts.map(toCam); if (cs.some((c) => c[2] < NEAR)) return;
      trace(hull(cs.map(to2)), true); paint(fill, INK);
      if (noCap) return;
      const top = prof[prof.length - 1], bot = prof[0];
      if (pos[1] > top[1] && top[0] > 1) { trace(ring(x, top[1], z, top[0]).map(P), true); paint(fill, INK); }
      else if (pos[1] < bot[1] && bot[0] > 1) { trace(ring(x, bot[1], z, bot[0]).map(P), true); paint(fill, INK); }
    }
    function decal(p, draw) { // a small flat drawing that faces the camera, in world units
      const m = toCam(p); if (m[2] < NEAR) return;
      const q = to2(m);
      ctx.save(); ctx.translate(q[0], q[1]); ctx.scale(q[3], q[3]); draw(q[3]); ctx.restore();
    }
    function hairCap(c, r, h, alpha) { // hair: the part of the head around direction h, as seen from here
      const u = norm(cross(h, Math.abs(h[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0])), v = cross(h, u), view = norm(sub(pos, c)), pts = [], R = r * 1.035, ca = Math.cos(alpha);
      const dir = (a, b) => add(mul(h, Math.cos(a)), add(mul(u, Math.sin(a) * Math.cos(b)), mul(v, Math.sin(a) * Math.sin(b))));
      for (let j = 0; j < 56; j++) { const d = dir(alpha, (j / 56) * TAU); if (dot(d, view) > -0.02) pts.push(P(add(c, mul(d, R)))); } // the hairline
      for (let i = 1; i < 4; i++) for (let j = 0; j < 14; j++) { const d = dir((i / 4) * alpha, (j / 14) * TAU); if (dot(d, view) > 0) pts.push(P(add(c, mul(d, R)))); }
      const e1 = norm(cross(view, Math.abs(view[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0])), e2 = cross(view, e1); // the head's outline, where it is hair
      for (let j = 0; j < 64; j++) { const t = (j / 64) * TAU, d = add(mul(e1, Math.cos(t)), mul(e2, Math.sin(t))); if (dot(d, h) >= ca) pts.push(P(add(c, mul(d, R)))); }
      if (pts.length < 3) return;
      trace(hull(pts), true); ctx.fillStyle = INK; ctx.fill(); ctx.strokeStyle = INK; ctx.lineWidth = LW; ctx.stroke();
    }

    // ---------- the room ----------
    const XY = (z) => (p) => [p[0], p[1], z];   // on the back wall
    const ZY = (x) => (p) => [x, p[1], p[0]];   // on the right wall
    function room(s) {
      boxAt(20, 1002, -12, 0, -12, 560);
      boxAt(20, 1002, 0, 500, -12, 0);
      boxAt(990, 1002, 0, 500, 0, 560);
      // door in the right wall
      face(rrect(396, 0, 506, 318, 2).map(ZY(989.4)), WHITE);
      face(rrect(410, 172, 492, 304, 4).map(ZY(989.2)), null, INK, LD);
      face(rrect(410, 16, 492, 152, 4).map(ZY(989.2)), null, INK, LD);
      ball([983, 160, 408], 5, WHITE);
      // window: night outside
      boxAt(84, 240, 218, 408, 0, 7);
      for (const [x0, y0] of [[96, 230], [168, 230], [96, 319], [168, 319]]) face(rrect(x0, y0, x0 + 60, y0 + 77, 2.5).map(XY(7.4)), INK);
      decal([198, 362, 7.6], () => { ctx.fillStyle = WHITE; ctx.fill(CRESCENT); });
      for (const [x, y, r] of [[140, 344, 1.6], [112, 282, 1.6], [206, 270, 1.8], [184, 248, 1.4], [186, 332, 1.3], [118, 374, 2], [138, 250, 1.8]]) ball([x, y, 7.6], r, WHITE, null);
      boxAt(74, 250, 208, 219, 0, 16);
      // clock (lower on the wall in the over-the-shoulder view, so the frame does not cut it)
      const kx = mode === 'shoulder' ? 610 : 636, ky = mode === 'shoulder' ? 372 : 436;
      face(ring(kx, 0, 0, 26, 28).map((p) => [p[0], ky + p[2], 1.2]), WHITE);
      for (let i = 0; i < 4; i++) { const a = i * 90 * RAD; line([[kx + Math.cos(a) * 16, ky + Math.sin(a) * 16, 1.4], [kx + Math.cos(a) * 21, ky + Math.sin(a) * 21, 1.4]], INK, LD); }
      line([[kx, ky + 12, 1.4], [kx, ky, 1.4], [kx + 10, ky - 5, 1.4]]);
      const sa = Math.floor(s.clock) * 6 * RAD;
      line([[kx - Math.sin(sa) * 5, ky - Math.cos(sa) * 5, 1.5], [kx + Math.sin(sa) * 19, ky + Math.cos(sa) * 19, 1.5]], BLUE, LD);
      ball([kx, ky, 1.6], 2.4, INK, null);
      // shelf
      line([[792, 293, 40], [792, 268, 0]], INK, LD); line([[940, 293, 40], [940, 268, 0]], INK, LD);
      boxAt(772, 960, 293, 302, 0, 46);
      solid(800, 24, [[13.5, 302], [13.5, 336]], WHITE); solid(800, 24, [[9.5, 336], [9.5, 346]], WHITE);
      solid(839, 24, [[10, 302], [10, 327], [5, 338], [5, 350]], WHITE);
      solid(883, 24, [[9, 302], [21, 318]], WHITE);
      solid(932, 24, [[10, 302], [15, 324]], WHITE);
      decal([932, 324, 24], (k) => { ctx.lineWidth = LW / k; ctx.strokeStyle = INK; ctx.fillStyle = WHITE; ctx.lineJoin = 'round'; for (const l of LEAVES) { ctx.fill(l); ctx.stroke(l); } });
    }
    function stove(s) {
      const see = boxAt(790, 970, 0, 138, 0, 96);
      boxAt(782, 978, 135, 148, 0, 102);
      if (see.pz) {
        const on = XY(96.3);
        face(rrect(806, 17, 892, 113, 8).map(on), WHITE); face(rrect(818, 30, 880, 90, 5).map(on), INK);
        line([[820, 101.5, 96.5], [878, 101.5, 96.5]]);
        face(rrect(904, 71, 958, 113, 6).map(on), WHITE); face(rrect(904, 17, 958, 61, 6).map(on), WHITE);
        line([[922, 100, 96.5], [940, 100, 96.5]]); line([[922, 48, 96.5], [940, 48, 96.5]]);
        for (const x of [812, 826, 936, 950]) ball([x, 124.5, 96.5], 3.4, WHITE, INK, LD);
      }
      // the pot, and its steam
      tube([[826, 166, 52], [816, 166, 52]], 7, WHITE); tube([[888, 166, 52], [898, 166, 52]], 7, WHITE);
      solid(857, 52, [[31, 148], [31, 179]], TONE);
      solid(857, 52, [[34, 179], [9, 192]], TONE, true);
      ball([857, 196, 52], 4.5, WHITE);
      if (opt.reduce) return;
      for (let i = 0; i < 2; i++) {
        const u = (s.clock / 3.4 + i * 0.5) % 1, a = u < 0.28 ? u / 0.28 : u > 0.62 ? (1 - u) / 0.38 : 1, x0 = 848 + i * 20, pts = [];
        for (let j = 0; j <= 14; j++) { const y = 206 + j * 4.4; pts.push([x0 + Math.sin(j * 0.75 + i) * 5, y + u * 20 - 9, 52]); }
        line(pts, INK, LD, a * 0.9);
      }
    }
    function lamp() {
      const d = mode === 'shoulder' ? -42 : 0; // hangs lower in the over-the-shoulder view
      const g = ctx.createLinearGradient(0, P([440, 458 + d, 260])[1], 0, P([440, 660, 260])[1]);
      g.addColorStop(0, INK); g.addColorStop(0.55, INK); g.addColorStop(1, 'rgba(29,29,31,0)');
      line([[440, 458 + d, 260], [440, 660, 260]], g);
      const below = pos[1] < 426 + d;
      if (!below) ball([440, 423 + d, 260], 10, WHITE);
      solid(440, 260, [[30, 426 + d], [17, 458 + d]], WHITE);
      if (below) ball([440, 428 + d, 260], 10, WHITE);
      decal([440, 404 + d, 260], (k) => { ctx.lineWidth = LD / k; ctx.strokeStyle = INK; ctx.lineCap = 'round'; ctx.beginPath(); ctx.moveTo(-23, 0); ctx.lineTo(-29, 13); ctx.moveTo(0, 5); ctx.lineTo(0, 19); ctx.moveTo(23, 0); ctx.lineTo(29, 13); ctx.stroke(); });
    }

    // ---------- you, the chair, the table, the laptop ----------
    let typedWho = []; // true where a typed word was the other person's
    function laptopScreen(s) {
      const u = [Math.sin(20 * RAD), Math.cos(20 * RAD), 0], hinge = [459, 153, 0], at = (a, z) => [hinge[0] + u[0] * a, hinge[1] + u[1] * a, z];
      const inner = dot([-u[1], u[0], 0], sub(pos, at(40, 260))) > 0; // do we see the display, or the lid
      face([at(0, 215), at(80, 215), at(80, 305), at(0, 305)], inner ? WHITE : TONE);
      if (!inner) return;
      face([at(6, 221), at(74, 221), at(74, 299), at(6, 299)], s.lock > 0.5 ? '#eaf5fe' : '#f3f3f1', BLUE, LD);
      // every typed word is a short dash on the display; the other person's are grey
      const rows = 5, per = 5, from = Math.max(0, Math.ceil(typedWho.length / per) - rows) * per;
      for (let i = from; i < typedWho.length; i++) {
        const k = i - from, row = Math.floor(k / per), col = k % per, a = 66 - row * 11, z0 = 293 - col * 13.6;
        line([at(a, z0), at(a, z0 - 9.5)], typedWho[i] ? '#a9a9ae' : INK, LW * 0.8);
      }
    }
    function mug() {
      line([[542, 163, 300], [550, 161, 300], [550, 154, 300], [542, 152, 300]], INK, LD);
      solid(533, 300, [[9.5, 148], [9.5, 167]], WHITE);
    }
    const youHead = (s) => { const nod = opt.reduce ? 0 : Math.sin(s.phase * 0.8) * 0.8 + (s.youTalks ? Math.sin(s.phase * 5.2) * 1.4 : 0); return [274 + nod * 0.5, 256 - Math.abs(nod) * 0.2, 260]; };
    const typing = (s) => (opt.reduce ? 0 : Math.sin(s.phase * 9) * (s.youTalks ? 1.6 : 0.5));
    const chairLegs = (z) => { tube([[200, 0, z], [206, 79, z]], 8, WHITE); tube([[285, 0, z], [280, 79, z]], 8, WHITE); };
    const chairPost = (z) => tube([[211, 90, z], [206, 150, z], [203, 218, z]], 9, WHITE);
    const yourLeg = (z) => { tube([[250, 104, z], [330, 104, z], [314, 26, z]], 24, WHITE); tube([[308, 9, z], [336, 9, z]], 17, INK); };
    const yourArm = (z0, z1, z2, bob) => { tube([[264, 196, z0], [292, 150, z1], [376, 160 + bob, z2]], 20, BLUE); ball([386, 160 + bob, z2], 9.5, WHITE); };
    const yourBody = (s) => {
      const head = youHead(s);
      blob([[[[261, 112, 260], [265, 184, 260]], 54], [[[266, 192, 238], [266, 192, 282]], 30]], BLUE);
      tube([[267, 206, 260], [270, 232, 260]], 17, WHITE);
      ball(head, 31, WHITE);
      hairCap(head, 31, norm([-0.62, 0.74, 0]), 80 * RAD);
    };
    function tableFromFront(s) { // you, the chair, the table and the laptop, seen from the front left
      const bob = typing(s);
      chairLegs(221); chairPost(221);
      boxAt(194, 290, 79, 91, 215, 305);
      yourLeg(247); yourLeg(273);
      for (const z of [202, 307]) { boxAt(345, 356, 0, 126, z, z + 11); boxAt(544, 555, 0, 126, z, z + 11); }
      boxAt(338, 562, 125, 136, 198, 322);
      boxAt(298, 602, 135, 148, 180, 340);
      boxAt(384, 460, 148, 155, 215, 305, TONE);
      yourArm(233, 229, 243, bob);
      laptopScreen(s);
      yourBody(s);
      chairLegs(299);
      tube([[203, 210, 221], [203, 210, 299]], 12, WHITE);
      chairPost(299);
      yourArm(287, 292, 278, -bob);
      mug();
    }
    function tableFromBehind(s) { // the same, seen from behind your right shoulder
      const bob = typing(s);
      for (const x of [544, 345]) for (const z of [202, 307]) boxAt(x, x + 11, 0, 126, z, z + 11);
      chairLegs(221); chairLegs(299);
      boxAt(194, 290, 79, 91, 215, 305);
      yourLeg(247); yourLeg(273);
      boxAt(338, 562, 125, 136, 198, 322);
      boxAt(298, 602, 135, 148, 180, 340);
      mug();
      boxAt(384, 460, 148, 155, 215, 305, TONE);
      laptopScreen(s);
      yourArm(233, 229, 243, bob); yourArm(287, 292, 278, -bob);
      yourBody(s);
      chairPost(221);
      tube([[203, 210, 221], [203, 210, 299]], 12, WHITE);
      chairPost(299);
    }

    // ---------- the other person ----------
    function cookPose(s) {
      const k = opt.reduce ? 1 : clamp((s.t - s.starts[1] + 1.0) / 1.6);
      const turn = ease(clamp(k / 0.28)), walk = ease(clamp((k - 0.14) / 0.74)), face = ease(clamp((k - 0.82) / 0.18));
      const a = (lerp(lerp(-90, -212, turn), -180, face)) * RAD;
      const settle = clamp((1 - walk) * 6) * clamp(walk * 8), stride = Math.sin(walk * Math.PI * 5) * settle;
      return { at: mix(COOK_AT_STOVE, COOK_AT_TABLE, walk), f: [Math.cos(a), 0, Math.sin(a)], stride, arrived: k };
    }
    function cook(s, pose) {
      const f = pose.f, sd = cross([0, 1, 0], f), o = add(pose.at, [0, -Math.abs(pose.stride) * 4.5, 0]);
      const L = (a, y, b) => [o[0] + f[0] * a + sd[0] * b, o[1] + y, o[2] + f[2] * a + sd[2] * b];
      const talk = s.themTalks && !opt.reduce, ph = s.phase;
      const nod = opt.reduce ? 0 : Math.sin(ph * 0.7 + 1) * 0.8 + (talk ? Math.sin(ph * 4.6) * 1.6 : 0);
      const wave = opt.reduce ? 0 : talk ? Math.sin(ph * 2.6) * 9 : Math.sin(ph) * 2;
      const head = L(4 + nod * 0.5, 326, 0), hairDir = norm(add(mul(f, -0.5), [0, 0.86, 0]));
      const depth = (p) => dot(sub(p, pos), fwd);
      const leg = (side, swing) => () => { const b = side * 12, fx = Math.sin(swing * 16 * RAD) * 126, fy = 148 - Math.cos(swing * 16 * RAD) * 126; tube([L(0, 148, b), L(fx, fy, b)], 25, DARK); tube([L(fx + 3, fy - 13, b), L(fx + 30, fy - 13, b)], 17, INK); };
      const hand = L(72, 239 + wave, 34), tip = L(99, 290 + wave * 1.5, 34);
      const facing = dot(f, sub(pos, o)) > 0;
      const parts = [
        [depth(L(0, 80, -12)) + 70, leg(-1, pose.stride)],
        [depth(L(0, 80, 12)) + 70, leg(1, -pose.stride)],
        [depth(L(2, 210, 0)), () => blob([[[L(2, 160, 0), L(3, 250, 0)], 56], [[L(3, 254, -24), L(3, 254, 24)], 30]], WHITE)],
        [depth(L(30, 160, 0)) + (facing ? -8 : 120), () => { // apron: half a tube of cloth around the front
          const pts = [];
          for (let i = -5; i <= 5; i++) { const a = i * 15 * RAD, ca = Math.cos(a), sa = Math.sin(a); pts.push(P(L(4 + ca * 30, 240, sa * 27)), P(L(4 + ca * 33, 84, sa * 31))); }
          trace(hull(pts), true); paint(TONE, INK);
          line([L(33, 240, -12), L(12, 272, -9)], INK, LD); line([L(33, 240, 12), L(12, 272, 9)], INK, LD);
          if (facing) face([L(37.5, 152, -12), L(37.5, 152, 12), L(38, 124, 12), L(38, 124, -12)], null, INK, LD);
        }],
        [depth(L(3, 280, 0)) - 12, () => tube([L(3, 266, 0), L(4, 300, 0)], 17, WHITE)],
        [depth(head) - 44, () => { ball(head, 31, WHITE); hairCap(head, 31, hairDir, 74 * RAD); }],
        [depth(L(-2, 204, -52)), () => tube([L(0, 252, -30), L(-6, 204, -56), L(10, 170, -30)], 20, WHITE)], // hand on the hip
        [depth(L(50, 220, 40)) - 6, () => { // the spoon arm
          tube([L(8, 252, 30), L(45, 204, 37), hand], 20, WHITE);
          tube([hand, tip], 4.5, WHITE);
          const q = P(tip), q2 = P(hand), ang = Math.atan2(q[1] - q2[1], q[0] - q2[0]);
          ctx.save(); ctx.translate(q[0] + Math.cos(ang) * 9 * q[3], q[1] + Math.sin(ang) * 9 * q[3]); ctx.rotate(ang); ctx.beginPath(); ctx.ellipse(0, 0, 14.5 * q[3], 10 * q[3], 0, 0, TAU); ctx.restore(); paint(WHITE, INK);
          ball(hand, 10.5, WHITE);
        }],
      ];
      parts.sort((a, b) => b[0] - a[0]).forEach((p) => p[1]());
      return add(head, add(mul(f, 34), [0, -16, 0])); // the mouth
    }

    // ---------- Dibs ----------
    const marks = [];
    let hit = 0;
    function dome(s) {
      const k = s.lock; if (k <= 0) return;
      const grow = opt.reduce ? 1 : 0.86 + 0.14 * back(clamp(k)), r = DOME.r * grow, c = DOME.c, alpha = clamp(k * 1.6);
      ctx.globalAlpha = alpha;
      const base = Math.sqrt(Math.max(1, r * r - c[1] * c[1]));
      {
        const dv = sub(pos, c), dist = Math.hypot(dv[0], dv[1], dv[2]), n = mul(dv, 1 / dist), sc = add(c, mul(n, r * r / dist)), sr = r * Math.sqrt(1 - (r * r) / (dist * dist));
        const a = norm(cross(n, [0, 1, 0])), b = cross(n, a), pts = [];
        for (let i = 0; i < 120; i++) { const t = (i / 120) * TAU, q = add(sc, add(mul(a, Math.cos(t) * sr), mul(b, Math.sin(t) * sr))); if (q[1] >= 0) pts.push(P(q)); }
        for (const q of ring(c[0], 0, c[2], base, 72)) pts.push(P(q));
        const h = hull(pts), m = P(c), rr = r * m[3];
        const g = ctx.createRadialGradient(m[0], m[1], rr * 0.1, m[0], m[1], rr * 1.05);
        g.addColorStop(0, 'rgba(54,171,243,0.03)'); g.addColorStop(0.7, 'rgba(54,171,243,0.07)'); g.addColorStop(1, 'rgba(54,171,243,0.17)');
        trace(h, true); ctx.fillStyle = g; ctx.fill();
        line(ring(c[0], 0.5, c[2], base, 48).concat([[c[0] + base, 0.5, c[2]]]), BLUE, LD, alpha * 0.55); ctx.globalAlpha = alpha;
        if (hit > 0.01) { trace(h, true); ctx.strokeStyle = BLUE; ctx.globalAlpha = alpha * hit * 0.3; ctx.lineWidth = LW * 1.25 + hit * 11; ctx.stroke(); ctx.globalAlpha = alpha; }
        trace(h, true); ctx.strokeStyle = BLUE; ctx.lineWidth = LW * 1.25; ctx.stroke();
        // two strokes of shine, where the lamp would catch the glass
        ctx.lineCap = 'round'; ctx.lineWidth = LW;
        for (const [a0, a1] of [[14, 34], [40, 44]]) { ctx.beginPath(); ctx.arc(m[0], m[1] - c[1] * m[3] * 0.06, rr - 15 * m[3], (a0 - 90) * RAD, (a1 - 90) * RAD); ctx.stroke(); }
      }
      // where a word hit: rings that spread on the glass and fade
      for (let i = marks.length - 1; i >= 0; i--) {
        const mk = marks[i], u = (s.t - mk.born) / 0.5;
        if (u < 0 || u >= 1) { marks.splice(i, 1); continue; }
        const e = 1 - (1 - u) * (1 - u), n = mk.n, a = norm(cross(n, Math.abs(n[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0])), b = cross(n, a);
        for (const [w, lw] of [[(4 + e * 7) * RAD, LW], [(8 + e * 12) * RAD, LD]]) {
          const pts = [];
          for (let j = 0; j <= 24; j++) { const t = (j / 24) * TAU, d = add(mul(n, Math.cos(w)), add(mul(a, Math.sin(w) * Math.cos(t)), mul(b, Math.sin(w) * Math.sin(t)))); pts.push(add(c, mul(d, DOME.r + 2))); }
          line(pts, BLUE, lw, alpha * (1 - u * u));
        }
      }
      ctx.globalAlpha = 1;
    }

    // ---------- spoken words ----------
    const chips = [], G = 1500, HALF = 12;
    let seed = 7, mouthThem = add(COOK_AT_TABLE, [-34, 310, 0]);
    const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
    const bez = (a, c, b, t) => { const u = 1 - t; return [0, 1, 2].map((i) => u * u * a[i] + 2 * u * t * c[i] + t * t * b[i]); };
    function say(ev) {
      const from = ev.who === 'you' ? MOUTH_YOU : mouthThem.slice(), to = SCREEN, jit = () => (rnd() - 0.5) * 46;
      const ctrl = ev.who === 'you' ? [(from[0] + to[0]) / 2 + jit(), Math.max(from[1], to[1]) + 66 + jit(), from[2] + 30 + jit()] : [(from[0] + to[0]) / 2 + jit(), Math.max(from[1], to[1]) + 96 + jit(), (from[2] + to[2]) / 2 + 50 + jit()];
      const c = { ev, from, ctrl, to, hit: null, phys: null };
      if (ev.bounce) {
        for (let u = 0; u <= 1; u += 0.01) {
          const q = bez(from, ctrl, to, u), d = Math.hypot(q[0] - DOME.c[0], q[1] - DOME.c[1], q[2] - DOME.c[2]);
          if (d <= DOME.r + 8) {
            const prev = bez(from, ctrl, to, Math.max(0, u - 0.01)), k = 1 / 0.01 / ev.fly;
            c.hit = { u, at: q, v: [0, 1, 2].map((i) => (q[i] - prev[i]) * k), n: norm(sub(q, DOME.c)) };
            break;
          }
        }
      }
      chips.push(c);
    }
    function physics(Q, dt, t) {
      if (Q.rest || dt <= 0) return;
      Q.v[1] -= G * dt;
      const before = Q.p[1] - HALF;
      for (let k = 0; k < 3; k++) Q.p[k] += Q.v[k] * dt;
      const d = sub(Q.p, DOME.c), dist = Math.hypot(d[0], d[1], d[2]);
      if (dist < DOME.r + 10 && Q.p[1] > 0) { // slide off the glass, never through it
        const n = mul(d, 1 / dist), vn = dot(Q.v, n);
        Q.p = add(DOME.c, mul(n, DOME.r + 10));
        if (vn < 0) Q.v = add(Q.v, mul(n, -1.5 * vn + 50));
      }
      if (Q.p[2] < 16) { Q.p[2] = 16; Q.v[2] = Math.abs(Q.v[2]) * 0.4; }
      if (Q.p[2] > 546) { Q.p[2] = 546; Q.v[2] = -Math.abs(Q.v[2]) * 0.4; }
      if (Q.p[0] > 972) { Q.p[0] = 972; Q.v[0] = -Math.abs(Q.v[0]) * 0.4; }
      if (Q.p[0] < 36) { Q.p[0] = 36; Q.v[0] = Math.abs(Q.v[0]) * 0.4; }
      let top = 0;
      for (const [x0, x1, z0, z1, y] of SURFACES) if (Q.p[0] > x0 && Q.p[0] < x1 && Q.p[2] > z0 && Q.p[2] < z1 && before >= y - 2) top = y;
      if (Q.p[1] - HALF <= top) {
        Q.p[1] = top + HALF; Q.v[1] = -Q.v[1] * 0.34; Q.v[0] *= 0.6; Q.v[2] *= 0.6;
        if (Math.abs(Q.v[1]) < 90) { Q.rest = true; Q.restAt = t; Q.rot = ((Q.rot % 360) + 540) % 360 - 180; }
      }
      Q.rot += Q.rotV * dt;
    }
    function stepChips(t, dt) {
      for (let i = chips.length - 1; i >= 0; i--) {
        const c = chips[i], u = (t - c.ev.t) / c.ev.fly;
        if (c.hit && u >= c.hit.u) {
          if (!c.phys) {
            const { n, v } = c.hit, vn = dot(v, n), r = add(mul(sub(v, mul(n, 2 * vn)), 0.34), mul(n, 170));
            r[1] += 90;
            c.phys = { p: c.hit.at.slice(), v: r, rest: false, restAt: 0, born: t, rot: 0, rotV: (rnd() < 0.5 ? -1 : 1) * (150 + rnd() * 170), lie: (rnd() - 0.5) * 16 };
            hit = 1; marks.push({ n, born: t });
          }
          physics(c.phys, dt, t);
          const Q = c.phys, gone = Math.max(0, (Q.rest ? t - Q.restAt : 0) - 1.3, t - Q.born - 3.4) / 0.5;
          if (gone >= 1) chips.splice(i, 1);
        } else if (u >= 1) chips.splice(i, 1);
      }
    }
    function drawChips(t) {
      ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.lineJoin = 'round';
      const list = chips.map((c) => {
        const u = (t - c.ev.t) / c.ev.fly; let p, sc = 1, op = 1, rot = 0, flat = 0;
        if (c.phys) {
          const Q = c.phys, f = Q.rest ? ease(clamp((t - Q.restAt) / 0.25)) : 0;
          p = Q.p; rot = Q.rest ? lerp(Q.rot, Q.lie, f) : Q.rot; flat = f; sc = 0.94;
          op = 1 - clamp(Math.max(0, (Q.rest ? t - Q.restAt : 0) - 1.3, t - Q.born - 3.4) / 0.5);
        } else {
          const v = Math.max(0, u); p = bez(c.from, c.ctrl, c.to, v);
          sc = v < 0.15 ? 0.5 + (v / 0.15) * 0.5 : v > 0.8 ? 1 - ((v - 0.8) / 0.2) * 0.7 : 1;
          op = v < 0.08 ? v / 0.08 : v > 0.9 ? (1 - v) / 0.1 : 1;
          rot = (c.ctrl[0] - (c.from[0] + c.to[0]) / 2) * 0.1 * Math.sin(v * Math.PI);
        }
        const m = toCam(p);
        return m[2] < NEAR ? null : { c, q: to2(m), sc, op, rot, flat };
      }).filter(Boolean).sort((a, b) => b.q[2] - a.q[2]);
      for (const { c, q, sc, op, rot, flat } of list) {
        const px = clamp(16.5 * q[3], 10.5, mode === 'shoulder' ? 23 : 30) * sc, word = c.ev.word;
        ctx.font = `600 ${px.toFixed(2)}px ${FONT}`;
        const w = ctx.measureText(word).width + px * 1.32, h = px * 1.72, you = c.ev.who === 'you';
        ctx.save(); ctx.globalAlpha = clamp(op); ctx.translate(q[0], q[1] + flat * h * 0.18); ctx.rotate(rot * RAD); ctx.scale(1, 1 - flat * 0.42);
        ctx.beginPath(); ctx.roundRect(-w / 2, -h / 2, w, h, h / 2);
        ctx.fillStyle = you ? BLUE : WHITE; ctx.fill(); ctx.strokeStyle = INK; ctx.lineWidth = Math.max(1.4, LW * 0.92); ctx.stroke();
        ctx.fillStyle = you ? WHITE : INK; ctx.fillText(word, 0, px * 0.04);
        ctx.restore();
      }
      ctx.globalAlpha = 1;
    }

    // ---------- camera ----------
    // per step: turn (degrees; 0 = straight on, negative = from the left) and tilt. A long lens far away keeps it calm, like a model on a table.
    // then what must stay in frame: x0 x1, y0 y1, z0 z1. The last view is the whole room.
    const VIEWS = [
      [-33, 12, 70, 940, 0, 440, 20, 440],
      [-17, 14, 250, 1002, 0, 440, 0, 430],
      [-27, 13, 150, 820, 0, 430, 80, 440],
      [-40, 15, 60, 830, 0, 450, 10, 520],
      [-17, 19, 20, 1002, -12, 500, -12, 560],
    ];
    const BLEND = 1.1, FAR = 3600;
    function camAt(s) {
      const cuts = [0, s.starts[1], s.starts[2], s.starts[3], s.total - 3.4, s.total];
      const view = (i, l) => { const v = VIEWS[i].slice(); v[0] += (l - 0.5) * (i === 3 ? 22 : 8); return v; };
      if (opt.reduce) return VIEWS[4];
      const t = s.t;
      for (let i = 1; i < VIEWS.length; i++) {
        const b = cuts[i];
        if (t > b - BLEND && t < b + BLEND) { const k = ease((t - (b - BLEND)) / (2 * BLEND)), A = view(i - 1, 1), B = view(i, 0); return A.map((a, j) => lerp(a, B[j], k)); }
      }
      let i = 0; while (i < VIEWS.length - 1 && t >= cuts[i + 1]) i++;
      const lo = i === 0 ? 0 : cuts[i] + BLEND, hi = cuts[i + 1] - (i === VIEWS.length - 1 ? 0 : BLEND);
      return view(i, clamp((t - lo) / (hi - lo)));
    }
    // behind your right shoulder: camera x y z, look-at x y z, lens. It leans in while you type, then steps back to show the glass.
    const SHOTS = [
      [28, 352, 414, 540, 186, 240, 1.0],
      [0, 366, 428, 610, 204, 236, 1.0],
      [62, 336, 398, 548, 186, 244, 1.04],
      [-104, 404, 456, 500, 172, 244, 1.0],
      [-150, 430, 480, 500, 172, 244, 1.0],
    ];
    function shoulderAt(s) {
      if (opt.reduce) return SHOTS[4];
      const cuts = [0, s.starts[1], s.starts[2], s.starts[3], s.total - 3.4, s.total], B = 1.2, t = s.t;
      for (let i = 1; i < SHOTS.length; i++) {
        const b = cuts[i];
        if (t > b - B && t < b + B) { const k = ease((t - (b - B)) / (2 * B)); return SHOTS[i - 1].map((a, j) => lerp(a, SHOTS[i][j], k)); }
      }
      let i = 0; while (i < SHOTS.length - 1 && t >= cuts[i + 1]) i++;
      return SHOTS[i];
    }
    function aim(s) {
      const availH = Math.max(80, box.bottom - box.top);
      if (mode === 'shoulder') {
        const v = shoulderAt(s), sway = opt.reduce ? 0 : Math.sin(s.phase * 0.45);
        pos = [v[0] + sway * 2, v[1] + Math.cos(s.phase * 0.31) * (opt.reduce ? 0 : 1.5), v[2] + sway * 5];
        fwd = norm(sub([v[3], v[4], v[5]], pos));
        right = norm(cross(fwd, [0, 1, 0])); up = cross(right, fwd);
        F = Math.min(box.W * (box.narrow ? 1.3 : 1.02), availH * 1.3) * v[6]; CX = box.W / 2; CY = box.top + availH * 0.5;
        LW = clamp(F / 300, 1.7, 2.7);
      } else {
        const v = camAt(s), az = v[0] * RAD, el = v[1] * RAD, target = [500, 200, 260], fit = [[v[2], v[3]], [v[4], v[5]], [v[6], v[7]]];
        pos = add(target, mul([Math.sin(az) * Math.cos(el), Math.sin(el), Math.cos(az) * Math.cos(el)], FAR));
        fwd = norm(sub(target, pos));
        right = norm(cross(fwd, [0, 1, 0])); up = cross(right, fwd);
        let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9; // frame it: everything in the fit box stays in view
        for (const x of fit[0]) for (const y of fit[1]) for (const z of fit[2]) { const c = toCam([x, y, z]), u = c[0] / c[2], w = -c[1] / c[2]; x0 = Math.min(x0, u); x1 = Math.max(x1, u); y0 = Math.min(y0, w); y1 = Math.max(y1, w); }
        F = Math.min((box.W * (box.narrow ? 1.04 : 0.9)) / (x1 - x0), (availH * 0.97) / (y1 - y0));
        CX = box.W / 2 - ((x0 + x1) / 2) * F; CY = box.top + availH * (box.narrow ? 0.56 : 0.52) - ((y0 + y1) / 2) * F;
        LW = clamp(2.6 * F / FAR, 1.4, 2.6);
      }
      LD = LW * 0.66;
    }

    // ---------- one frame ----------
    let dirty = true, alive = true, last = null, phase = 0;
    function render() {
      const s = last; if (!s || !box) return;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.clearRect(0, 0, W, H);
      ctx.lineCap = 'round'; ctx.lineJoin = 'round';
      aim(s);
      const pose = cookPose(s);
      room(s); stove(s);
      if (mode === 'shoulder') { mouthThem = cook(s, pose); lamp(); tableFromBehind(s); dome(s); }
      else { tableFromFront(s); mouthThem = cook(s, pose); lamp(); dome(s); }
      drawChips(s.t);
    }
    (function loop() { if (!alive) return; requestAnimationFrame(loop); if (dirty) { dirty = false; render(); } })();

    return {
      layout(b) {
        box = b; W = b.W; H = b.H; dpr = Math.min(2.5, window.devicePixelRatio || 1);
        stage.style.width = W + 'px'; stage.style.height = H + 'px'; stage.style.transform = 'none';
        stage.style.setProperty('--ink3d-end', (b.bottom + (mode === 'shoulder' ? 6 : 40)) + 'px');
        cv.width = Math.round(W * dpr); cv.height = Math.round(H * dpr); cv.style.width = W + 'px'; cv.style.height = H + 'px';
        dirty = true;
      },
      typed(html) { typedWho = html ? html.split(/ (?![^<]*>)/).map((w) => w.indexOf('<span') === 0) : []; dirty = true; },
      say,
      clear() { chips.length = 0; marks.length = 0; seed = 7; hit = 0; dirty = true; },
      update(s) {
        phase += s.dt;
        hit *= s.dt > 0 ? Math.pow(0.02, s.dt) : 1;
        stepChips(s.t, s.dt);
        if (!last || s.dt > 0 || s.t !== last.t) dirty = true;
        last = Object.assign({}, s, { phase });
      },
      destroy() { alive = false; stage.innerHTML = ''; },
    };
  };

  window.DibsScenes.ink3d = make('room');
  window.DibsScenes.inkshoulder = make('shoulder');
})();
