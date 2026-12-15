// Dibs scene: Sticker. The same kitchen, people and story as Ink line, in a flat sticker style: loud flat colours,
// dark stick limbs with coloured boots, small happy faces, cream discs and sparkles behind. Only the dome is glass.
(() => {
  const clamp = (v) => Math.min(1, Math.max(0, v));
  const back = (v) => { const c = 1.6, u = v - 1; return 1 + (c + 1) * u * u * u + c * u * u; };
  const W0 = 1000, H0 = 584, GROUND = 540, DOME = { x: 330, y: 394, r: 238 };

  // limbs are thick round lines: every outline first, then every fill, so a bent arm reads as one piece
  const limbs = (cls, parts) =>
    `<g class="limb ${cls}">` +
    parts.map(([d, w, j]) => `<path class="o" d="${d}" stroke-width="${w + 5.2}"${j ? ` data-j="${j}"` : ''}/>`).join('') +
    parts.map(([d, w, j]) => `<path class="f" d="${d}" stroke-width="${w}"${j ? ` data-j="${j}"` : ''}/>`).join('') + '</g>';
  // a point on the dome, a degrees clockwise from the top, at radius r
  const on = (a, r) => { const k = (a * Math.PI) / 180; return `${(DOME.x + Math.sin(k) * r).toFixed(1)} ${(DOME.y - Math.cos(k) * r).toFixed(1)}`; };
  const arc = (a0, a1, r) => `M${on(a0, r)}A${r} ${r} 0 0 1 ${on(a1, r)}`;

  const FAR = `
    <g class="far">
      <g class="discs"><circle cx="162" cy="226" r="126"/><circle cx="636" cy="110" r="62"/><circle cx="700" cy="330" r="150"/><circle cx="884" cy="286" r="118"/></g>
      <g class="spark">
        <path d="M560 96q4 16 18 20q-14 4 -18 20q-4 -16 -18 -20q14 -4 18 -20z"/><path d="M300 120q3 12 14 15q-11 3 -14 15q-3 -12 -14 -15q11 -3 14 -15z"/>
        <path d="M985 150q4 16 18 20q-14 4 -18 20q-4 -16 -18 -20q14 -4 18 -20z"/><path d="M40 430q3 12 14 15q-11 3 -14 15q-3 -12 -14 -15q11 -3 14 -15z"/>
      </g>
      <g class="star"><path d="M770 70l5 11 12 1-9 8 3 12-11-7-11 7 3-12-9-8 12-1z"/><path d="M380 230l4 9 10 1-8 7 3 10-9-6-9 6 3-10-8-7 10-1z"/></g>
      <g class="dots"><circle class="o1" cx="530" cy="190" r="7"/><circle class="o2" cx="60" cy="120" r="9"/><circle class="o3" cx="990" cy="330" r="7"/><circle class="o4" cx="420" cy="40" r="6"/></g>
      <g class="p-win"><!-- window, night outside -->
      <rect class="c frame" x="84" y="132" width="156" height="190" rx="8"/>
      <rect class="k" x="96" y="144" width="60" height="77" rx="2.5"/><rect class="k" x="168" y="144" width="60" height="77" rx="2.5"/>
      <rect class="k" x="96" y="233" width="60" height="77" rx="2.5"/><rect class="k" x="168" y="233" width="60" height="77" rx="2.5"/>
      <path class="w" d="M205 165a15 15 0 1 0 10 25a12.5 12.5 0 0 1 -10 -25z"/>
      <path class="tw" d="M118 162v9M113.500 166.500h9M138 286v7M134.500 289.500h7"/>
      <circle class="w" cx="140" cy="196" r="1.6"/><circle class="w" cx="112" cy="258" r="1.6"/><circle class="w" cx="206" cy="270" r="1.8"/><circle class="w" cx="184" cy="292" r="1.4"/><circle class="w" cx="186" cy="208" r="1.3"/>
      <path class="glint" clip-path="url(#st-g4)" d="M60 260L200 120L240 150L100 290Z"/>
      <rect class="c sill" x="74" y="320" width="176" height="11" rx="5"/>
      </g><g class="p-clock"><!-- clock -->
      <circle class="c" cx="636" cy="104" r="26"/>
      <path class="d" d="M636 84v5M636 119v5M616 104h5M651 104h5"/>
      <path class="l" d="M636 104V92M636 104L646 109"/>
      <path class="sec" data-j="sec" d="M636 109V86"/>
      <circle class="dot" cx="636" cy="104" r="2.4"/>
      <path class="glint" clip-path="url(#st-g1)" d="M600 112L640 72L652 82L612 122Z"/>
      </g><g class="p-lamp"><!-- lamp -->
      <path class="l" d="M474 -6V140"/>
      <path class="c shade" d="M444 178L457 142Q474 133 491 142L504 178Z"/>
      <path class="glint" clip-path="url(#st-g2)" d="M440 170L480 130L494 140L454 180Z"/>
      <path class="l rays" d="M452 194l-7 15M474 196v17M496 194l7 15"/>
      </g><g class="p-shelf"><!-- shelf -->
      <rect class="c board" x="772" y="238" width="188" height="9" rx="4.500"/>
      <path class="l" d="M792 247v14M940 247v14"/>
      <rect class="c" x="786" y="202" width="27" height="36" rx="6"/><rect class="c" x="790" y="193" width="19" height="9" rx="3"/><path class="d" d="M792 214h15M792 221h9"/>
      <path class="c" d="M829 238V214Q829 206 834 202V190H844V202Q849 206 849 214V238Z"/><path class="d" d="M829 218h20M829 229h20"/>
      <path class="c bowl" d="M862 221H904Q904 238 883 238Q862 238 862 221Z"/>
      <path class="c leaf" d="M932 216C928 200 918 194 912 191C911 204 920 214 932 216Z"/><path class="c leaf" d="M932 216C934 198 944 190 953 187C953 202 944 212 932 216Z"/><path class="c leaf" d="M932 216C929 202 931 189 934 180C940 191 938 206 932 216Z"/>
      <path class="c pot2" d="M917 216H947L943 238H921Z"/>
    </g></g>`;

  const NEAR = `
    <g class="near">
      <path class="l floorline" d="M44 ${GROUND}H966"/>
      <ellipse class="shadow" cx="880" cy="${GROUND}" rx="104" ry="9"/>
      <ellipse class="shadow" cx="450" cy="${GROUND}" rx="190" ry="10"/>
      <ellipse class="shadow" cx="700" cy="${GROUND}" rx="58" ry="7"/>

      <g class="p-stove"><!-- stove -->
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
<path class="glint" clip-path="url(#st-g3)" d="M836 400L866 360L880 366L850 406Z"/>
            <path class="c tn" d="M823 363Q857 345 891 363Z"/><circle class="c" cx="857" cy="349" r="4.500"/>

      </g><g class="p-chair"><!-- chair -->
      ${limbs('wood', [['M211 452Q204 388 203 322', 9], ['M206 461L200 ' + GROUND, 8], ['M280 461L285 ' + GROUND, 8]])}
      <rect class="c seat" x="194" y="449" width="96" height="12" rx="6"/>

      </g><!-- you -->
      <g id="you">
        ${limbs('leg', [['M246 436L330 436L312 518', 15]])}
        <path class="boot b1" d="M313 514L315 528L336 528"/>
        <path class="c b top" d="M231 448C225 410 230 356 244 330Q264 317 287 329C299 360 297 410 291 448Z"/>
        <rect class="c skin" x="259" y="304" width="19" height="30" rx="6"/>
        <g data-j="youHead">
          <circle class="c skin" cx="274" cy="284" r="31"/>
          <path class="face" d="M285 283q6 -7 12 0M287 296q6 5 12 0"/><circle class="cheek" cx="300" cy="291" r="5"/>
          <path class="k" d="M243 291C236 262 250 241 276 241C297 241 309 254 309 271C297 260 281 262 272 274C266 284 263 297 252 299C247 299 244 296 243 291Z"/>
        </g>
        ${limbs('blue', [['M266 346L296 390', 13], ['M296 390L378 383', 12, 'youFore']])}
        <circle class="hand" data-j="youFore" cx="380" cy="383" r="7.5"/>
      </g>

      <g class="p-table"><!-- table, laptop, mug -->
      <rect class="c leg" x="345" y="404" width="11" height="${GROUND - 404}"/><rect class="c leg" x="544" y="404" width="11" height="${GROUND - 404}"/>
      <rect class="c apron2" x="338" y="402" width="224" height="13"/>
      <rect class="c top2" x="298" y="392" width="304" height="13" rx="5"/>
      <g class="p-laptop"><rect class="c tn" x="384" y="385" width="76" height="8" rx="3.500"/>
      <g transform="rotate(20 459 390)"><rect class="c tn" x="455" y="312" width="7" height="80" rx="3.500"/><rect class="lcd" x="451.800" y="320" width="3.200" height="62" rx="1.600"/></g>
      </g><g class="p-mug"><path class="d" d="M542 379q11 2.500 0 12"/><rect class="c" x="524" y="374" width="19" height="19" rx="4"/></g></g>

      <!-- the other person -->
      <g id="them">
        ${limbs('sleeve', [['M716 288L745 336L722 372', 12]])}
        <g data-j="themLegB">${limbs('leg dark', [['M711 392L713 518', 15]])}<path class="boot b2" d="M713 514L712 528L691 528"/></g>
        <g data-j="themLegA">${limbs('leg dark', [['M688 392L684 518', 15]])}<path class="boot b2" d="M684 514L683 528L662 528"/></g>
        <path class="c shirt" d="M669 268Q696 254 725 268C735 300 735 352 729 404H667C661 352 661 300 669 268Z"/>
        <path class="d" d="M706 334H731"/>
        <path class="c tn apron" d="M666 302H703L709 462Q709 472 699 472H668Q658 472 659 462Z"/>
        <path class="d" d="M684 302L690 265"/>
        <path class="d" d="M671 392h26v20q0 6 -6 6h-14q-6 0 -6 -6z"/>
        <rect class="c skin2" x="686" y="236" width="19" height="30" rx="6"/>
        <g data-j="themHead">
          <circle class="c skin2" cx="696" cy="214" r="31"/>
          <path class="face" d="M673 213q6 -7 12 0M671 226q6 5 12 0"/><circle class="cheek" cx="668" cy="221" r="5"/>
          <path class="k" d="M728 215C732 190 716 171 692 172C674 173 662 186 662 201C672 192 686 190 698 196C708 201 712 212 716 223C722 225 727 221 728 215Z"/>
        </g>
        ${limbs('sleeve', [['M686 286L655 336', 12], ['M655 336L628 301', 12, 'themFore']])}
        <g data-j="themFore">
          ${limbs('spoon', [['M631 306L601 250', 6]])}
          <ellipse class="c spoon" cx="596" cy="238" rx="10" ry="14.500" transform="rotate(-27 596 238)"/>
          <circle class="hand" cx="628" cy="301" r="7"/>
        </g>
      </g>
    </g>`;

  window.DibsScenes.sticker = (stage, opt) => {
    stage.innerHTML = `
      <div class="sticker" style="height:${H0}px">
        <svg viewBox="0 0 ${W0} ${H0}" width="${W0}" height="${H0}" aria-hidden="true">
          <defs>
            <clipPath id="st-g1"><circle cx="636" cy="104" r="26"/></clipPath><clipPath id="st-g2"><path d="M444 178L457 142Q474 133 491 142L504 178Z"/></clipPath><clipPath id="st-g3"><rect x="826" y="362" width="62" height="31" rx="7"/></clipPath><clipPath id="st-g4"><rect x="84" y="132" width="156" height="190" rx="8"/></clipPath>
            <clipPath id="st-above"><rect x="-200" y="-400" width="${W0 + 400}" height="${GROUND + 400}"/></clipPath>
            <filter id="st-wob" x="-3%" y="-6%" width="106%" height="112%"><feTurbulence type="fractalNoise" baseFrequency="0.011" numOctaves="1" seed="4" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="2.5" xChannelSelector="R" yChannelSelector="G"/></filter>
            <radialGradient id="st-wash"><stop offset="0" stop-color="#9fd8ff" stop-opacity="0.06"/><stop offset="0.72" stop-color="#5bbcf7" stop-opacity="0.12"/><stop offset="1" stop-color="#36abf3" stop-opacity="0.34"/></radialGradient>
            <linearGradient id="st-wall" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f3eee7"/><stop offset="1" stop-color="#ebe4da"/></linearGradient>
            <filter id="st-grain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" seed="3" stitchTiles="stitch"/><feColorMatrix values="0 0 0 0 0.3  0 0 0 0 0.25  0 0 0 0 0.2  0 0 0 0.09 0"/><feComposite in2="SourceGraphic" operator="in"/></filter>
            <filter id="st-lift" x="-10%" y="-10%" width="120%" height="130%"><feDropShadow dx="0" dy="6" stdDeviation="7" flood-color="#5a4632" flood-opacity="0.12"/></filter>
          </defs>
          <g class="art">
          <rect class="wall" x="40" y="-60" width="924" height="${GROUND + 60}" rx="0"/>
          <g class="dome" clip-path="url(#st-above)"><circle class="wash" cx="${DOME.x}" cy="${DOME.y}" r="${DOME.r}"/></g>
          ${FAR}${NEAR}
          <g class="dome" clip-path="url(#st-above)">
            <circle class="pulse" cx="${DOME.x}" cy="${DOME.y}" r="${DOME.r}"/>
            <circle class="ring" cx="${DOME.x}" cy="${DOME.y}" r="${DOME.r}"/>
            <path class="shine" d="${arc(14, 34, DOME.r - 15)}${arc(40, 44, DOME.r - 15)}"/>
            <g class="fx"></g>
          </g>
          <rect class="grain" x="40" y="-60" width="924" height="${GROUND + 60}" filter="url(#st-grain)"/>
          </g>
        </svg>
        <div class="chips"></div>
      </div>`;
    const root = stage.firstElementChild;
    const J = {};
    root.querySelectorAll('[data-j]').forEach((n) => (J[n.dataset.j] = J[n.dataset.j] || []).push(n));
    const rot = (name, a, cx, cy) => (J[name] || []).forEach((n) => n.setAttribute('transform', `rotate(${a.toFixed(2)} ${cx} ${cy})`));
    const them = root.querySelector('#them'), domes = [...root.querySelectorAll('.dome')];
    const circles = [...root.querySelectorAll('.dome circle')], pulse = root.querySelector('.pulse'), shine = root.querySelector('.shine'), fx = root.querySelector('.fx'), art = root.querySelector('.art'), turb = root.querySelector('feTurbulence'), disp = root.querySelector('feDisplacementMap');
    let themX = 0, hit = 0, phase = 0, now = 0, wob = -1, boil = 0;
    const marks = []; // where a word hit the dome: two short lines that spread and fade
    const words = window.DibsWords2D(root.querySelector('.chips'), {
      mouth: (who) => (who === 'you' ? [312, 300] : [660 + themX, 232]),
      target: () => [452, 352],
      arc: { you: 64, them: 104 },
      bubble: DOME, bubbleFloor: GROUND, floor: GROUND, walls: [40, 962],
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
      layout(box) { window.DibsFit(stage, box, W0, H0, box.narrow ? [96, 858] : [56, 990], undefined, true, 0.74); },
      say(ev) { words.say(ev); },
      clear() { words.clear(); clearMarks(); hit = 0; },
      update(s) {
        phase += s.dt; now = s.t;
        const still = opt.reduce, tin = s.themIn;
        // Wobble (a lab slider, 0 to 100): the line bends and is redrawn a few times a second. 100 is the first version.
        const amt = 0; // clean shapes: no wobble in this style
        if (amt !== wob) { wob = amt; art.style.filter = amt > 0 ? 'url(#ink-wob)' : ''; disp.setAttribute('scale', (5 * amt).toFixed(2)); }
        if (amt > 0 && !still && s.dt > 0 && (boil += s.dt) > 0.17) { boil = 0; turb.setAttribute('seed', String(2 + Math.floor(phase * 6) % 3)); }
        themX = (1 - tin) * 470;
        them.style.visibility = tin > 0.001 ? 'visible' : 'hidden';
        // the cook walks in: legs swing from the hip, the body dips when they are apart, and it all settles on arrival
        const settle = Math.min(1, (1 - tin) * 5), swing = tin > 0 && tin < 1 ? Math.sin(tin * Math.PI * 4) * settle : 0;
        them.setAttribute('transform', `translate(${themX.toFixed(1)} ${(Math.abs(swing) * 4.6).toFixed(1)})`);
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
})();
