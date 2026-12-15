// Dibs, one screen: one story engine. A scene (window.DibsScenes) draws it; body[data-story] picks how it is told.
// The story is a function of story time t, in seconds, so any step can be jumped to.
// <body data-scene data-story data-wobble> says what the page shows. Only the lab page (it has the preview strip) lets you switch.
(() => {
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const q = new URLSearchParams(location.search);
  const $ = (id) => document.getElementById(id);
  const body = document.body, show = $('show'), stage = $('stage'), dock = $('dock');
  const typedEl = $('typed'), captionEl = $('caption'), modeEl = $('mode'), modeName = $('modeName'), lab = $('lab');
  if (!show || !window.DibsScenes) return;

  const SCENES = ['weighted'].filter((n) => window.DibsScenes[n]), STORIES = ['silent'];
  const store = {
    get(k) { if (!lab) return null; try { return localStorage.getItem('dibs-lab-' + k); } catch (e) { return null; } },
    set(k, v) { if (!lab) return; try { localStorage.setItem('dibs-lab-' + k, v); } catch (e) { /* private mode */ } },
  };
  const pick = (v, list) => (list.includes(v) ? v : list[0]);
  const want = (k) => (lab && (q.get(k) || store.get(k))) || body.dataset[k]; // the lab remembers your last pick; the site shows what <body> says

  // ---------- the story ----------
  const STEPS = [
    { label: 'You dictate', line: 'You dictate a bug report.', dur: 2.6 },
    { label: 'Someone talks', line: 'Someone starts planning dinner.', dur: 4.6 },
    { label: 'Both get typed', line: 'Plain dictation types you both.', dur: 4.6 },
    { label: 'Dibs: only you', line: 'Dibs types only you.', dur: 8.6, dibs: true },
  ];
  const START = STEPS.reduce((a, s, i) => (a.push(a[i] + s.dur), a), [0]);
  const TOTAL = START[STEPS.length], LOCK_AT = START[3], CURTAIN = 0.55;
  const stepAt = (t) => { for (let i = 0; i < STEPS.length; i++) if (t < START[i + 1]) return i; return STEPS.length - 1; };
  const clamp = (v) => Math.min(1, Math.max(0, v));
  const ease = (v) => v * v * (3 - 2 * v);

  const YOU = 'Look at the login page and find out why the button stays disabled after I enter my password.'.split(' ');
  const THEM = 'What should we cook tonight with rice, spinach, and leftover chicken?'.split(' ');
  const FLY = { you: 1.2, them: 1.5 };
  const EV = []; // every spoken word: when, who, and whether Dibs is on
  YOU.forEach((word, i) => EV.push({ t: 0.7 + i * 0.44, who: 'you', word, lock: false }));
  for (let t = START[1] + 0.8, k = 0; t < LOCK_AT - 1.6; t += 0.5, k++) EV.push({ t, who: 'them', word: THEM[k % THEM.length], lock: false });
  YOU.forEach((word, i) => EV.push({ t: LOCK_AT + 1.0 + i * 0.3, who: 'you', word, lock: true }));
  for (let t = LOCK_AT + 0.5, k = 0; t < TOTAL - 2.2; t += 0.5, k++) EV.push({ t, who: 'them', word: THEM[k % THEM.length], lock: true, bounce: true });
  EV.forEach((e) => { e.fly = FLY[e.who]; e.at = e.t + e.fly; });
  EV.sort((a, b) => a.t - b.t);
  const ARRIVE = [false, true].map((lock) => EV.filter((e) => e.lock === lock && !e.bounce).sort((a, b) => a.at - b.at));
  const YOU_TALKS = [[0.7, 0.7 + (YOU.length - 1) * 0.44 + 0.4], [LOCK_AT + 1.0, LOCK_AT + 1.0 + (YOU.length - 1) * 0.3 + 0.4]];

  let t = reduce ? TOTAL - 0.05 : 0, playing = !reduce, evi = 0, clock = 0, loops = 0, curtain = -1;
  function stateAt(dt) {
    const step = stepAt(t);
    return {
      t, dt, step, clock, loops, playing, reduce,
      p: clamp((t - START[step]) / STEPS[step].dur),
      starts: START, total: TOTAL,
      themIn: ease(clamp((t - START[1] + 0.6) / 1.15)), // the second person walks in during your first sentence
      youTalks: YOU_TALKS.some(([a, b]) => t > a && t < b),
      themTalks: t > START[1] + 0.7 && t < TOTAL - 1.9,
      lock: reduce ? +(t >= LOCK_AT) : clamp((t - LOCK_AT) / 0.8),
    };
  }

  // ---------- scene ----------
  let scene = null, sceneName = pick(want('scene'), SCENES);
  function layout() {
    if (!scene) return;
    const W = show.clientWidth, H = show.clientHeight, narrow = innerWidth <= 820;
    scene.layout({ W, H, narrow, top: narrow ? 16 : Math.max(14, H * 0.03), bottom: dock.offsetTop - (narrow ? 8 : 12) });
  }
  function setScene(name) {
    if (scene && scene.destroy) scene.destroy();
    stage.innerHTML = ''; stage.removeAttribute('style');
    sceneName = name; body.dataset.scene = name; store.set('scene', name);
    scene = window.DibsScenes[name](stage, { reduce });
    body.classList.toggle('own-typed', !!scene.ownTyped);
    typedKey = '';
    layout();
    scene.update(stateAt(0));
    document.querySelectorAll('.lab [data-scene]').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.scene === name)));
  }
  let storyName = pick(want('story'), STORIES);
  function setStory(name) {
    storyName = name; body.dataset.story = name; store.set('story', name);
    document.querySelectorAll('.lab [data-story]').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.story === name)));
    layout();
  }

  // Wobble: how much the ink line moves, 0 to 100. 100 is the first version. Only the ink line scenes use it.
  const wobIn = $('wobble'), wobOut = $('wobbleOut');
  function setWobble(v) {
    v = Math.round(Math.min(100, Math.max(0, v)));
    body.dataset.wobble = String(v); store.set('wobble', String(v));
    if (wobIn) { wobIn.value = String(v); wobOut.textContent = String(v); }
  }
  const wob0 = want('wobble');
  setWobble(wob0 === undefined || wob0 === null || wob0 === '' || isNaN(+wob0) ? 65 : +wob0);
  if (wobIn) wobIn.addEventListener('input', () => setWobble(+wobIn.value));

  // Words: chips, or plain text in each speaker's colour. The lab lets you switch; the site shows what <body> says.
  const WORDS = ['chips', 'plain'];
  function setWords(v) {
    body.dataset.words = v; store.set('words', v);
    document.querySelectorAll('.lab [data-words]').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.words === v)));
  }
  setWords(pick(want('words'), WORDS));
  document.querySelectorAll('.lab [data-words]').forEach((b) => b.addEventListener('click', () => setWords(b.dataset.words)));

  // ---------- controls ----------
  function setPlaying(on) {
    playing = on;
    body.classList.toggle('paused', !on);
    document.querySelectorAll('.pause').forEach((b) => {
      b.setAttribute('aria-pressed', String(!on));
      b.setAttribute('aria-label', on ? 'Pause the story' : 'Play the story');
    });
  }
  function seek(to) {
    t = to;
    evi = EV.findIndex((e) => e.t >= t); if (evi < 0) evi = EV.length;
    if (scene) scene.clear();
    typedKey = '';
  }
  function goStep(i) {
    if (curtain >= 0) { curtain = -1; show.classList.remove('curtain'); }
    if (reduce) seek(START[i + 1] - 0.05); // no motion: show how the step ends
    else { seek(START[i] + 0.001); setPlaying(true); }
  }

  const stepEls = STEPS.map(() => []);
  const pauseHTML = $('pause').outerHTML.replace(' id="pause"', '');
  STEPS.forEach((s, i) => {
    const mk = (parent, html) => { if (!parent) return; const el = document.createElement(parent.id === 'dots' ? 'span' : 'li'); el.innerHTML = html; if (s.dibs) el.classList.add('dibs'); parent.appendChild(el); stepEls[i].push(el); el.querySelector('button').addEventListener('click', () => goStep(i)); };
    mk($('steps'), `<button type="button"><span class="bar"><i></i></span><span class="lbl">${s.label}</span></button>`);
    mk($('list'), `<button type="button" class="row"><span class="ring"><span>${i + 1}</span></span>${s.line}</button>${pauseHTML}`);
    mk($('dots'), `<button type="button" aria-label="${s.label}"><span class="bar"><i></i></span></button>`);
  });
  document.querySelectorAll('.pause').forEach((b) => b.addEventListener('click', () => setPlaying(!playing)));
  document.querySelectorAll('.lab [data-scene]').forEach((b) => b.addEventListener('click', () => setScene(b.dataset.scene)));
  document.querySelectorAll('.lab [data-story]').forEach((b) => b.addEventListener('click', () => setStory(b.dataset.story)));
  if (q.get('ui') === '0') body.classList.add('no-lab');

  // ---------- what the page shows ----------
  let typedKey = '', shownStep = -1, captionTimer = 0;
  const shownP = STEPS.map(() => -1);
  function renderUI() {
    const step = stepAt(t), lock = t >= LOCK_AT;
    STEPS.forEach((s, i) => {
      const p = clamp((t - START[i]) / s.dur);
      if (Math.abs(p - shownP[i]) > 0.002 || (p === 1) !== (shownP[i] === 1) || (p === 0) !== (shownP[i] === 0)) {
        shownP[i] = p;
        stepEls[i].forEach((el) => el.style.setProperty('--p', p.toFixed(3)));
      }
    });
    if (step !== shownStep) {
      shownStep = step;
      stepEls.forEach((els, i) => els.forEach((el) => {
        el.classList.toggle('on', i === step); el.classList.toggle('done', i < step);
        const b = el.querySelector('button'); if (i === step) b.setAttribute('aria-current', 'step'); else b.removeAttribute('aria-current');
      }));
      clearTimeout(captionTimer);
      if (!captionEl) { /* this page tells the story without a caption */ }
      else if (reduce || !captionEl.textContent) captionEl.textContent = STEPS[step].line;
      else {
        captionEl.classList.add('out');
        captionTimer = setTimeout(() => { captionEl.textContent = STEPS[step].line; captionEl.classList.remove('out'); }, 220);
      }
      modeEl.classList.toggle('lock', lock);
      modeName.textContent = lock ? 'Dibs' : 'Plain dictation';
      typedEl.classList.toggle('lock', lock);
    }
    const list = ARRIVE[+lock];
    let n = 0; while (n < list.length && list[n].at <= t) n++;
    const key = (lock ? 'L' : 'P') + n;
    if (key !== typedKey) {
      typedKey = key;
      const html = list.slice(0, n).map((e) => (e.who === 'them' ? `<span class="t">${e.word}</span>` : e.word)).join(' ');
      typedEl.innerHTML = `<div class="tx">${html}<span class="caret"></span></div>`;
      const tx = typedEl.firstChild;
      tx.scrollTop = tx.scrollHeight;
      tx.classList.toggle('over', tx.scrollHeight > tx.clientHeight + 1);
      if (scene && scene.typed) scene.typed(html, lock);
    }
  }

  // ---------- clock ----------
  function advance(dt) {
    const wasLock = t >= LOCK_AT;
    t += dt; clock += dt;
    if (t >= TOTAL) { // hold the last frame, lower the curtain, start again
      t = TOTAL - 0.0005;
      if (curtain < 0) { curtain = 0; show.classList.add('curtain'); }
      curtain += dt;
      if (curtain > CURTAIN) { curtain = -1; loops++; seek(0); show.classList.remove('curtain'); }
      return;
    }
    if (!wasLock && t >= LOCK_AT) scene.clear();
    while (evi < EV.length && EV[evi].t <= t) { const e = EV[evi++]; if (e.lock === (t >= LOCK_AT)) scene.say(e, t); }
  }

  const jump = !reduce && q.has('at') ? +q.get('at') : null; // for screenshots: run fast to a story second, then hold
  let jumped = jump === null, last = 0;
  function frame(now) {
    requestAnimationFrame(frame);
    const real = Math.min(0.1, last ? (now - last) / 1000 : 0);
    last = now;
    let speed = 1;
    if (!jumped) { if (t < jump) speed = 5; else { jumped = true; setPlaying(false); } }
    if (playing && real > 0) {
      const total = real * speed, n = Math.ceil(total / (1 / 30));
      for (let i = 0; i < n; i++) { advance(total / n); scene.update(stateAt(total / n)); }
    } else scene.update(stateAt(0));
    renderUI();
  }

  setStory(storyName);
  setScene(sceneName);
  setPlaying(playing);
  if (jump !== null) seek(Math.max(0, jump - 3.2));
  new ResizeObserver(layout).observe(show);
  new ResizeObserver(layout).observe(dock);
  addEventListener('resize', layout);
  if (document.fonts && document.fonts.ready) document.fonts.ready.then(layout);
  requestAnimationFrame(frame);
  window.__dibs = { seek, setScene, setStory, setPlaying, get t() { return t; }, total: TOTAL };

  // glass buttons: the light inside follows the pointer
  document.querySelectorAll('.button').forEach((el) => {
    el.addEventListener('pointermove', (e) => {
      const r = el.getBoundingClientRect();
      el.style.setProperty('--mx', `${e.clientX - r.left}px`);
      el.style.setProperty('--my', `${e.clientY - r.top}px`);
    });
    el.addEventListener('pointerleave', () => { el.style.removeProperty('--mx'); el.style.removeProperty('--my'); });
  });
})();
