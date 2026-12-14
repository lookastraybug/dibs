// Home: the 3D kitchen story. Plain DOM and CSS 3D, no libraries.
(() => {
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const world = document.getElementById('world');
  const stage = document.getElementById('stage');
  const story = document.getElementById('story');
  if (!world || !story) return;
  const fieldEl = document.getElementById('typed');
  const dock = document.getElementById('dock');
  const modeEl = document.getElementById('mode');
  const modeName = document.getElementById('modeName');
  const caps = [...document.querySelectorAll('.cap')];

  // ---------- building blocks ----------
  const SVGNS = 'http://www.w3.org/2000/svg';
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
  function box(parent, x, y, z, w, h, d, c) {
    const g = group(parent, `translate3d(${x}px,${y}px,${z}px)`);
    const front = plane(g, w, h, `translateZ(${d / 2}px)`, c.front);
    plane(g, w, h, `rotateY(180deg) translateZ(${d / 2}px)`, c.back || c.side);
    plane(g, d, h, `rotateY(90deg) translateZ(${w / 2}px)`, c.right || c.side);
    plane(g, d, h, `rotateY(-90deg) translateZ(${w / 2}px)`, c.left || c.side);
    const top = plane(g, w, d, `rotateX(90deg) translateZ(${h / 2}px)`, c.top);
    return { g, front, top };
  }

  // ---------- the diorama ----------
  const W = 1400, D = 800, H = 640;
  const root = group(world);

  // board and floor
  plane(root, W, D, 'rotateX(90deg)', 'linear-gradient(180deg, #e4ddd2 0%, #ece6dd 55%, #efe9e1 100%)').innerHTML =
    `<div style="position:absolute;left:${700 - 80 - 290}px;top:${400 + 40 - 170}px;width:580px;height:340px;border-radius:26px;background:#e2d9cc;box-shadow:inset 0 0 0 10px #ddd3c5"></div>
     <div style="position:absolute;left:${700 - 80 - 260}px;top:${400 + 40 - 120}px;width:520px;height:240px;border-radius:50%;background:radial-gradient(closest-side, rgba(0,0,0,0.10), rgba(0,0,0,0))"></div>
     <div style="position:absolute;left:${700 + 382 - 110}px;top:${400 - 110 - 30}px;width:220px;height:60px;border-radius:50%;background:radial-gradient(closest-side, rgba(0,0,0,0.12), rgba(0,0,0,0))"></div>
     <div style="position:absolute;left:${700 - 342 - 150}px;top:${400 + 40 - 40}px;width:300px;height:80px;border-radius:50%;background:radial-gradient(closest-side, rgba(0,0,0,0.11), rgba(0,0,0,0))"></div>
     <div id="floorGlow" style="position:absolute;left:${700 - 230 - 260}px;top:${400 + 40 - 260}px;width:520px;height:520px;border-radius:50%;background:radial-gradient(closest-side, rgba(54,171,243,0.22), rgba(54,171,243,0));opacity:0"></div>`;
  plane(root, W, 28, `translate3d(0px,14px,${D / 2}px)`, '#d6cec2');
  plane(root, D, 28, `translate3d(${W / 2}px,14px,0px) rotateY(90deg)`, '#cbc3b7');
  plane(root, D, 28, `translate3d(${-W / 2}px,14px,0px) rotateY(-90deg)`, '#cbc3b7');

  // back wall (pops up)
  const wallG = group(root);
  const wall = plane(wallG, W, H, `translate3d(0px,${-H / 2}px,0px)`, 'linear-gradient(180deg, #efe9e1 0%, #f3eee7 70%, #ece5db 100%)', 'two');
  wall.innerHTML = `
    <div style="position:absolute;inset:0;background:radial-gradient(42% 52% at 40% 52%, rgba(255,227,176,0.55), rgba(255,227,176,0))"></div>
    <svg viewBox="0 0 260 310" style="position:absolute;left:70px;top:90px;width:260px;height:310px">
      <rect x="0" y="0" width="260" height="296" rx="5" fill="#f8f6f2"/>
      <rect x="12" y="12" width="236" height="272" fill="#1c2537"/>
      <circle cx="196" cy="64" r="16" fill="#f1ead6"/>
      <circle cx="60" cy="52" r="1.8" fill="#c9cfdc"/><circle cx="104" cy="94" r="1.4" fill="#c9cfdc"/><circle cx="150" cy="40" r="1.4" fill="#c9cfdc"/>
      <path d="M12 284 L12 214 L38 214 L38 186 L70 186 L70 224 L102 224 L102 164 L138 164 L138 204 L168 204 L168 176 L202 176 L202 230 L248 230 L248 284 Z" fill="#2a3650"/>
      <rect x="50" y="198" width="5" height="7" fill="#f3d58a" opacity="0.8"/><rect x="116" y="178" width="5" height="7" fill="#f3d58a" opacity="0.7"/><rect x="116" y="194" width="5" height="7" fill="#f3d58a" opacity="0.5"/><rect x="182" y="190" width="5" height="7" fill="#f3d58a" opacity="0.8"/>
      <rect x="126" y="12" width="8" height="272" fill="#f8f6f2"/><rect x="12" y="142" width="236" height="8" fill="#f8f6f2"/>
      <rect x="-10" y="294" width="280" height="12" rx="3" fill="#ddd6cc"/>
    </svg>
    <svg viewBox="0 0 360 170" style="position:absolute;left:1030px;top:24px;width:360px;height:170px">
      <rect x="0" y="0" width="360" height="170" rx="4" fill="#d9dadf"/><rect x="179" y="0" width="2" height="170" fill="#c7c9cf"/>
      <rect x="150" y="142" width="18" height="5" rx="2.5" fill="#a9adb5"/><rect x="192" y="142" width="18" height="5" rx="2.5" fill="#a9adb5"/>
    </svg>
    <div style="position:absolute;left:0;right:0;bottom:0;height:14px;background:#e2dacd"></div>`;

  // a plant on the window sill, as a small standee
  // counter, pot, steam
  const counterR = group(root);
  const counter = box(counterR, 510, -95, -325, 360, 190, 150, { front: '#d1d3d8', side: '#c2c5cb', top: '#b9bcc4' });
  counter.front.innerHTML = `<div style="position:absolute;left:179px;top:12px;width:2px;bottom:0;background:#c2c5cb"></div>
    <div style="position:absolute;left:152px;top:26px;width:18px;height:5px;border-radius:3px;background:#a9adb5"></div>
    <div style="position:absolute;left:190px;top:26px;width:18px;height:5px;border-radius:3px;background:#a9adb5"></div>`;
  const pot = box(counterR, 470, -215, -330, 92, 50, 92, { front: '#5c5e65', side: '#53555b', top: '#46484e' });
  const steam = document.createElement('div');
  steam.className = 'p';
  steam.style.cssText = 'width:120px;height:110px;left:-60px;top:-55px';
  steam.innerHTML = `<svg viewBox="0 0 120 110"><g fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" opacity="0.9">
      <path d="M38 104 C28 84 48 70 38 50"><animate attributeName="opacity" values="0;1;0" dur="2.6s" repeatCount="indefinite"/></path>
      <path d="M60 104 C50 84 70 70 60 50"><animate attributeName="opacity" values="0;1;0" dur="2.6s" begin="-0.9s" repeatCount="indefinite"/></path>
      <path d="M82 104 C72 84 92 70 82 50"><animate attributeName="opacity" values="0;1;0" dur="2.6s" begin="-1.7s" repeatCount="indefinite"/></path></g></svg>`;
  const steamG = group(root); steamG.appendChild(steam);

  // table
  const tableR = group(root);
  box(tableR, -80, -152, 40, 460, 16, 240, { front: '#b79d7a', side: '#a68c69', top: '#caa97f' });
  for (const [lx, lz] of [[-285, -60], [125, -60], [-285, 140], [125, 140]]) box(tableR, lx, -72, lz, 14, 144, 14, { front: '#9b8261', side: '#8d7556', top: '#9b8261' });
  const mug = box(tableR, 70, -176, 96, 30, 32, 30, { front: '#f7f7f8', side: '#e9e9ec', top: '#dcdce0' });

  // laptop
  const lap = group(root, 'translate3d(-150px,-160px,40px) rotateY(-90deg)');
  const base = box(lap, 0, -5, 0, 200, 10, 140, { front: '#b9bcc3', side: '#aeb1b8', top: '#c9ccd2' });
  base.top.innerHTML = `<div style="position:absolute;left:14px;top:10px;right:14px;height:62px;border-radius:4px;background:repeating-linear-gradient(90deg,#2c2e33 0 11px,#c9ccd2 11px 13px),#2c2e33;opacity:0.85"></div>
    <div style="position:absolute;left:70px;top:82px;width:60px;height:44px;border-radius:5px;background:#bfc2c8"></div>`;
  const hinge = group(lap, 'translate3d(0px,-10px,-70px)');
  const lid = group(hinge, 'rotateX(12deg)');
  const screen = plane(lid, 200, 130, 'translate3d(0px,-65px,0.6px)', '#111214');
  screen.innerHTML = `<div style="position:absolute;inset:6px 6px 9px;border-radius:3px;background:#fbfbfc;overflow:hidden;padding:10px 12px;display:flex;flex-direction:column;justify-content:flex-end">
      <div id="miniField" style="font-size:9px;line-height:1.4;color:#1d1d1f;border:1px solid #d2d2d7;border-radius:6px;padding:5px 7px;min-height:30px;background:#fff"></div></div>`;
  plane(lid, 200, 130, 'translate3d(0px,-65px,-0.6px) rotateY(180deg)', '#c4c7cd').innerHTML =
    `<div style="position:absolute;left:92px;top:58px;width:16px;height:16px;border-radius:50%;background:#b3b6bd"></div>`;

  // pendant lamp
  const lampG = group(root, 'translate3d(-90px,0px,40px)');
  const cordFill = 'linear-gradient(180deg, rgba(58,58,60,0) 0%, #3a3a3c 45%)';
  const cord = plane(lampG, 2, 560, 'translate3d(0px,-760px,0px)', cordFill);
  const cord2 = plane(lampG, 2, 560, 'translate3d(0px,-760px,0px) rotateY(90deg)', cordFill);
  const shadeB = group(lampG, 'translate3d(0px,-470px,0px)');
  const shade = plane(shadeB, 140, 64, null, null);
  shade.innerHTML = `<svg viewBox="0 0 140 64"><path d="M6 60 C10 18 40 4 70 4 C100 4 130 18 134 60 Z" fill="#22252b"/><ellipse cx="70" cy="60" rx="20" ry="5" fill="#ffe8bb"/></svg>`;
  const cone = plane(shadeB, 380, 300, 'translate3d(0px,180px,0px)', null);
  cone.innerHTML = `<svg viewBox="0 0 380 300"><defs><linearGradient id="cg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff1d4" stop-opacity="0.75"/><stop offset="1" stop-color="#fff1d4" stop-opacity="0"/></linearGradient></defs><polygon points="150,0 230,0 380,300 0,300" fill="url(#cg)"/></svg>`;

  // people: paper standees with a plain back
  const youArt = `<svg viewBox="320 220 380 552">
      <rect x="330" y="338" width="16" height="420" rx="6" fill="#34363c"/>
      <rect x="330" y="592" width="152" height="16" rx="6" fill="#34363c"/>
      <rect x="462" y="606" width="12" height="150" rx="4" fill="#34363c"/>
      <rect x="372" y="540" width="250" height="58" rx="28" fill="#2c3e57"/>
      <rect x="572" y="560" width="50" height="196" rx="22" fill="#2c3e57"/>
      <rect x="568" y="740" width="90" height="22" rx="10" fill="#1f1f22"/>
      <path d="M368 566 C360 478 370 404 420 376 C452 358 494 362 514 384 C544 416 544 500 534 566 Z" fill="#36abf3"/>
      <rect x="452" y="326" width="36" height="46" fill="#cf9e7e"/>
      <circle cx="474" cy="296" r="50" fill="#d6a685"/>
      <path d="M522 292 C532 300 534 310 524 316 Z" fill="#d6a685"/>
      <path d="M424 300 C418 248 458 232 492 236 C524 240 534 264 530 280 C504 268 474 272 456 296 C448 312 442 330 432 336 C424 324 424 312 424 300 Z" fill="#2f241e"/>
      <ellipse cx="468" cy="306" rx="7" ry="10" fill="#c89676"/>
      <path d="M488 404 C512 468 552 500 600 512 L676 524" fill="none" stroke="#2b97dc" stroke-width="34" stroke-linecap="round"/>
      <circle cx="688" cy="528" r="14" fill="#d6a685"/>
      <g class="arc" fill="none" stroke="#36abf3" stroke-width="6" stroke-linecap="round">
        <path d="M546 296 Q558 316 546 336"/><path d="M564 284 Q582 316 564 348"/><path d="M582 272 Q606 316 582 360"/>
      </g></svg>`;
  const themArt = `<svg viewBox="940 228 280 544">
      <rect x="1080" y="560" width="34" height="196" rx="14" fill="#4a4c53"/>
      <rect x="1120" y="560" width="34" height="196" rx="14" fill="#43454c"/>
      <rect x="1060" y="742" width="58" height="20" rx="9" fill="#1f1f22"/>
      <rect x="1108" y="742" width="58" height="20" rx="9" fill="#1f1f22"/>
      <path d="M1066 584 C1056 474 1066 402 1110 380 C1140 366 1172 374 1188 398 C1208 432 1204 522 1196 584 Z" fill="#b3b8c2"/>
      <rect x="1112" y="330" width="34" height="50" fill="#a9785a"/>
      <circle cx="1128" cy="298" r="48" fill="#b5835f"/>
      <path d="M1082 292 C1072 300 1070 310 1080 316 Z" fill="#b5835f"/>
      <path d="M1176 298 C1182 246 1144 232 1112 236 C1080 240 1070 262 1074 278 C1100 266 1130 272 1148 296 C1156 312 1162 330 1170 336 C1178 324 1178 312 1176 298 Z" fill="#6a4a3a"/>
      <ellipse cx="1132" cy="304" rx="7" ry="10" fill="#a87556"/>
      <path d="M1104 404 C1080 460 1046 474 1010 470" fill="none" stroke="#a5aab5" stroke-width="30" stroke-linecap="round"/>
      <circle cx="1000" cy="468" r="13" fill="#b5835f"/>
      <line x1="992" y1="460" x2="952" y2="414" stroke="#b98d5d" stroke-width="7" stroke-linecap="round"/>
      <g class="arc" fill="none" stroke="#a1a1a6" stroke-width="6" stroke-linecap="round">
        <path d="M1056 292 Q1044 312 1056 332"/><path d="M1038 280 Q1020 312 1038 344"/><path d="M1020 268 Q996 312 1020 356"/>
      </g></svg>`;
  function standee(x, z, w, h, art) {
    const g = group(root);
    const front = plane(g, w, h, `translate3d(0px,${-h / 2}px,0.6px)`, null);
    front.innerHTML = art;
    const back = plane(g, w, h, `translate3d(0px,${-h / 2}px,-0.6px) rotateY(180deg)`, null, 'paper');
    back.innerHTML = art;
    return { g, x, z, front, back };
  }
  const you = standee(-342, 40, 304, 442, youArt);
  const them = standee(382, -110, 224, 435, themArt);

  // window sill ledge and a plant, attached to the wall so they pop up with it
  box(wallG, -500, -250, 12, 290, 8, 26, { front: '#e6dfd4', side: '#ddd5c9', top: '#efe9e0' });
  const plant = plane(wallG, 60, 80, 'translate3d(-420px,-294px,14px)', null);
  plant.innerHTML = `<svg viewBox="0 0 60 80"><path d="M14 80 L18 50 L42 50 L46 80 Z" fill="#c4876a"/><ellipse cx="22" cy="34" rx="9" ry="20" fill="#6f9a73" transform="rotate(-24 22 34)"/><ellipse cx="40" cy="30" rx="9" ry="22" fill="#7fa983" transform="rotate(18 40 30)"/><ellipse cx="31" cy="24" rx="8" ry="24" fill="#5f8b65"/></svg>`;

  // the lock: a bubble that faces you, a ring around the table
  const LOCK = { x: -230, y: -275, z: 40, r: 205 };
  const bubbleG = group(root);
  const bubble = plane(bubbleG, LOCK.r * 2, LOCK.r * 2, null, null, 'bubble two');
  const ringG = group(root, `translate3d(${LOCK.x}px,-163px,${LOCK.z}px)`);
  const ring = plane(ringG, LOCK.r * 2, LOCK.r * 2, 'rotateX(90deg)', null, 'ring two');
  const glow = group(root);
  const screenGlow = plane(glow, 260, 200, null, 'radial-gradient(closest-side, rgba(124,200,248,0.55), rgba(124,200,248,0))', 'two');

  // tiles layer
  const tileLayer = group(root);

  // ---------- story timing ----------
  const CH = [0, 0.10, 0.26, 0.42, 0.58, 0.76, 0.90, 1.0001];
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
  const MOUTH_YOU = [-322, -362, 40], MOUTH_THEM = [366, -362, -110];
  const SCREEN = [-108, -236, 40], LIDTOP = [-84, -296, 40];
  let typed = [];        // [{w, who}]
  let yi = 0, ti = 0;    // next word indexes
  let holdUntil = 0;     // pause after a full sentence
  let fieldMode = '';
  const tiles = [];
  let lastYou = 0, lastThem = 0, hitGlow = 0;

  function renderField() {
    const html = typed.map((t) => t.who === 'them' ? `<span class="t">${t.w}</span>` : t.w).join(' ');
    fieldEl.innerHTML = html + '<span class="caret"></span>';
    document.getElementById('miniField').innerHTML = html;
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

  // ---------- autoplay and chapter controls ----------
  const REST = [0, 0.18, 0.34, 0.50, 0.67, 0.83, 0.955];
  const DWELL = [0, 5200, 5400, 6400, 7000, 4800, 0];
  const player = document.getElementById('player');
  const pp = document.getElementById('pp');
  const segsEl = document.getElementById('segs');
  const watch = document.getElementById('watch');
  const auto = { playing: false, started: false, anim: null, chapter: 0, dwellStart: 0, guardUntil: 0 };
  const segs = [];
  for (let i = 1; i < REST.length; i++) {
    const b = document.createElement('button');
    b.type = 'button'; b.className = 'seg'; b.setAttribute('aria-label', 'Part ' + i + ' of ' + (REST.length - 1));
    b.innerHTML = '<i></i>';
    b.addEventListener('click', () => { auto.started = true; goTo(i, auto.playing, 500); });
    segsEl.appendChild(b); segs.push(b);
  }
  const yFor = (p) => story.offsetTop + p * (story.offsetHeight - innerHeight);
  function setPlaying(on) {
    auto.playing = on;
    player.classList.toggle('playing', on);
    pp.setAttribute('aria-label', on ? 'Pause the story' : 'Play the story');
  }
  function goTo(ch, keepPlaying, guard) {
    auto.chapter = ch;
    auto.guardUntil = performance.now() + (guard || 400);
    setPlaying(keepPlaying);
    if (reduce) { scrollTo(0, yFor(REST[ch])); auto.dwellStart = performance.now(); return; }
    const from = scrollY, to = yFor(REST[ch]);
    const ms = Math.min(2200, 900 + Math.abs(to - from) * 0.35);
    auto.anim = { from, to, t0: performance.now(), ms };
  }
  function play() {
    auto.started = true;
    const ch = chapterAt(progress());
    if (ch === 0 || ch === REST.length - 1) goTo(1, true, 500);
    else goTo(ch, true, 500);
  }
  function stop() { auto.anim = null; setPlaying(false); }
  pp.addEventListener('click', () => (auto.playing ? stop() : play()));
  if (watch) watch.addEventListener('click', play);
  const takeOver = () => { if (performance.now() > auto.guardUntil && (auto.playing || auto.anim)) stop(); };
  addEventListener('wheel', takeOver, { passive: true });
  addEventListener('touchstart', takeOver, { passive: true });
  addEventListener('keydown', (ev) => { if (['ArrowDown', 'ArrowUp', 'PageDown', 'PageUp', 'Home', 'End', ' '].includes(ev.key)) takeOver(); });
  addEventListener('scroll', () => {
    // the first scroll from the top starts the story playing on its own
    if (!auto.started && !reduce && scrollY > 4 && progress() < 0.09) { auto.started = true; goTo(1, true, 1400); }
  }, { passive: true });
  function runAuto(now) {
    if (auto.anim) {
      const a = auto.anim, t = Math.min(1, (now - a.t0) / a.ms);
      const k = t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
      scrollTo(0, a.from + (a.to - a.from) * k);
      if (t >= 1) { auto.anim = null; auto.dwellStart = now; }
    } else if (auto.playing) {
      if (auto.chapter >= REST.length - 1) setPlaying(false);
      else if (now - auto.dwellStart > DWELL[auto.chapter]) goTo(auto.chapter + 1, true);
    }
  }
  function paintSegs(ch, now) {
    player.classList.toggle('show', ch >= 1 || auto.playing);
    segs.forEach((s, k) => {
      const i = k + 1;
      let f = i < ch ? 1 : i > ch ? 0 : 1;
      if (i === ch && auto.playing) f = auto.anim || !DWELL[i] ? (DWELL[i] ? 0 : 1) : Math.min(1, (now - auto.dwellStart) / DWELL[i]);
      s.style.setProperty('--f', f.toFixed(3));
      s.classList.toggle('now', i === ch);
    });
  }

  // ---------- frame ----------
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
    const total = r.height - innerHeight;
    return Math.min(1, Math.max(0, -r.top / total));
  }

  let lastCh = -1;
  function frame(now) {
    requestAnimationFrame(frame);
    runAuto(now);
    const seen = story.getBoundingClientRect();
    if (seen.bottom <= 0 || seen.top >= innerHeight) return;
    const target = progress();
    pNow += (target - pNow) * (reduce ? 1 : 0.1);
    if (Math.abs(target - pNow) < 0.0002) pNow = target;
    const p = pNow;
    const cam = camAt(p);
    if (narrowMode) cam.tx += 110;
    world.style.transform = `translate3d(0px,0px,${-cam.dist}px) rotateX(${cam.pitch}deg) rotateY(${cam.yaw}deg) translate3d(${-cam.tx}px,${-cam.ty}px,${-cam.tz}px)`;

    // pop-up on arrival
    const e = reduce ? 1 : Math.min(1, (now - startAt) / 1900);
    const k = (d) => ease(Math.min(1, Math.max(0, (e - d) / (1 - d))));
    wallG.style.transform = `translate3d(0px,0px,${-D / 2}px) rotateX(${90 * (1 - k(0))}deg)`;
    counterR.style.transform = `scaleY(${Math.max(0.001, k(0.2))})`;
    tableR.style.transform = `scaleY(${Math.max(0.001, k(0.25))})`;
    steamG.style.transform = `translate3d(470px,-300px,-330px) rotateY(${-cam.yaw}deg) scale(${k(0.7)})`;
    you.g.style.transform = `translate3d(${you.x}px,8px,${you.z}px) rotateX(${90 * (1 - k(0.35))}deg)`;
    const themIn = reduce ? (p >= CH[2] ? 1 : 0) : ease(Math.min(1, Math.max(0, (p - CH[2] + 0.005) / 0.045)));
    them.g.style.transform = `translate3d(${them.x + (1 - themIn) * 320}px,8px,${them.z}px) rotateX(${90 * (1 - k(0.45))}deg)`;
    them.front.style.opacity = them.back.style.opacity = themIn;
    lap.style.transform = `translate3d(-150px,${-160 * k(0.25)}px,40px) rotateY(-90deg)`;
    lid.style.transform = `rotateX(${-90 + 102 * k(0.6)}deg)`;
    lampG.style.transform = `translate3d(-90px,${-600 * (1 - k(0.5))}px,40px)`;
    shadeB.style.transform = `translate3d(0px,-470px,0px) rotateY(${-cam.yaw}deg)`;

    const ch = chapterAt(p);
    if (ch !== lastCh) {
      caps.forEach((c) => c.classList.toggle('on', +c.dataset.c === ch));
      dock.classList.toggle('on', ch >= 1 && ch <= 5);
      lastCh = ch;
    }
    paintSegs(ch, now);
    const lockOn = ch >= 4 && ch <= 6;
    const mode = ch >= 4 ? 'lock' : 'plain';
    if (mode !== fieldMode) {
      fieldMode = mode;
      modeEl.classList.toggle('lock', mode === 'lock');
      fieldEl.classList.toggle('lock', mode === 'lock');
      modeName.textContent = mode === 'lock' ? 'Speaker Lock' : 'Plain dictation';
      typed = []; yi = 0; ti = 0; holdUntil = 0;
      tiles.forEach((t) => t.el.remove()); tiles.length = 0;
      renderField();
    }
    if (reduce && ch !== frame.lastStatic) { frame.lastStatic = ch; staticField(ch); }

    // talking
    const youTalks = ch >= 1 && ch <= 5;
    const themTalks = ch >= 2 && ch <= 6;
    you.g.classList.toggle('quiet', !youTalks);
    them.g.classList.toggle('quiet', !themTalks);
    if (!reduce && e >= 1) {
      if (holdUntil && now > holdUntil) { typed = []; yi = 0; holdUntil = 0; renderField(); }
      if (youTalks && yi < YOU.length && !holdUntil && now - lastYou > 380) { lastYou = now; spawn('you', now, lockOn); }
      if (themTalks && themIn > 0.9 && now - lastThem > 470) { lastThem = now; spawn('them', now, lockOn); }
    }
    updateTiles(now, cam);

    // the lock
    const lk = reduce ? (lockOn ? 1 : 0) : Math.min(1, Math.max(0, (p - CH[4]) / 0.035));
    hitGlow *= 0.92;
    bubbleG.style.transform = `translate3d(${LOCK.x}px,${LOCK.y}px,${LOCK.z}px) rotateY(${-cam.yaw}deg) rotateX(${-cam.pitch}deg) scale(${Math.max(0.001, lk)})`;
    bubble.style.opacity = lk * (0.85 + hitGlow * 0.15);
    ringG.style.transform = `translate3d(${LOCK.x}px,-163px,${LOCK.z}px) rotateY(${now / 40 % 360}deg) scale(${Math.max(0.001, lk)})`;
    ring.style.opacity = lk;
    document.getElementById('floorGlow').style.opacity = lk;
    glow.style.transform = `translate3d(-120px,-235px,40px) rotateY(${-cam.yaw}deg) rotateX(${-cam.pitch}deg)`;
    screenGlow.style.opacity = (ch >= 1 ? 0.5 : 0.2) + lk * 0.5;

  }
  renderField();
  requestAnimationFrame(frame);
})();
