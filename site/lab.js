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
  // One short loop, told two ways. Dibs on (the default): you both talk, only your words get typed, and the cook's
  // bounce off the bubble. Dibs off (the switch by the typed text): plain dictation types you both, mixed together.
  const STEPS = [{ label: 'Dibs', line: 'Dibs types only you.', dur: 0, dibs: true }];
  const CURTAIN = 0.55;
  const stepAt = () => 0;
  const clamp = (v) => Math.min(1, Math.max(0, v));
  const ease = (v) => v * v * (3 - 2 * v);

  // a new pair of sentences each loop: what you dictate, and what the cook says over you
  const LINES = [
    ['Look at the login page and find out why the button stays disabled after I enter my password.', 'What should we cook tonight with rice, spinach, and leftover chicken?'],
    ['Rename the settings tab to preferences and move the dark mode switch to the top.', 'Have you seen the big pan? I need it for the pasta.'],
    ['Tell Sam the draft looks good and I will send my notes by Friday.', 'We are out of onions, can you pick some up tomorrow?'],
  ];
  const FLY = { you: 1.2, them: 1.5 }, YOU_AT = 1.0, YOU_GAP = 0.36, HOLD = 2.4;
  let on = body.dataset.dibs !== 'off', line = 0, YOU = [], THEM = [], EV = [], ARRIVE = [], YOU_TALKS = [], TOTAL = 0, START = [0, 0];
  function build() { // every spoken word: when, who, and whether it bounces off the bubble
    YOU = LINES[line][0].split(' '); THEM = LINES[line][1].split(' ');
    const youEnd = YOU_AT + (YOU.length - 1) * YOU_GAP;
    TOTAL = youEnd + FLY.you + HOLD; START = [0, TOTAL]; STEPS[0].dur = TOTAL;
    YOU_TALKS = [[YOU_AT, youEnd + 0.4]];
    EV = [];
    YOU.forEach((word, i) => EV.push({ t: YOU_AT + i * YOU_GAP, who: 'you', word, lock: on }));
    for (let t = 0.5, k = 0; t < TOTAL - 2.2 && k < THEM.length * 2; t += 0.5, k++) EV.push({ t, who: 'them', word: THEM[k % THEM.length], lock: on, bounce: on });
    EV.forEach((e) => { e.fly = FLY[e.who]; e.at = e.t + e.fly; });
    EV.sort((a, b) => a.t - b.t);
    ARRIVE = EV.filter((e) => !e.bounce).sort((a, b) => a.at - b.at);
  }
  build();

  let t = reduce ? TOTAL - 0.05 : 0, playing = !reduce, evi = 0, clock = 0, loops = 0, curtain = -1, lockAmt = on ? 1 : 0;
  function stateAt(dt) {
    return {
      t, dt, step: 0, clock, loops, playing, reduce,
      p: clamp(t / TOTAL),
      starts: START, total: TOTAL,
      themIn: 1, // the cook is already in the kitchen
      youTalks: YOU_TALKS.some(([a, b]) => t > a && t < b),
      themTalks: t > 0.4 && t < TOTAL - 1.9,
      lock: lockAmt,
    };
  }

  // ---------- scene ----------
  let scene = null, sceneName = pick(want('scene'), SCENES);
  function layout() {
    if (!scene) return;
    const W = show.clientWidth, H = show.clientHeight, narrow = innerWidth <= 820;
    if (!narrow) { dock.style.bottom = ''; scene.layout({ W, H, narrow, top: Math.max(14, H * 0.03), bottom: dock.offsetTop - 12 }); return; }
    // phones: the scene fills the width at the bottom of its box, just above the footer
    scene.layout({ W, H, narrow, top: 0, bottom: H - 4 });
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
  // the Dibs switch: off shows plain dictation typing you both; on brings the bubble back. Either way the loop starts over.
  function setDibs(v) {
    on = v; body.dataset.dibs = on ? 'on' : 'off';
    build();
    if (curtain >= 0) { curtain = -1; show.classList.remove('curtain'); }
    shownStep = -1;
    seek(reduce ? TOTAL - 0.05 : 0);
    if (!reduce) setPlaying(true);
  }
  if (modeEl) { modeEl.setAttribute('aria-label', 'Dibs'); modeEl.addEventListener('click', () => setDibs(!on)); }

  // ---------- what the page shows ----------
  let typedKey = '', shownStep = -1, captionTimer = 0;
  const shownP = STEPS.map(() => -1);
  function renderUI() {
    const step = stepAt(t), lock = on;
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
      modeEl.setAttribute('aria-checked', String(lock));
      typedEl.classList.toggle('lock', lock);
    }
    const list = ARRIVE;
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
    t += dt; clock += dt;
    if (t >= TOTAL) { // the kitchen stays; the words fade, and the next pair of sentences starts
      t = TOTAL - 0.0005;
      if (curtain < 0) { curtain = 0; show.classList.add('curtain'); }
      curtain += dt;
      if (curtain > CURTAIN) { curtain = -1; loops++; line = (line + 1) % LINES.length; build(); seek(0); show.classList.remove('curtain'); }
      return;
    }
    while (evi < EV.length && EV[evi].t <= t) scene.say(EV[evi++], t);
  }

  const jump = !reduce && q.has('at') ? +q.get('at') : null; // for screenshots: run fast to a story second, then hold
  let jumped = jump === null, last = 0;
  function frame(now) {
    requestAnimationFrame(frame);
    const real = Math.min(0.1, last ? (now - last) / 1000 : 0);
    last = now;
    lockAmt = reduce ? +on : on ? Math.min(1, lockAmt + real / 0.8) : Math.max(0, lockAmt - real / 0.45);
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

  // phones: Download for Mac becomes Send to your Mac, which shares the page link (or copies it where sharing isn't there)
  const get = document.querySelector('.cta .button');
  if (get && !document.querySelector('.cta .send')) {
    get.classList.add('get');
    const send = document.createElement('button');
    send.type = 'button'; send.className = 'button send';
    const icon = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 15V4M8 8l4-4 4 4M6 12v7a1 1 0 0 0 1 1h10a1 1 0 0 0 1-1v-7"/></svg>';
    const label = (text) => { send.innerHTML = icon + '<span>' + text + '</span>'; };
    label('Send to your Mac');
    get.after(send);
    const url = 'https://dibs.straybug.com/';
    send.addEventListener('click', async () => {
      if (navigator.share) { try { await navigator.share({ title: 'Dibs', text: 'Dictation that types only your voice. Free for Mac.', url }); } catch (e) { /* closed */ } return; }
      try { await navigator.clipboard.writeText(url); label('Link copied'); } catch (e) { label('dibs.straybug.com'); }
      setTimeout(() => label('Send to your Mac'), 2200);
    });
  }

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
