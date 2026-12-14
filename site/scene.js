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
window.SpeakerScene = (() => {
  const ease = (t) => t * t * (3 - 2 * t);
  function build(world) {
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

    const anchors = {
      D,
      LOCK,
      MOUTH_YOU: [-322, -362, 40],
      MOUTH_THEM: [366, -362, -110],
      SCREEN: [-108, -236, 40],
      LIDTOP: [-84, -296, 40],
    };
    const miniField = screen.querySelector('#miniField');
    const floorGlow = root.querySelector('#floorGlow');

    function update(s) {
      const k = (d) => ease(Math.min(1, Math.max(0, (s.intro - d) / (1 - d))));
      const cam = s.cam;
      wallG.style.transform = `translate3d(0px,0px,${-D / 2}px) rotateX(${90 * (1 - k(0))}deg)`;
      counterR.style.transform = `scaleY(${Math.max(0.001, k(0.2))})`;
      tableR.style.transform = `scaleY(${Math.max(0.001, k(0.25))})`;
      steamG.style.transform = `translate3d(470px,-300px,-330px) rotateY(${-cam.yaw}deg) scale(${k(0.7)})`;
      you.g.style.transform = `translate3d(${you.x}px,8px,${you.z}px) rotateX(${90 * (1 - k(0.35))}deg)`;
      them.g.style.transform = `translate3d(${them.x + (1 - s.themIn) * 320}px,8px,${them.z}px) rotateX(${90 * (1 - k(0.45))}deg)`;
      them.front.style.opacity = them.back.style.opacity = s.themIn;
      lap.style.transform = `translate3d(-150px,${-160 * k(0.25)}px,40px) rotateY(-90deg)`;
      lid.style.transform = `rotateX(${-90 + 102 * k(0.6)}deg)`;
      lampG.style.transform = `translate3d(-90px,${-600 * (1 - k(0.5))}px,40px)`;
      shadeB.style.transform = `translate3d(0px,-470px,0px) rotateY(${-cam.yaw}deg)`;
      you.g.classList.toggle('quiet', !s.youTalks);
      them.g.classList.toggle('quiet', !s.themTalks);
      const lk = s.lock;
      bubbleG.style.transform = `translate3d(${LOCK.x}px,${LOCK.y}px,${LOCK.z}px) rotateY(${-cam.yaw}deg) rotateX(${-cam.pitch}deg) scale(${Math.max(0.001, lk)})`;
      bubble.style.opacity = lk * (0.85 + s.hit * 0.15);
      ringG.style.transform = `translate3d(${LOCK.x}px,-163px,${LOCK.z}px) rotateY(${s.now / 40 % 360}deg) scale(${Math.max(0.001, lk)})`;
      ring.style.opacity = lk;
      floorGlow.style.opacity = lk;
      glow.style.transform = `translate3d(-120px,-235px,40px) rotateY(${-cam.yaw}deg) rotateX(${-cam.pitch}deg)`;
      screenGlow.style.opacity = s.screen;
    }

    return { anchors, tileLayer, miniField, update };
  }
  return { build };
})();
