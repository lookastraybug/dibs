// Lab only: the Type tuner. It edits the seven type roles from style.css live, keeps them in this browser, and copies them as CSS.
(() => {
  const btn = document.getElementById('typeBtn');
  if (!btn) return;
  const root = document.documentElement, cs = getComputedStyle(root);
  const ROLES = [
    ['display', 'Display', 'Dictation that types only your voice.'],
    ['title', 'Title', 'Privacy'],
    ['heading', 'Heading', 'Kept on your Mac'],
    ['lead', 'Lead', 'Always free. Always open source. Always on your device.'],
    ['body', 'Body', 'Look at the login page and find out why the button stays disabled after I enter my password.'],
    ['label', 'Label', 'Download for Mac'],
    ['small', 'Small', 'Privacy  Credits  Made by Arya Bhushan'],
  ];
  const FIELDS = [ // name, label, min, max, step
    ['size', 'Size', 8, 96, 1], ['weight', 'Weight', 300, 800, 10], ['leading', 'Leading', 0.9, 1.9, 0.01],
    ['track', 'Tracking', -0.06, 0.06, 0.001], ['phone', 'Phone', 0.4, 1, 0.01],
  ];
  const KEY = 'dibs-lab-type';
  const base = {};
  for (const [r] of ROLES) for (const [f] of FIELDS) base[`--${r}-${f}`] = cs.getPropertyValue(`--${r}-${f}`).trim();
  let saved = {}; try { saved = JSON.parse(localStorage.getItem(KEY) || '{}'); } catch (e) { saved = {}; }
  const set = (k, v) => { root.style.setProperty(k, v); };
  for (const k in saved) if (k in base) set(k, saved[k]);
  const val = (k) => (root.style.getPropertyValue(k) || base[k]).trim();
  const save = () => { const o = {}; for (const k in base) if (root.style.getPropertyValue(k)) o[k] = root.style.getPropertyValue(k).trim(); try { localStorage.setItem(KEY, JSON.stringify(o)); } catch (e) { /* private mode */ } };

  const panel = document.createElement('aside');
  panel.className = 'tuner'; panel.hidden = true; panel.setAttribute('aria-label', 'Type tuner');
  let html = '<div class="tuner-top"><b>Type</b><label class="tuner-spec"><input type="checkbox" id="tSpec"> Specimen</label><button type="button" id="tReset">Reset</button><button type="button" id="tCopy">Copy CSS</button></div><div class="tuner-body">';
  for (const [r, name] of ROLES) {
    html += `<section><h3>${name}</h3>`;
    for (const [f, label, mn, mx, st] of FIELDS) {
      const k = `--${r}-${f}`;
      html += `<label><span>${label}</span><input type="range" min="${mn}" max="${mx}" step="${st}" data-k="${k}" value="${val(k)}"><output data-o="${k}">${val(k)}</output></label>`;
    }
    html += '</section>';
  }
  panel.innerHTML = html + '</div>';
  document.body.appendChild(panel);

  const spec = document.createElement('div');
  spec.className = 'specimen'; spec.hidden = true; spec.setAttribute('aria-hidden', 'true');
  spec.innerHTML = ROLES.map(([r, name, text]) => `<div class="sp-row"><span class="sp-name">${name}</span><span class="sp sp-${r}">${text}</span></div>`).join('');
  document.body.appendChild(spec);

  const out = (k) => panel.querySelector(`[data-o="${k}"]`);
  panel.addEventListener('input', (e) => {
    const k = e.target.dataset && e.target.dataset.k; if (!k) return;
    set(k, e.target.value); out(k).textContent = e.target.value; save();
    window.dispatchEvent(new Event('resize'));
  });
  panel.querySelector('#tSpec').addEventListener('change', (e) => { spec.hidden = !e.target.checked; });
  panel.querySelector('#tReset').addEventListener('click', () => {
    for (const k in base) { root.style.removeProperty(k); const i = panel.querySelector(`[data-k="${k}"]`); i.value = base[k]; out(k).textContent = base[k]; }
    save(); window.dispatchEvent(new Event('resize'));
  });
  panel.querySelector('#tCopy').addEventListener('click', (e) => {
    const lines = ROLES.map(([r]) => '  ' + FIELDS.map(([f]) => `--${r}-${f}: ${val(`--${r}-${f}`)};`).join(' '));
    const css = `:root {\n${lines.join('\n')}\n}`;
    const done = () => { e.target.textContent = 'Copied'; setTimeout(() => { e.target.textContent = 'Copy CSS'; }, 1400); };
    if (navigator.clipboard) navigator.clipboard.writeText(css).then(done, () => { window.prompt && console.log(css); });
    else console.log(css);
  });
  btn.addEventListener('click', () => { panel.hidden = !panel.hidden; btn.setAttribute('aria-pressed', String(!panel.hidden)); });
})();
