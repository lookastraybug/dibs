"""Dibs icon directions as SVG. Each direction draws into a 1024 canvas, macOS icon body 824 at 100."""
import math

N_SQ = 5.0  # superellipse exponent, close to the macOS continuous-corner shape


def squircle(cx=512, cy=512, a=412, n=N_SQ, pts=64):
    P = []
    for i in range(pts):
        t = 2 * math.pi * i / pts
        c, s = math.cos(t), math.sin(t)
        P.append((cx + a * math.copysign(abs(c) ** (2 / n), c), cy + a * math.copysign(abs(s) ** (2 / n), s)))
    d = [f"M{P[0][0]:.1f},{P[0][1]:.1f}"]
    for i in range(pts):
        p0, p1, p2, p3 = P[i - 1], P[i], P[(i + 1) % pts], P[(i + 2) % pts]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d.append(f"C{c1[0]:.1f},{c1[1]:.1f} {c2[0]:.1f},{c2[1]:.1f} {p2[0]:.1f},{p2[1]:.1f}")
    return "".join(d) + "Z"


SQ = squircle()

LIGHT = dict(
    dark=False,
    bg0="#FFFFFF", bg1="#E9EAEF",
    outline="rgba(0,0,0,0.09)", rimTop="rgba(255,255,255,1)", rimBot="rgba(255,255,255,0)",
    pil0="#FFFFFF", pil1="#EFF0F3", hair="rgba(0,0,0,0.07)",
    grey0="#DEDFE4", grey1="#CBCCD2", grey2="#B9BAC1",
    ink0="#3A3A3E", ink1="#1D1D1F",
    floor0="#E4E5EA", floor1="#D6D7DD", fold="rgba(255,255,255,0.9)",
    blue0="#8CD2FC", blue1="#2B9CEB", glowOp=0.30, shOp=0.13,
    glassIn="rgba(255,255,255,0.85)", glassOut="rgba(196,228,251,0.55)", glassRim="rgba(255,255,255,1)", glassHair="rgba(40,70,100,0.14)",
    win0="#E3EEF8", win1="#CFE0F0",
)
DARK = dict(
    dark=True,
    bg0="#3C3C42", bg1="#1C1C20",
    outline="rgba(255,255,255,0.10)", rimTop="rgba(255,255,255,0.22)", rimBot="rgba(255,255,255,0)",
    pil0="#5A5A62", pil1="#45454C", hair="rgba(255,255,255,0.08)",
    grey0="#5E5F67", grey1="#4E4F56", grey2="#74757D",
    ink0="#F4F4F6", ink1="#D8D8DD",
    floor0="#2C2C31", floor1="#232327", fold="rgba(255,255,255,0.10)",
    blue0="#7FCBFB", blue1="#2394E5", glowOp=0.45, shOp=0.35,
    glassIn="rgba(255,255,255,0.16)", glassOut="rgba(140,200,245,0.14)", glassRim="rgba(255,255,255,0.45)", glassHair="rgba(255,255,255,0.10)",
    win0="#33465A", win1="#273646",
)


def common_defs(P, u):
    return f"""
<linearGradient id="{u}bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{P['bg0']}"/><stop offset="1" stop-color="{P['bg1']}"/></linearGradient>
<linearGradient id="{u}rim" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{P['rimTop']}"/><stop offset="0.5" stop-color="{P['rimBot']}"/></linearGradient>
<linearGradient id="{u}pil" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{P['pil0']}"/><stop offset="1" stop-color="{P['pil1']}"/></linearGradient>
<linearGradient id="{u}grey" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{P['grey0']}"/><stop offset="1" stop-color="{P['grey1']}"/></linearGradient>
<linearGradient id="{u}ink" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{P['ink0']}"/><stop offset="1" stop-color="{P['ink1']}"/></linearGradient>
<linearGradient id="{u}blue" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{P['blue0']}"/><stop offset="1" stop-color="{P['blue1']}"/></linearGradient>
<linearGradient id="{u}spec" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.75"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
<linearGradient id="{u}floor" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{P['floor0']}"/><stop offset="1" stop-color="{P['floor1']}"/></linearGradient>
<radialGradient id="{u}glass" cx="0.38" cy="0.32" r="0.75"><stop offset="0" stop-color="{P['glassIn']}"/><stop offset="1" stop-color="{P['glassOut']}"/></radialGradient>
<filter id="{u}icosh" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dx="0" dy="12" stdDeviation="14" flood-color="#000" flood-opacity="0.22"/></filter>
<filter id="{u}sh" x="-40%" y="-40%" width="180%" height="190%"><feDropShadow dx="0" dy="16" stdDeviation="18" flood-color="#000" flood-opacity="{P['shOp']}"/></filter>
<filter id="{u}shs" x="-40%" y="-40%" width="180%" height="190%"><feDropShadow dx="0" dy="8" stdDeviation="9" flood-color="#000" flood-opacity="{P['shOp']}"/></filter>
<filter id="{u}glow" x="-60%" y="-60%" width="220%" height="230%"><feDropShadow dx="0" dy="12" stdDeviation="18" flood-color="#2B9CEB" flood-opacity="{P['glowOp']}"/></filter>
<filter id="{u}blur6" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="6"/></filter>
<filter id="{u}blur14" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="14"/></filter>
<clipPath id="{u}clip"><path d="{SQ}"/></clipPath>
"""


def blue_dot(u, cx, cy, r):
    """A glossy blue dot with a soft glow and a top highlight."""
    return f"""<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}blue)" filter="url(#{u}glow)"/>
<ellipse cx="{cx}" cy="{cy - r * 0.45:.1f}" rx="{r * 0.62:.1f}" ry="{r * 0.36:.1f}" fill="url(#{u}spec)"/>"""


# ---------- directions ----------

def d_dot(P, u):
    return f"""
<circle cx="512" cy="512" r="252" fill="url(#{u}pil)" filter="url(#{u}sh)"/>
<circle cx="512" cy="512" r="251" fill="none" stroke="{P['hair']}" stroke-width="2"/>
{blue_dot(u, 512, 512, 104)}"""


def d_picked(P, u):
    s = []
    for gy in (302, 512, 722):
        for gx in (302, 512, 722):
            if (gx, gy) == (512, 512):
                continue
            s.append(f'<circle cx="{gx}" cy="{gy}" r="50" fill="url(#{u}grey)"/>')
    return "\n".join(s) + f"""
<circle cx="512" cy="512" r="122" fill="url(#{u}glass)" filter="url(#{u}shs)"/>
<circle cx="512" cy="512" r="122" fill="none" stroke="{P['glassRim']}" stroke-width="7"/>
<circle cx="512" cy="512" r="126" fill="none" stroke="{P['glassHair']}" stroke-width="2"/>
{blue_dot(u, 512, 512, 62)}"""


def d_bars(P, u):
    xs = [248, 380, 512, 644, 776]
    hs = [230, 390, 560, 390, 230]
    w = 86
    s = []
    for x, h in zip(xs, hs):
        y = 512 - h / 2
        if x == 512:
            s.append(f'<rect x="{x - w / 2}" y="{y}" width="{w}" height="{h}" rx="{w / 2}" fill="url(#{u}blue)" filter="url(#{u}glow)"/>')
            s.append(f'<rect x="{x - w / 2 + 14}" y="{y + 12}" width="{w - 28}" height="{h * 0.42:.0f}" rx="{(w - 28) / 2}" fill="url(#{u}spec)" opacity="0.8"/>')
        else:
            s.append(f'<rect x="{x - w / 2}" y="{y}" width="{w}" height="{h}" rx="{w / 2}" fill="url(#{u}grey)"/>')
    return "\n".join(s)


def d_overlap(P, u):
    return f"""
<circle cx="420" cy="452" r="210" fill="url(#{u}grey)"/>
<g filter="url(#{u}sh)"><circle cx="604" cy="572" r="210" fill="url(#{u}blue)" opacity="0.94"/></g>
<circle cx="604" cy="572" r="207" fill="none" stroke="#fff" stroke-opacity="0.55" stroke-width="5"/>
<ellipse cx="604" cy="462" rx="128" ry="70" fill="url(#{u}spec)" opacity="0.85"/>"""


def d_mono(P, u):
    return f"""
<g filter="url(#{u}shs)">
<circle cx="512" cy="600" r="162" fill="none" stroke="url(#{u}ink)" stroke-width="76"/>
<rect x="636" y="224" width="76" height="576" rx="38" fill="url(#{u}ink)"/>
</g>
{blue_dot(u, 512, 600, 80)}"""


def d_bubble(P, u):
    fy = 716
    cx, cy, r = 456, 540, 226
    return f"""
<circle cx="772" cy="{fy - 44}" r="44" fill="url(#{u}grey)"/>
<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}glass)"/>
{blue_dot(u, cx, cy + 34, 72)}
<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{P['glassRim']}" stroke-width="6"/>
<circle cx="{cx}" cy="{cy}" r="{r + 4}" fill="none" stroke="{P['glassHair']}" stroke-width="2"/>
<path d="M {cx - 186 * math.cos(math.radians(30)):.1f} {cy - 186 * math.sin(math.radians(30)):.1f} A 186 186 0 0 1 {cx - 186 * math.cos(math.radians(72)):.1f} {cy - 186 * math.sin(math.radians(72)):.1f}" fill="none" stroke="#fff" stroke-opacity="{0.55 if P['dark'] else 0.95}" stroke-width="22" stroke-linecap="round" filter="url(#{u}blur6)"/>
<rect x="0" y="{fy}" width="1024" height="{1024 - fy}" fill="url(#{u}floor)"/>
<line x1="0" y1="{fy + 1}" x2="1024" y2="{fy + 1}" stroke="{P['fold']}" stroke-width="3"/>
<ellipse cx="{cx}" cy="{fy + 14}" rx="220" ry="16" fill="#000" opacity="{0.10 if not P['dark'] else 0.3}" filter="url(#{u}blur14)"/>
<ellipse cx="772" cy="{fy + 8}" rx="48" ry="8" fill="#000" opacity="{0.10 if not P['dark'] else 0.3}" filter="url(#{u}blur6)"/>"""


def d_flag(P, u):
    dy = 18
    return f"""
<g transform="translate(0 {dy})">
<path d="M 337 520 A 175 175 0 0 0 687 520" fill="none" stroke="{P['grey2'] if not P['dark'] else P['grey2']}" stroke-width="30" stroke-linecap="round"/>
<line x1="512" y1="700" x2="512" y2="792" stroke="{P['grey2']}" stroke-width="30" stroke-linecap="round"/>
<line x1="432" y1="800" x2="592" y2="800" stroke="{P['grey2']}" stroke-width="30" stroke-linecap="round"/>
<line x1="512" y1="340" x2="512" y2="176" stroke="{P['ink0']}" stroke-width="14" stroke-linecap="round"/>
<g filter="url(#{u}glow)"><path d="M 519 178 Q 590 186 668 214 Q 590 244 519 254 Z" fill="url(#{u}blue)"/></g>
<path d="M 524 186 Q 580 192 632 210" fill="none" stroke="#fff" stroke-opacity="0.6" stroke-width="8" stroke-linecap="round"/>
<linearGradient id="{u}head" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{P['pil0'] if P['dark'] else '#F4F5F7'}"/><stop offset="1" stop-color="{P['pil1'] if P['dark'] else '#D9DAE0'}"/></linearGradient>
<rect x="417" y="330" width="190" height="300" rx="95" fill="url(#{u}head)" filter="url(#{u}sh)"/>
<rect x="418" y="331" width="188" height="298" rx="94" fill="none" stroke="{P['hair']}" stroke-width="2"/>
</g>"""


def d_key(P, u):
    skirt0 = "#E4E5EA" if not P['dark'] else "#3A3A40"
    skirt1 = "#CDCED4" if not P['dark'] else "#2A2A2F"
    return f"""
<linearGradient id="{u}skirt" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{skirt0}"/><stop offset="1" stop-color="{skirt1}"/></linearGradient>
<rect x="222" y="246" width="580" height="580" rx="128" fill="url(#{u}skirt)" filter="url(#{u}sh)"/>
<rect x="223" y="247" width="578" height="578" rx="127" fill="none" stroke="{P['hair']}" stroke-width="2"/>
<rect x="262" y="256" width="500" height="486" rx="104" fill="url(#{u}pil)"/>
<rect x="263" y="257" width="498" height="484" rx="103" fill="none" stroke="{P['hair']}" stroke-width="2"/>
<g filter="url(#{u}glow)">
<rect x="474" y="372" width="76" height="146" rx="38" fill="url(#{u}blue)"/>
<path d="M 424 466 A 88 88 0 0 0 600 466" fill="none" stroke="{P['blue1']}" stroke-width="24" stroke-linecap="round"/>
<line x1="512" y1="556" x2="512" y2="610" stroke="{P['blue1']}" stroke-width="24" stroke-linecap="round"/>
</g>"""


def d_diorama(P, u):
    fy = 716
    grey_person = P['grey2'] if not P['dark'] else "#7A7B83"
    counter0 = "#EEEFF2" if not P['dark'] else "#3A3A40"
    counter1 = "#DCDDE2" if not P['dark'] else "#303035"
    cx, r = 372, 212
    return f"""
<linearGradient id="{u}win" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{P['win0']}"/><stop offset="1" stop-color="{P['win1']}"/></linearGradient>
<linearGradient id="{u}counter" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{counter0}"/><stop offset="1" stop-color="{counter1}"/></linearGradient>
<g filter="url(#{u}shs)"><rect x="612" y="288" width="196" height="164" rx="20" fill="url(#{u}win)"/></g>
<line x1="710" y1="296" x2="710" y2="444" stroke="{P['pil0']}" stroke-width="10"/>
<line x1="620" y1="370" x2="800" y2="370" stroke="{P['pil0']}" stroke-width="10"/>
<g filter="url(#{u}shs)"><rect x="640" y="566" width="340" height="{fy - 566}" rx="8" fill="url(#{u}counter)"/></g>
<rect x="628" y="552" width="360" height="22" rx="8" fill="{P['grey0']}"/>
<g filter="url(#{u}shs)" fill="{grey_person}">
<circle cx="742" cy="566" r="36"/>
<path d="M 684 {fy} V 672 A 58 58 0 0 1 800 672 V {fy} Z"/>
</g>
<path d="M {cx - r} {fy} A {r} {r} 0 0 1 {cx + r} {fy} Z" fill="url(#{u}glass)"/>
<g filter="url(#{u}glow)" fill="url(#{u}blue)">
<circle cx="{cx}" cy="574" r="38"/>
<path d="M {cx - 62} {fy} V 684 A 62 62 0 0 1 {cx + 62} 684 V {fy} Z"/>
</g>
<path d="M {cx - r} {fy} A {r} {r} 0 0 1 {cx + r} {fy}" fill="none" stroke="{P['glassRim']}" stroke-width="6"/>
<path d="M {cx - r - 4} {fy} A {r + 4} {r + 4} 0 0 1 {cx + r + 4} {fy}" fill="none" stroke="{P['glassHair']}" stroke-width="2"/>
<path d="M {cx - 176 * math.cos(math.radians(28)):.1f} {fy - 176 * math.sin(math.radians(28)):.1f} A 176 176 0 0 1 {cx - 176 * math.cos(math.radians(70)):.1f} {fy - 176 * math.sin(math.radians(70)):.1f}" fill="none" stroke="#fff" stroke-opacity="{0.5 if P['dark'] else 0.95}" stroke-width="20" stroke-linecap="round" filter="url(#{u}blur6)"/>
<rect x="0" y="{fy}" width="1024" height="{1024 - fy}" fill="url(#{u}floor)"/>
<line x1="0" y1="{fy + 1}" x2="1024" y2="{fy + 1}" stroke="{P['fold']}" stroke-width="3"/>
<ellipse cx="{cx}" cy="{fy + 14}" rx="210" ry="16" fill="#000" opacity="{0.10 if not P['dark'] else 0.3}" filter="url(#{u}blur14)"/>
<ellipse cx="800" cy="{fy + 10}" rx="200" ry="12" fill="#000" opacity="{0.08 if not P['dark'] else 0.3}" filter="url(#{u}blur14)"/>"""


# ---------- menu bar glyphs (18 pt box, template = currentColor) ----------
# Each returns (idle, active). Active uses blue for the part that is "you".
BLUE = "#36ABF3"


def g_dot():
    idle = '<circle cx="9" cy="9" r="6.9" fill="none" stroke="currentColor" stroke-width="1.5"/><circle cx="9" cy="9" r="2.8" fill="currentColor"/>'
    act = f'<circle cx="9" cy="9" r="6.9" fill="none" stroke="currentColor" stroke-width="1.5"/><circle cx="9" cy="9" r="3.4" fill="{BLUE}"/>'
    return idle, act


def g_picked():
    base = '<circle cx="2.2" cy="9" r="1.5" fill="currentColor" opacity="0.5"/><circle cx="15.8" cy="9" r="1.5" fill="currentColor" opacity="0.5"/><circle cx="9" cy="9" r="4.6" fill="none" stroke="currentColor" stroke-width="1.4"/>'
    return base + '<circle cx="9" cy="9" r="2" fill="currentColor"/>', base + f'<circle cx="9" cy="9" r="2.4" fill="{BLUE}"/>'


def g_bars():
    xs = [2.6, 5.8, 9, 12.2, 15.4]
    hs = [5, 9, 13, 9, 5]
    def make(c):
        out = []
        for x, h in zip(xs, hs):
            fill, op = ("currentColor", 0.45) if x != 9 else (c, 1)
            out.append(f'<rect x="{x - 0.95}" y="{9 - h / 2}" width="1.9" height="{h}" rx="0.95" fill="{fill}" opacity="{op}"/>')
        return "".join(out)
    return make("currentColor"), make(BLUE)


def g_overlap():
    base = '<circle cx="7" cy="7.2" r="5" fill="none" stroke="currentColor" stroke-width="1.4"/>'
    return base + '<circle cx="11" cy="10.8" r="5" fill="currentColor"/>', base + f'<circle cx="11" cy="10.8" r="5" fill="{BLUE}"/>'


def g_mono():
    base = '<circle cx="8" cy="11" r="4.4" fill="none" stroke="currentColor" stroke-width="1.7"/><line x1="12.4" y1="2.6" x2="12.4" y2="15.4" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"/>'
    return base + '<circle cx="8" cy="11" r="1.6" fill="currentColor"/>', base + f'<circle cx="8" cy="11" r="2" fill="{BLUE}"/>'


def g_bubble():
    base = '<circle cx="7.6" cy="8.6" r="6" fill="none" stroke="currentColor" stroke-width="1.4"/><circle cx="16" cy="13.6" r="1.6" fill="currentColor" opacity="0.5"/>'
    return base + '<circle cx="7.6" cy="9.4" r="2.2" fill="currentColor"/>', base + f'<circle cx="7.6" cy="9.4" r="2.6" fill="{BLUE}"/>'


def g_flag():
    pole = '<line x1="4.2" y1="1.6" x2="4.2" y2="16.6" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/>'
    flag = lambda c: f'<path d="M5 2.2 C8 1.6 10.5 3.4 14.6 2.6 L14.6 9.4 C10.5 10.2 8 8.4 5 9 Z" fill="{c}"/>'
    return pole + flag("currentColor"), pole + flag(BLUE)


def g_key():
    box = '<rect x="1.8" y="2.6" width="14.4" height="12.8" rx="3.6" fill="none" stroke="currentColor" stroke-width="1.4"/>'
    return box + '<circle cx="9" cy="9" r="2.4" fill="currentColor"/>', box + f'<circle cx="9" cy="9" r="2.8" fill="{BLUE}"/>'


def g_diorama():
    dome = '<path d="M2.4 15 A6.6 6.6 0 0 1 15.6 15" fill="none" stroke="currentColor" stroke-width="1.4"/><line x1="0.8" y1="15.3" x2="17.2" y2="15.3" stroke="currentColor" stroke-width="1.4" stroke-linecap="round"/>'
    fig = lambda c: f'<circle cx="9" cy="9.6" r="1.9" fill="{c}"/><path d="M6.4 15 v-1 a2.6 2.6 0 0 1 5.2 0 V15 Z" fill="{c}"/>'
    return dome + fig("currentColor"), dome + fig(BLUE)


DIRECTIONS = [
    ("dot", "Dot", d_dot, g_dot),
    ("picked", "Picked", d_picked, g_picked),
    ("bars", "One bar", d_bars, g_bars),
    ("overlap", "Overlap", d_overlap, g_overlap),
    ("mono", "Letter d", d_mono, g_mono),
    ("bubble", "Bubble", d_bubble, g_bubble),
    ("flag", "Flag", d_flag, g_flag),
    ("key", "Key", d_key, g_key),
    ("diorama", "Diorama", d_diorama, g_diorama),
]


def icon_svg(fn, dark, u, size=None, shadow=True, label=None):
    P = DARK if dark else LIGHT
    content = fn(P, u)
    # Extra gradient defs written by a direction live inside its content; SVG allows that.
    sz = f' width="{size}" height="{size}"' if size else ""
    aria = f' role="img" aria-label="{label}"' if label else ' aria-hidden="true"'
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"{sz}{aria} style="display:block">
<defs>{common_defs(P, u)}</defs>
<path d="{SQ}" fill="url(#{u}bg)"{f' filter="url(#{u}icosh)"' if shadow else ''}/>
<g clip-path="url(#{u}clip)">{content}</g>
<path d="{SQ}" fill="none" stroke="url(#{u}rim)" stroke-width="5" clip-path="url(#{u}clip)"/>
<path d="{SQ}" fill="none" stroke="{P['outline']}" stroke-width="2"/>
</svg>"""


def glyph_svg(inner, size=18, color=None):
    style = f' style="display:block;color:{color}"' if color else ' style="display:block"'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 18 18" width="{size}" height="{size}" aria-hidden="true"{style}>{inner}</svg>'
