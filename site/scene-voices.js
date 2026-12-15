// Dibs scene: Voices. No characters. Your voice is the gel from the Dibs icon, the other voice is a grey one,
// and Dibs is a glass sphere around you and what you are writing.
(() => {
  const clamp = (v) => Math.min(1, Math.max(0, v));
  const back = (v) => { const c = 1.6; const u = v - 1; return 1 + (c + 1) * u * u * u + c * u * u; };

  window.DibsScenes.voices = (stage, opt) => {
    let geo = null, narrow = null, words = null, hit = 0, phase = 0;
    const el = {};

    const GEO = {
      wide: { w: 860, h: 640, you: [196, 176, 58], them: [742, 132, 48], ball: [326, 326, 292], field: [106, 398, 440, 100], floor: 628 },
      tall: { w: 680, h: 640, you: [214, 170, 54], them: [590, 104, 42], ball: [318, 338, 290], field: [118, 400, 400, 116], floor: 632 },
    };

    function build() {
      const g = geo, [bx, by, br] = g.ball, [fx, fy, fw, fh] = g.field;
      stage.innerHTML = `
        <div class="flat sv">
          <div class="sv-ground" style="left:${bx - br * 0.72}px;top:${g.floor - 16}px;width:${br * 1.44}px"></div>
          <div class="sv-ball under" style="left:${bx - br}px;top:${by - br}px;width:${br * 2}px;height:${br * 2}px"></div>
          <div class="sv-orb you" style="left:${g.you[0]}px;top:${g.you[1]}px;--r:${g.you[2]}px"><i></i><i></i><i></i><img src="img/gel.png" alt=""><span>You</span></div>
          <div class="sv-orb them" style="left:${g.them[0]}px;top:${g.them[1]}px;--r:${g.them[2]}px"><i></i><i></i><i></i><img src="img/gel.png" alt=""><span>Someone else</span></div>
          <div class="sv-field typed" style="left:${fx}px;top:${fy}px;width:${fw}px;min-height:${fh}px"><div class="tx"></div></div>
          <div class="sv-ball over" style="left:${bx - br}px;top:${by - br}px;width:${br * 2}px;height:${br * 2}px"><b></b><u></u></div>
          <div class="sv-hits"></div>
          <div class="chips"></div>
        </div>`;
      const root = stage.firstElementChild;
      el.you = root.querySelector('.sv-orb.you'); el.them = root.querySelector('.sv-orb.them');
      el.under = root.querySelector('.sv-ball.under'); el.over = root.querySelector('.sv-ball.over');
      el.ground = root.querySelector('.sv-ground'); el.field = root.querySelector('.sv-field'); el.hits = root.querySelector('.sv-hits');
      words = window.DibsWords2D(root.querySelector('.chips'), {
        mouth: (who) => (who === 'you' ? [g.you[0] + g.you[2] * 0.95, g.you[1] + g.you[2] * 0.25] : [g.them[0] - g.them[2] * 0.8, g.them[1] + g.them[2] * 0.5]),
        target: (who) => (who === 'you' ? [fx + fw * 0.4, fy + 12] : [fx + fw * 0.72, fy + 12]),
        arc: { you: 10, them: 110 }, lean: { you: 150, them: 0 }, bounce: { keep: 0.22, push: 110, lift: 70 },
        bubble: { x: bx, y: by, r: br }, floor: g.floor, walls: [20, g.w - 46], surfaces: [],
        onHit(x, y, power) {
          hit = Math.max(hit, power);
          if (power < 1 || opt.reduce) return;
          const r = document.createElement('i');
          r.style.left = x + 'px'; r.style.top = y + 'px';
          r.style.transform = `rotate(${Math.atan2(y - by, x - bx)}rad)`;
          el.hits.appendChild(r);
          r.addEventListener('animationend', () => r.remove());
        },
      });
    }

    return {
      ownTyped: true,
      layout(box) {
        if (narrow !== box.narrow) { narrow = box.narrow; geo = narrow ? GEO.tall : GEO.wide; build(); }
        window.DibsFit(stage, box, geo.w, geo.h, null, 0.5);
      },
      typed(html, lock) {
        if (!el.field) return;
        el.field.innerHTML = `<div class="tx">${html}<span class="caret"></span></div>`;
        el.field.classList.toggle('lock', lock);
        const tx = el.field.firstChild;
        tx.scrollTop = tx.scrollHeight;
        tx.classList.toggle('over', tx.scrollHeight > tx.clientHeight + 1);
      },
      say(ev) { words.say(ev); },
      clear() { words.clear(); el.hits.innerHTML = ''; },
      update(s) {
        phase += s.dt;
        const bob = opt.reduce ? 0 : Math.sin(phase * 1.1) * 3;
        el.you.classList.toggle('talk', s.youTalks && !opt.reduce);
        el.them.classList.toggle('talk', s.themTalks && !opt.reduce);
        el.you.style.transform = `translate(-50%,-50%) translateY(${bob.toFixed(2)}px) scale(${(1 + (s.youTalks && !opt.reduce ? Math.abs(Math.sin(phase * 7.5)) * 0.035 : 0)).toFixed(3)})`;
        const tin = s.themIn;
        el.them.style.opacity = tin.toFixed(3);
        el.them.style.transform = `translate(-50%,-50%) translate(${((1 - tin) * 150).toFixed(1)}px,${(-bob).toFixed(2)}px) scale(${(0.8 + 0.2 * tin + (s.themTalks && !opt.reduce ? Math.abs(Math.sin(phase * 6.3 + 1)) * 0.04 : 0)).toFixed(3)})`;
        const k = s.lock, grow = opt.reduce ? k : 0.82 + 0.18 * back(clamp(k));
        hit *= s.dt > 0 ? Math.pow(0.02, s.dt) : 1;
        for (const b of [el.under, el.over]) { b.style.opacity = clamp(k * 1.4).toFixed(3); b.style.transform = `scale(${(k > 0 ? grow : 0.82).toFixed(4)})`; }
        el.over.style.setProperty('--hit', hit.toFixed(3));
        el.ground.style.opacity = (k * 0.9).toFixed(3);
        words.update(s.t, s.dt);
      },
      destroy() { stage.innerHTML = ''; },
    };
  };
})();
