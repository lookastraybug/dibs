// Dibs scene: the kitchen as a weighted line drawing. Each object's outermost outline is the boldest line,
// and every line inside that boundary is thinner and lighter (black at lower opacity).
(() => {
  const clamp = (v) => Math.min(1, Math.max(0, v));
  const back = (v) => { const c = 1.6, u = v - 1; return 1 + (c + 1) * u * u * u + c * u * u; };
  const W0 = 1000, H0 = 584, GROUND = 540, DOME = { x: 330, y: 394, r: 238 };

  // limbs are thick round lines: every outline first, then every fill, so a bent arm reads as one piece
  const limbs = (V, cls, parts) =>
    `<g class="limb ${cls}"><g class="los">` +
    parts.map(([d, w, j]) => `<path class="o" d="${d}" stroke-width="${(w + 2 * V.inner).toFixed(2)}"${j ? ` data-j="${j}"` : ''}/>`).join('') + '</g>' +
    parts.map(([d, w, j]) => `<path class="f" d="${d}" stroke-width="${w}"${j ? ` data-j="${j}"` : ''}/>`).join('') + '</g>';
  // a point on the dome, a degrees clockwise from the top, at radius r
  const on = (a, r) => { const k = (a * Math.PI) / 180; return `${(DOME.x + Math.sin(k) * r).toFixed(1)} ${(DOME.y - Math.cos(k) * r).toFixed(1)}`; };
  const arc = (a0, a1, r) => `M${on(a0, r)}A${r} ${r} 0 0 1 ${on(a1, r)}`;

  const FAR = () => `
    <g class="far">
      <g class="p-win obj"><!-- window, night outside -->
      <rect class="c frame" x="84" y="132" width="156" height="190" rx="8"/>
      <rect class="k" x="96" y="144" width="60" height="77" rx="2.5"/><rect class="k" x="168" y="144" width="60" height="77" rx="2.5"/>
      <rect class="k" x="96" y="233" width="60" height="77" rx="2.5"/><rect class="k" x="168" y="233" width="60" height="77" rx="2.5"/>
      <path class="w" d="M205 165a15 15 0 1 0 10 25a12.5 12.5 0 0 1 -10 -25z"/>
      <path class="tw" d="M118 162v9M113.500 166.500h9M138 286v7M134.500 289.500h7"/>
      <circle class="w" cx="140" cy="196" r="1.6"/><circle class="w" cx="112" cy="258" r="1.6"/><circle class="w" cx="206" cy="270" r="1.8"/><circle class="w" cx="184" cy="292" r="1.4"/><circle class="w" cx="186" cy="208" r="1.3"/>
      <rect class="c sill" x="74" y="320" width="176" height="11" rx="5"/>
      </g><g class="p-clock obj"><!-- clock -->
      <circle class="c" cx="636" cy="104" r="26"/>
      <path class="d" d="M636 84v5M636 119v5M616 104h5M651 104h5"/>
      <path class="l" d="M636 104V92M636 104L646 109"/>
      <path class="sec" data-j="sec" d="M636 109V86"/>
      <circle class="dot" cx="636" cy="104" r="2.4"/>
      </g><g class="p-lamp obj"><!-- lamp -->
      <path class="l" d="M474 -6V140"/>
      <path class="c shade" d="M444 178L457 142Q474 133 491 142L504 178Z"/>
      <path class="l" d="M452 194l-7 15M474 196v17M496 194l7 15"/>
      </g><g class="p-shelf obj"><!-- shelf -->
      <rect class="c board" x="772" y="238" width="188" height="9" rx="4.500"/>
      <path class="l" d="M792 247v14M940 247v14"/>
      <rect class="c" x="786" y="202" width="27" height="36" rx="6"/><rect class="c" x="790" y="193" width="19" height="9" rx="3"/><path class="d" d="M792 214h15M792 221h9"/>
      <path class="c" d="M829 238V214Q829 206 834 202V190H844V202Q849 206 849 214V238Z"/><path class="d" d="M829 218h20M829 229h20"/>
      <path class="c bowl" d="M862 221H904Q904 238 883 238Q862 238 862 221Z"/>
      <path class="c leaf" d="M932 216C928 200 918 194 912 191C911 204 920 214 932 216Z"/><path class="c leaf" d="M932 216C934 198 944 190 953 187C953 202 944 212 932 216Z"/><path class="c leaf" d="M932 216C929 202 931 189 934 180C940 191 938 206 932 216Z"/>
      <path class="c pot2" d="M917 216H947L943 238H921Z"/>
    </g></g>`;

  const NEAR = (V) => `
    <g class="near">
      <path class="l floorline" d="M44 ${GROUND}H966"/>

      <g class="p-stove obj"><!-- stove -->
      <rect class="c body" x="790" y="402" width="180" height="${GROUND - 402}"/>
      <rect class="c hob" x="782" y="392" width="196" height="13" rx="4"/>
      <circle class="d" cx="812" cy="415.500" r="3.400"/><circle class="d" cx="826" cy="415.500" r="3.400"/><circle class="d" cx="936" cy="415.500" r="3.400"/><circle class="d" cx="950" cy="415.500" r="3.400"/>
      <rect class="c door" x="806" y="427" width="86" height="96" rx="8"/><rect class="k" x="818" y="450" width="62" height="60" rx="5"/>
      <path class="l" d="M820 438.500H878"/>
      <rect class="c door" x="904" y="427" width="54" height="42" rx="6"/><rect class="c door" x="904" y="479" width="54" height="44" rx="6"/>
      <path class="l" d="M922 440h18M922 492h18"/>
      <path class="d vapor" d="M846 338c-9-10 9-18 0-29s9-18 0-28"/><path class="d vapor v2" d="M869 334c-9-10 9-18 0-29s9-17 0-26"/>
      <rect class="c" x="815" y="370" width="14" height="8" rx="4"/><rect class="c" x="885" y="370" width="14" height="8" rx="4"/>
      <rect class="c tn" x="826" y="362" width="62" height="31" rx="7"/>
      <path class="c tn" d="M823 363Q857 345 891 363Z"/><circle class="c" cx="857" cy="349" r="4.500"/>

      </g><g class="p-chair obj"><!-- chair -->
      ${limbs(V, 'wood', [['M211 452Q204 388 203 322', 9], ['M206 461L200 ' + GROUND, 8], ['M280 461L285 ' + GROUND, 8]])}
      <rect class="c seat" x="194" y="449" width="96" height="12" rx="6"/>

      </g><!-- you -->
      <g id="you" class="obj">
        ${limbs(V, 'leg', [['M252 438L328 437', 26], ['M328 437L316 514', 22]])}
        <path class="k" d="M305 512H326Q331 512 333 517Q351 521 357 531Q359 540 351 540H307Q302 540 302 535Z"/>
        <path class="c b top" d="M234 450C224 414 223 372 234 343C242 326 257 318 272 317H283C297 321 304 336 304 353C304 383 300 420 295 450Z"/>
        <path class="d" d="M236 439Q265 443 295 439"/>
        <path class="c" d="M265 300L263 320Q273 326 285 320L283 304Z"/>
        <path class="d" d="M261 319Q273 330 287 319"/>
        <g data-j="youHead">
          <path class="c" d="M248 286C246 263 260 251 278 251C296 251 307 262 307 276L312 287Q313 290 309 291L307 292C307 300 303 306 295 308C284 310 272 309 263 304C254 299 249 294 248 286Z"/>
          <path class="k" d="M245 288C239 259 255 244 279 244C298 244 310 254 310 269C301 263 291 262 285 267C281 271 280 277 276 280L271 281C267 279 263 281 262 287C262 293 257 299 251 298C247 296 246 292 245 288Z"/>
          <path class="c" d="M266 283C262 283 261 287 262 291C263 295 267 297 270 295C272 292 271 286 266 283Z"/>
          <path class="d" d="M268 252Q287 252 299 262"/>
        </g>
        ${limbs(V, 'blue', [['M268 344L297 391', 21], ['M297 391L360 385', 18, 'youFore']])}
        <g data-j="youFore">
          <path class="c b" d="M352 374L364 373L365 396L353 397Z"/>
          <path class="c" d="M364 375C374 372 385 374 391 379C394 382 394 388 389 389L365 393Z"/>
          <path class="d" d="M370 376Q373 370 379 372M378 389L386 388"/>
        </g>
      </g>

      <g class="p-table obj"><!-- table, laptop, mug -->
      <rect class="c leg" x="345" y="404" width="11" height="${GROUND - 404}"/><rect class="c leg" x="544" y="404" width="11" height="${GROUND - 404}"/>
      <rect class="c apron2" x="338" y="402" width="224" height="13"/>
      <rect class="c top2" x="298" y="392" width="304" height="13" rx="5"/>
      <g class="p-laptop"><rect class="c tn" x="384" y="385" width="76" height="8" rx="3.500"/>
      <g transform="rotate(20 459 390)"><rect class="c tn" x="455" y="312" width="7" height="80" rx="3.500"/><rect class="lcd" x="451.800" y="320" width="3.200" height="62" rx="1.600"/></g>
      </g><g class="p-mug"><path class="d" d="M542 379q11 2.500 0 12"/><rect class="c" x="524" y="374" width="19" height="19" rx="4"/></g></g>

      <!-- the other person -->
      <g id="them" class="obj">
        ${limbs(V, 'sleeve', [['M721 286L734 338', 18], ['M734 338L733 388', 15]])}
        <g data-j="themLegB">${limbs(V, 'leg dark', [['M711 392L713 514', 23]])}<path class="k" d="M724 512H702Q698 512 696 517Q678 521 672 531Q670 540 678 540H722Q727 540 727 535Z"/></g>
        <g data-j="themLegA">${limbs(V, 'leg dark', [['M688 392L685 514', 23]])}<path class="k" d="M697 512H675Q671 512 669 517Q651 521 645 531Q643 540 651 540H695Q700 540 700 535Z"/></g>
        <path class="c shirt" d="M665 406C660 362 660 302 667 276C673 261 685 252 700 252C716 252 728 261 733 277C739 305 737 362 731 406Z"/>
        <path class="d" d="M689 253L699 270L709 253"/>
        <path class="c tn apron" d="M664 300H701L707 462Q707 472 697 472H669Q659 472 660 462Z"/>
        <path class="d" d="M666 300L686 256M700 300L708 258"/>
        <path class="d" d="M702 336H733M733 336q9 -7 11 1q-3 8 -11 -1"/>
        <path class="d" d="M670 392h24v18q0 6 -6 6h-12q-6 0 -6 -6z"/>
        <path class="d" d="M653 320L671 330"/>
        <path class="c" d="M688 234L690 255L707 255L705 232Z"/>
        <g data-j="themHead">
          <path class="c" d="M724 216C726 193 712 181 694 181C676 181 666 193 666 207L661 217Q660 220 664 221L666 222C666 230 670 237 678 239C689 241 701 239 709 234C718 229 723 224 724 216Z"/>
          <path class="k" d="M727 218C733 189 717 174 694 174C676 174 662 184 662 199C671 193 681 192 687 197C691 201 692 207 696 210L701 211C705 209 709 211 710 217C710 223 715 229 721 228C725 226 726 222 727 218Z"/>
          <path class="c" d="M704 213C708 213 709 217 708 221C707 225 703 227 700 225C698 222 699 216 704 213Z"/>
          <path class="d" d="M700 181Q681 180 670 190"/>
        </g>
        ${limbs(V, 'sleeve', [['M685 284L656 335', 19], ['M656 335L630 303', 16, 'themFore']])}
        <g data-j="themFore">
          ${limbs(V, 'spoon', [['M633 311L601 250', 4.5]])}
          <ellipse class="c spoon" cx="596" cy="238" rx="10" ry="14.500" transform="rotate(-27 596 238)"/>
          <g transform="translate(629 300) rotate(-27)">
            <rect class="c" x="-9" y="-10" width="18" height="21" rx="7"/>
            <path class="d" d="M-9 -3H-3M-9 2H-3M-9 7H-4"/>
            <path class="c" d="M2 -8C3 -15 -3 -17 -7 -12Q-8 -9 -4 -8Z"/>
          </g>
        </g>
      </g>
    </g>`;

  const make = (V) => (stage, opt) => {
    // Safari and every iPhone/iPad browser (all WebKit) redraw the SVG wobble filter over the whole scene each frame, about 21 fps, so they get straight lines
    const ua = navigator.userAgent, webkit = /AppleWebKit/.test(ua) && (!/Chrome|Chromium|Edg|OPR|Android/.test(ua) || /iPhone|iPad|iPod/.test(ua));
    stage.innerHTML = `
      <div class="ink ink2" style="height:${H0}px; --iw: ${V.inner}px; --io: ${V.io}; --dw: ${V.detail}px; --do: ${V.do}; --ow: ${2.6 + V.edge}px">
        <svg viewBox="0 0 ${W0} ${H0}" width="${W0}" height="${H0}" aria-hidden="true">
          <defs>
            <clipPath id="ink-above"><rect x="-200" y="-400" width="${W0 + 400}" height="${GROUND + 400}"/></clipPath>
            <filter id="ink-wob" x="-3%" y="-6%" width="106%" height="112%"><feTurbulence type="fractalNoise" baseFrequency="0.011" numOctaves="1" seed="4" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="2.5" xChannelSelector="R" yChannelSelector="G"/></filter>
            <radialGradient id="ink-wash"><stop offset="0" stop-color="#36abf3" stop-opacity="0.03"/><stop offset="0.7" stop-color="#36abf3" stop-opacity="0.07"/><stop offset="1" stop-color="#36abf3" stop-opacity="0.16"/></radialGradient>
          </defs>
          <g class="art">
          <g class="dome" clip-path="url(#ink-above)"><circle class="wash" cx="${DOME.x}" cy="${DOME.y}" r="${DOME.r}"/></g>
          ${FAR()}${NEAR(V)}
          <g class="dome" clip-path="url(#ink-above)">
            <circle class="pulse" cx="${DOME.x}" cy="${DOME.y}" r="${DOME.r}"/>
            <circle class="ring" cx="${DOME.x}" cy="${DOME.y}" r="${DOME.r}"/>
            <path class="shine" d="${arc(14, 34, DOME.r - 15)}${arc(40, 44, DOME.r - 15)}"/>
            <g class="fx"></g>
          </g>
          </g>
        </svg>
        <div class="chips"></div>
      </div>`;
    const root = stage.firstElementChild;
    // each object's outer outline: a copy of the object drawn behind it in ink, every stroke widened by the edge width.
    // Plain strokes, not a filter, so the browser has no filter to recompute every frame.
    root.querySelectorAll('.obj').forEach((g) => {
      const h = g.cloneNode(true);
      h.removeAttribute('id'); h.classList.remove('obj'); h.classList.add('halo');
      h.querySelectorAll('[id]').forEach((n) => n.removeAttribute('id'));
      const from = g.querySelectorAll('*'), to = h.querySelectorAll('*');
      from.forEach((n, i) => {
        if (!(n instanceof SVGGeometryElement)) return;
        const cs = getComputedStyle(n), m = to[i].style;
        const filled = cs.fill !== 'none', stroked = cs.stroke !== 'none';
        const sw = stroked ? parseFloat(cs.strokeWidth) || 0 : 0, so = stroked ? +cs.strokeOpacity : 0;
        m.fill = filled ? 'var(--line)' : 'none';
        m.fillOpacity = cs.fillOpacity;
        m.stroke = 'var(--line)';
        m.strokeWidth = (2 * V.edge + sw).toFixed(2) + 'px';
        m.strokeOpacity = filled ? cs.fillOpacity : so;
        m.strokeLinejoin = 'round';
        m.strokeLinecap = cs.strokeLinecap === 'butt' ? 'square' : cs.strokeLinecap;
      });
      h.querySelectorAll('.vapor').forEach((n) => n.remove());
      g.before(h);
    });
    const J = {};
    root.querySelectorAll('[data-j]').forEach((n) => (J[n.dataset.j] = J[n.dataset.j] || []).push(n));
    const rot = (name, a, cx, cy) => (J[name] || []).forEach((n) => n.setAttribute('transform', `rotate(${a.toFixed(2)} ${cx} ${cy})`));
    const them = root.querySelector('#them'), themHalo = them.previousElementSibling, domes = [...root.querySelectorAll('.dome')];
    const circles = [...root.querySelectorAll('.dome circle')], pulse = root.querySelector('.pulse'), shine = root.querySelector('.shine'), fx = root.querySelector('.fx'), art = root.querySelector('.art'), turb = root.querySelector('feTurbulence'), disp = root.querySelector('feDisplacementMap');
    let themX = 0, hit = 0, phase = 0, now = 0, wob = -1, boil = 0;
    const marks = []; // where a word hit the dome: two short lines that spread and fade
    const walls = [40, 962]; // phones show the scene only up to x 762 (scenes.css hides the shelf and stove), so there the words stop short of that edge
    const floor = root.querySelector('.floorline');
    const words = window.DibsWords2D(root.querySelector('.chips'), {
      mouth: (who) => (who === 'you' ? [312, 300] : [660 + themX, 232]),
      target: () => [452, 352],
      arc: { you: 64, them: 104 },
      bubble: DOME, bubbleFloor: GROUND, floor: GROUND, walls,
      surfaces: [[298, 602, 392], [782, 978, 392]],
      bounce: { keep: 0.34, push: 170, lift: 90 },
      onHit(x, y, power) {
        hit = Math.max(hit, power);
        if (power < 1) return;
        const el = document.createElementNS('http://www.w3.org/2000/svg', 'path');
        el.setAttribute('class', 'hitmark');
        fx.appendChild(el);
        marks.push({ el, a: (Math.atan2(x - DOME.x, DOME.y - y) * 180) / Math.PI, born: now });
      },
    });
    const clearMarks = () => { marks.forEach((m) => m.el.remove()); marks.length = 0; };

    return {
      layout(box) {
        walls[1] = box.narrow ? 710 : 962;
        floor.setAttribute('d', box.narrow ? `M0 ${GROUND}H${W0}` : `M44 ${GROUND}H966`); // edge to edge on phones
        window.DibsFit(stage, box, W0, H0, box.narrow ? [74, 762] : [56, 990], undefined, true, 0.74, 1); },
      say(ev) { words.say(ev); },
      clear() { words.clear(); clearMarks(); hit = 0; },
      update(s) {
        phase += s.dt; now = s.t;
        const still = opt.reduce, tin = s.themIn;
        // Wobble (a lab slider, 0 to 100): the line bends and is redrawn a few times a second. 100 is the first version.
        const amt = webkit ? 0 : Math.min(1, Math.max(0, (+document.body.dataset.wobble || 0) / 100));
        if (amt !== wob) { wob = amt; art.style.filter = amt > 0 ? 'url(#ink-wob)' : ''; disp.setAttribute('scale', (5 * amt).toFixed(2)); }
        if (amt > 0 && !still && s.dt > 0 && (boil += s.dt) > 0.17) { boil = 0; turb.setAttribute('seed', String(2 + Math.floor(phase * 6) % 3)); }
        themX = (1 - tin) * 470;
        them.style.visibility = themHalo.style.visibility = tin > 0.001 ? 'visible' : 'hidden';
        // the cook walks in: legs swing from the hip, the body dips when they are apart, and it all settles on arrival
        const settle = Math.min(1, (1 - tin) * 5), swing = tin > 0 && tin < 1 ? Math.sin(tin * Math.PI * 4) * settle : 0;
        for (const g of [them, themHalo]) g.setAttribute('transform', `translate(${themX.toFixed(1)} ${(Math.abs(swing) * 4.6).toFixed(1)})`);
        rot('themLegA', swing * 15, 700, 400); rot('themLegB', -swing * 15, 700, 400);
        // people move like people: a slow breath, a small nod with each phrase, the cook's spoon keeps time
        rot('youHead', still ? 0 : Math.sin(phase * 0.8) * 0.7 + (s.youTalks ? Math.sin(phase * 5.2) * 1.3 : 0), 268, 318);
        rot('youFore', still ? 0 : Math.sin(phase * 1.3) * 0.8, 296, 390);
        rot('themHead', still ? 0 : Math.sin(phase * 0.7 + 1) * 0.7 + (s.themTalks ? Math.sin(phase * 4.6) * 1.6 : 0), 696, 248);
        rot('themFore', still ? 0 : -4 + Math.sin(phase * (s.themTalks ? 2.6 : 1)) * (s.themTalks ? 7 : 2), 655, 336);
        rot('sec', Math.floor(s.clock) * 6, 636, 104);

        const k = s.lock, grow = still ? 1 : 0.86 + 0.14 * back(clamp(k)), r = DOME.r * (k > 0 ? grow : 0.86);
        hit *= s.dt > 0 ? Math.pow(0.02, s.dt) : 1;
        for (const d of domes) d.style.opacity = clamp(k * 1.6).toFixed(3);
        for (const c of circles) c.setAttribute('r', r.toFixed(1));
        pulse.style.strokeWidth = (3.2 + hit * 12).toFixed(2);
        pulse.style.opacity = (hit * 0.32).toFixed(3);
        shine.setAttribute('transform', `translate(${DOME.x} ${DOME.y}) scale(${(r / DOME.r).toFixed(4)}) translate(${-DOME.x} ${-DOME.y})`);
        for (let i = marks.length - 1; i >= 0; i--) {
          const m = marks[i], u = (s.t - m.born) / 0.42;
          if (u < 0 || u >= 1) { m.el.remove(); marks.splice(i, 1); continue; }
          const e = 1 - (1 - u) * (1 - u);
          m.el.setAttribute('d', arc(m.a - 7 - e * 3, m.a + 7 + e * 3, DOME.r + 9 + e * 9) + arc(m.a - 3.5 - e * 2, m.a + 3.5 + e * 2, DOME.r + 17 + e * 16));
          m.el.style.opacity = (1 - u * u).toFixed(3);
        }
        words.update(s.t, s.dt);
      },
      destroy() { stage.innerHTML = ''; },
    };
  };
  // the final weights (Weighted B in the lab): bold outer outline, inner lines black at 45%, details at 30%
  window.DibsScenes.weighted = make({ edge: 2.2, inner: 1.3, io: 0.45, detail: 1.2, do: 0.3 });
})();
