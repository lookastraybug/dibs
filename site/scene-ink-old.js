// Dibs scene: Ink line as it was before the refinement (wobbling lines), kept only to compare in the lab.
(() => {
  const clamp = (v) => Math.min(1, Math.max(0, v));
  const back = (v) => { const c = 1.6, u = v - 1; return 1 + (c + 1) * u * u * u + c * u * u; };
  const GROUND = 540, BUBBLE = { x: 330, y: 394, r: 238 };

  // limbs are thick round lines: every outline first, then every fill, so joints read as one piece
  const limbs = (cls, parts) =>
    `<g class="limb ${cls}">` +
    parts.map(([d, w, j]) => `<path class="o" d="${d}" stroke-width="${w + 5.2}"${j ? ` data-j="${j}"` : ''}/>`).join('') +
    parts.map(([d, w, j]) => `<path class="f" d="${d}" stroke-width="${w}"${j ? ` data-j="${j}"` : ''}/>`).join('') + '</g>';

  const FAR = `
    <g class="far">
      <!-- window -->
      <rect class="pt frm" x="84" y="132" width="156" height="190" rx="7"/>
      <rect class="night" x="95" y="143" width="62" height="79" rx="2"/><rect class="night" x="167" y="143" width="62" height="79" rx="2"/>
      <rect class="night" x="95" y="232" width="62" height="79" rx="2"/><rect class="night" x="167" y="232" width="62" height="79" rx="2"/>
      <circle class="moon" cx="197" cy="178" r="15"/><circle class="moon" cx="118" cy="166" r="1.8"/><circle class="moon" cx="139" cy="196" r="1.4"/><circle class="moon" cx="112" cy="262" r="1.5"/><circle class="moon" cx="204" cy="268" r="1.8"/><circle class="moon" cx="184" cy="290" r="1.3"/>
      <rect class="pt frm" x="74" y="320" width="176" height="10" rx="4"/>
      <!-- lamp -->
      <ellipse class="glow" cx="474" cy="300" rx="230" ry="210"/>
      <path class="ln" d="M474 -6V140"/>
      <path class="pt lamp" d="M444 178L457 142Q474 133 491 142L504 178Z"/>
      <path class="ln ink-only ray" d="M452 194l-7 15M474 196v17M496 194l7 15"/>
      <!-- clock -->
      <circle class="pt clk" cx="604" cy="118" r="25"/><circle class="hole" cx="604" cy="118" r="19"/>
      <path class="hand" d="M604 118V105"/><path class="hand" d="M604 118L613 123"/><path class="hand sec" data-j="sec" d="M604 122V102"/>
      <!-- shelf -->
      <rect class="pt shelf" x="772" y="238" width="188" height="9" rx="4"/>
      <path class="ln" d="M792 247v16M940 247v16"/>
      <rect class="pt j1" x="786" y="200" width="27" height="38" rx="6"/><rect class="pt j1d" x="790" y="192" width="19" height="9" rx="3"/>
      <path class="pt j2" d="M829 238V214Q829 206 834 202V190H844V202Q849 206 849 214V238Z"/>
      <path class="pt j3" d="M862 222H902Q902 238 882 238Q862 238 862 222Z"/>
      <path class="pt j4" d="M918 216H946L942 238H922Z"/>
      <path class="pt leaf" d="M932 216C928 200 918 194 912 192C912 204 920 214 932 216Z"/><path class="pt leaf" d="M932 216C934 198 944 190 952 188C952 202 944 212 932 216Z"/><path class="pt leaf" d="M932 216C930 202 932 190 934 182C940 192 938 206 932 216Z"/>
    </g>`;

  const NEAR = `
    <g class="near">
      <g class="ink-only gsh"><ellipse cx="250" cy="542" rx="80" ry="7"/><ellipse cx="450" cy="542" rx="140" ry="7"/><ellipse cx="880" cy="542" rx="104" ry="7"/></g>
      <rect class="floor" x="36" y="${GROUND}" width="940" height="26" rx="13"/>
      <path class="ln ground" d="M56 ${GROUND}H958"/>

      <!-- stove -->
      <rect class="pt stv" x="790" y="402" width="180" height="${GROUND - 402}"/>
      <rect class="pt stvtop" x="782" y="392" width="196" height="13" rx="4"/>
      <rect class="hole oven" x="806" y="424" width="86" height="96" rx="8"/><rect class="night ovenwin" x="817" y="446" width="64" height="62" rx="5"/>
      <path class="cut" d="M818 435H880"/>
      <rect class="hole" x="904" y="424" width="54" height="42" rx="6"/><rect class="hole" x="904" y="476" width="54" height="44" rx="6"/>
      <path class="cut" d="M922 437h18M922 489h18"/>
      <path class="ln vapor" d="M846 340c-8-10 8-18 0-30s8-18 0-28"/><path class="ln vapor s2" d="M868 336c-8-10 8-18 0-30s8-18 0-26"/>
      <rect class="pt knob" x="816" y="370" width="12" height="8" rx="3"/><rect class="pt knob" x="886" y="370" width="12" height="8" rx="3"/>
      <rect class="pt tone pot" x="826" y="362" width="62" height="31" rx="7"/>
      <path class="pt tone pot lid" d="M823 363Q857 345 891 363Z"/><circle class="pt knob" cx="857" cy="349" r="4.5"/>

      <!-- chair -->
      ${limbs('wood', [['M211 452L202 322', 9], ['M206 461L200 ${GROUND}'.replace('${GROUND}', GROUND), 8], ['M280 461L285 ' + GROUND, 8]])}
      <rect class="pt seat" x="194" y="449" width="96" height="12" rx="6"/>

      <!-- you -->
      <g id="you">
        <path class="rod" d="M377 384L371 ${GROUND + 8}"/>
        ${limbs('leg legy', [['M246 436L330 436L312 518', 26]])}
        <path class="shoe" d="M298 520h24q22 3 26 ${GROUND - 520}h-50z"/>
        <path class="pt blue" d="M231 448C225 410 230 356 244 330Q264 317 287 329C299 360 297 410 291 448Z"/>
        <rect class="pt skin sy" x="259" y="304" width="19" height="30" rx="6"/>
        <g data-j="youHead">
          <ellipse class="pt skin sy" cx="304" cy="289" rx="6.5" ry="5.5"/>
          <circle class="pt skin sy" cx="274" cy="284" r="31"/>
          <path class="hair hy" d="M243 290C236 262 250 242 276 242C296 242 308 254 308 270C296 260 280 262 271 274C265 284 262 296 252 298C247 298 244 295 243 290Z"/>
        </g>
        ${limbs('blue', [['M266 346L296 390', 22], ['M296 390L378 383', 20, 'youFore']])}
        <ellipse class="pt skin sy" data-j="youFore" cx="386" cy="382" rx="11" ry="8.5"/>
      </g>

      <!-- table, laptop, mug -->
      <rect class="pt tbl2" x="345" y="404" width="11" height="${GROUND - 404}"/><rect class="pt tbl2" x="544" y="404" width="11" height="${GROUND - 404}"/>
      <rect class="pt tbl2" x="338" y="402" width="224" height="13"/>
      <rect class="pt tbl" x="298" y="392" width="304" height="13" rx="5"/>
      <rect class="pt tone mac" x="384" y="385" width="76" height="8" rx="3.5"/>
      <g transform="rotate(20 459 390)"><rect class="pt tone mac" x="455" y="312" width="7" height="80" rx="3.5"/><rect class="lcd" x="452" y="320" width="3.2" height="62" rx="1.6"/></g>
      <path class="ln thin" d="M542 380q10 2 0 11"/><rect class="pt mug" x="524" y="374" width="19" height="19" rx="4"/>

      <!-- the other person -->
      <g id="them">
        <path class="rod" data-j="rod" d="M624 297L608 ${GROUND + 8}"/>
        ${limbs('sleeve', [['M716 284L730 338L718 388', 20]])}
        <circle class="pt skin st" cx="717" cy="394" r="9.5"/>
        ${limbs('leg dark', [['M711 392L713 518', 25], ['M688 392L684 518', 25]])}
        <path class="shoe" d="M727 520h-26q-20 3 -24 ${GROUND - 520}h50z"/><path class="shoe" d="M698 520h-26q-20 3 -24 ${GROUND - 520}h50z"/>
        <path class="pt shirt" d="M669 268Q696 254 725 268C735 300 735 352 729 404H667C661 352 661 300 669 268Z"/>
        <path class="pt tone apron" d="M666 302H703L709 462Q709 472 699 472H668Q658 472 659 462Z"/>
        <path class="cut" d="M684 302L690 266"/>
        <path class="pt knot apron" d="M729 338c12-10 16 4 4 8c12 0 10 14-4 6z"/>
        <rect class="pt skin st" x="686" y="236" width="19" height="30" rx="6"/>
        <g data-j="themHead">
          <ellipse class="pt skin st" cx="666" cy="219" rx="6.5" ry="5.5"/>
          <circle class="pt skin st" cx="696" cy="214" r="31"/>
          <path class="hair ht" d="M728 214C732 190 716 172 692 173C674 174 663 186 663 200C672 192 686 190 698 196C708 201 712 212 716 222C722 224 727 220 728 214Z"/>
        </g>
        ${limbs('sleeve', [['M686 286L655 336', 21], ['M655 336L628 301', 19, 'themFore']])}
        <g data-j="themFore">
          ${limbs('spoon', [['M631 306L601 250', 4.5]])}
          <ellipse class="pt spoonbowl" cx="596" cy="238" rx="10" ry="14.5" transform="rotate(-27 596 238)"/>
          <circle class="pt skin st" cx="625" cy="298" r="10.5"/>
        </g>
        <g class="rivets"><circle cx="686" cy="286" r="2.6"/><circle cx="655" cy="336" r="2.6" /><circle cx="700" cy="396" r="2.6"/></g>
      </g>
      <g class="rivets"><circle cx="266" cy="346" r="2.6"/><circle cx="296" cy="390" r="2.6"/><circle cx="248" cy="436" r="2.6"/><circle cx="330" cy="436" r="2.6"/></g>
    </g>`;

  const make = (skin) => (stage, opt) => {
    const H0 = 584;
    stage.innerHTML = `
      <div class="flat sk sk-${skin}" style="height:${H0}px">
        <div class="backdrop"></div>
        <svg viewBox="0 0 1000 ${H0}" width="1000" height="${H0}" aria-hidden="true">
          <defs>
            <radialGradient id="fl-glow"><stop offset="0" stop-color="#fffbe9" stop-opacity="0.95"/><stop offset="0.45" stop-color="#fff3d0" stop-opacity="0.5"/><stop offset="1" stop-color="#fff3d0" stop-opacity="0"/></radialGradient>
            <filter id="fl-wob" x="-2%" y="-2%" width="104%" height="104%"><feTurbulence type="fractalNoise" baseFrequency="0.011" numOctaves="1" seed="4" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="5" xChannelSelector="R" yChannelSelector="G"/></filter>
          </defs>
          <g class="art">${FAR}</g>
        </svg>
        <div class="gelclip" style="height:${GROUND}px"><div class="gel under"></div></div>
        <svg viewBox="0 0 1000 ${H0}" width="1000" height="${H0}" aria-hidden="true"><g class="art">${NEAR}</g></svg>
        <div class="gelclip" style="height:${GROUND}px"><div class="gel over"><b></b><u></u></div></div>
        <div class="chips"></div>
        <div class="grain"></div>
      </div>`;
    const root = stage.firstElementChild;
    const J = {};
    root.querySelectorAll('[data-j]').forEach((n) => (J[n.dataset.j] = J[n.dataset.j] || []).push(n));
    const rot = (name, a, cx, cy) => (J[name] || []).forEach((n) => n.setAttribute('transform', `rotate(${a.toFixed(2)} ${cx} ${cy})`));
    const them = root.querySelector('#them'), gels = [...root.querySelectorAll('.gel')], turb = root.querySelector('feTurbulence'), disp = root.querySelector('feDisplacementMap'), arts = [...root.querySelectorAll('.art')];
    for (const g of gels) { g.style.left = BUBBLE.x - BUBBLE.r + 'px'; g.style.top = BUBBLE.y - BUBBLE.r + 'px'; g.style.width = g.style.height = BUBBLE.r * 2 + 'px'; }
    let themX = 0, hit = 0, phase = 0, boil = 0, wob = -1;
    const words = window.DibsWords2D(root.querySelector('.chips'), {
      mouth: (who) => (who === 'you' ? [312, 300] : [660 + themX, 232]),
      target: () => [452, 352],
      arc: { you: 64, them: 104 },
      bubble: BUBBLE, bubbleFloor: GROUND, floor: GROUND, walls: [40, 962],
      surfaces: [[298, 602, 392], [782, 978, 392]],
      bounce: { keep: 0.34, push: 170, lift: 90 },
      onHit(x, y, power) { hit = Math.max(hit, power); },
    });

    return {
      layout(box) { window.DibsFit(stage, box, 1000, H0, box.narrow ? [96, 858] : [56, 990], undefined, true, 0.74); },
      say(ev) { words.say(ev); },
      clear() { words.clear(); },
      update(s) {
        phase += s.dt;
        const still = opt.reduce, tin = s.themIn;
        themX = (1 - tin) * 470;
        them.style.visibility = tin > 0.001 ? 'visible' : 'hidden';
        const walk = tin > 0 && tin < 1 ? Math.abs(Math.sin(tin * Math.PI * 4)) * 7 : 0;
        them.setAttribute('transform', `translate(${themX.toFixed(1)} ${(-walk).toFixed(1)}) rotate(${(tin < 1 ? (1 - tin) * 3 : 0).toFixed(2)} 700 ${GROUND})`);
        rot('youHead', still ? 0 : Math.sin(phase * 0.9) * 0.9 + (s.youTalks ? Math.sin(phase * 9.5) * 2.4 : 0), 268, 318);
        rot('youFore', still ? 0 : Math.sin(phase * 1.7) * 1.2, 296, 390);
        rot('themHead', still ? 0 : Math.sin(phase * 0.8 + 1) * 0.9 + (s.themTalks ? Math.sin(phase * 8.3) * 2.8 : 0), 696, 248);
        const fore = still ? 0 : -4 + Math.sin(phase * (s.themTalks ? 3.4 : 1.2)) * (s.themTalks ? 9 : 3);
        rot('themFore', fore, 655, 336);
        if (J.rod) { // the rod follows the hand
          const a = (fore * Math.PI) / 180, dx = 624 - 655, dy = 297 - 336;
          J.rod[0].setAttribute('d', `M${(655 + dx * Math.cos(a) - dy * Math.sin(a)).toFixed(1)} ${(336 + dx * Math.sin(a) + dy * Math.cos(a)).toFixed(1)}L608 ${GROUND + 8}`);
        }
        rot('sec', Math.floor(s.clock) * 6, 604, 118);
        // the lab's Wobble slider: 100 is this scene as it first was
        const amt = Math.min(1, Math.max(0, (+document.body.dataset.wobble || 0) / 100));
        if (amt !== wob) { wob = amt; arts.forEach((a) => { a.style.filter = amt > 0 ? '' : 'none'; }); disp.setAttribute('scale', (5 * amt).toFixed(2)); }
        if (amt > 0 && !still && s.dt > 0 && (boil += s.dt) > 0.17) { boil = 0; turb.setAttribute('seed', String(2 + Math.floor(phase * 6) % 3)); }
        const k = s.lock, grow = still ? 1 : 0.8 + 0.2 * back(clamp(k));
        hit *= s.dt > 0 ? Math.pow(0.02, s.dt) : 1;
        for (const g of gels) { g.style.opacity = clamp(k * 1.5).toFixed(3); g.style.transform = `scale(${(k > 0 ? grow : 0.8).toFixed(4)})`; g.style.setProperty('--hit', hit.toFixed(3)); }
        words.update(s.t, s.dt);
      },
      destroy() { stage.innerHTML = ''; },
    };
  };

  window.DibsScenes.inkold = make('ink');
})();
