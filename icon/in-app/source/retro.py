"""Dibs icon directions in late 2000s and early 2010s styles. Original artwork, era-inspired."""
import math
from gen import SQ, BLUE


def star(cx, cy, n, ro, ri, rot=-90):
    pts = []
    for i in range(2 * n):
        r = ro if i % 2 == 0 else ri
        a = math.radians(rot + i * 180 / n)
        pts.append(f"{cx + r * math.cos(a):.1f},{cy + r * math.sin(a):.1f}")
    return "M" + " L".join(pts) + " Z"


def sparkle(cx, cy, s):
    k = s * 0.22
    return f"M{cx},{cy - s} L{cx + k},{cy - k} L{cx + s},{cy} L{cx + k},{cy + k} L{cx},{cy + s} L{cx - k},{cy + k} L{cx - s},{cy} L{cx - k},{cy - k} Z"


def r_aqua(u):
    return f"""
<pattern id="{u}pin" width="8" height="8" patternUnits="userSpaceOnUse"><rect width="8" height="4" fill="#FFFFFF"/><rect y="4" width="8" height="4" fill="#ECEEF2"/></pattern>
<linearGradient id="{u}wash" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.55"/><stop offset="0.5" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#B9C7D8" stop-opacity="0.35"/></linearGradient>
<linearGradient id="{u}gel" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0B4DB4"/><stop offset="0.5" stop-color="#2D86EA"/><stop offset="1" stop-color="#A6E2FF"/></linearGradient>
<radialGradient id="{u}caustic" cx="0.5" cy="0.98" r="0.62"><stop offset="0" stop-color="#E4FAFF" stop-opacity="0.95"/><stop offset="1" stop-color="#E4FAFF" stop-opacity="0"/></radialGradient>
<linearGradient id="{u}shine" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.95"/><stop offset="1" stop-color="#fff" stop-opacity="0.12"/></linearGradient>
<rect width="1024" height="1024" fill="url(#{u}pin)"/>
<rect width="1024" height="1024" fill="url(#{u}wash)"/>
<ellipse cx="512" cy="812" rx="230" ry="34" fill="#0A3A80" opacity="0.35" filter="url(#{u}blur14)"/>
<circle cx="512" cy="500" r="262" fill="url(#{u}gel)"/>
<circle cx="512" cy="500" r="262" fill="url(#{u}caustic)"/>
<circle cx="512" cy="500" r="260" fill="none" stroke="#08367F" stroke-opacity="0.55" stroke-width="5"/>
<ellipse cx="512" cy="372" rx="178" ry="106" fill="url(#{u}shine)"/>"""


def r_aero(u):
    bokeh = "".join(
        f'<circle cx="{x}" cy="{y}" r="{r}" fill="#fff" opacity="{o}"/>'
        for x, y, r, o in [(210, 250, 46, 0.18), (300, 180, 22, 0.25), (820, 420, 60, 0.14), (760, 200, 26, 0.3), (180, 520, 30, 0.16)]
    )
    return f"""
<linearGradient id="{u}sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1873DA"/><stop offset="0.55" stop-color="#6CC4FF"/><stop offset="0.72" stop-color="#D9F3FF"/></linearGradient>
<linearGradient id="{u}grass" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#B4F065"/><stop offset="1" stop-color="#2F9426"/></linearGradient>
<radialGradient id="{u}soap" cx="0.5" cy="0.5" r="0.5"><stop offset="0.62" stop-color="#fff" stop-opacity="0.02"/><stop offset="0.92" stop-color="#E8FBFF" stop-opacity="0.35"/><stop offset="1" stop-color="#C6F2FF" stop-opacity="0.65"/></radialGradient>
<linearGradient id="{u}iris" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#9FF1FF"/><stop offset="0.35" stop-color="#FFFFFF"/><stop offset="0.65" stop-color="#FFD3F3"/><stop offset="1" stop-color="#B6FFD0"/></linearGradient>
<radialGradient id="{u}core" cx="0.4" cy="0.35" r="0.65"><stop offset="0" stop-color="#FFFFFF"/><stop offset="0.35" stop-color="#7FD6FF"/><stop offset="1" stop-color="#1A7FE0"/></radialGradient>
<filter id="{u}soft" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="22"/></filter>
<filter id="{u}halo" x="-80%" y="-80%" width="260%" height="260%"><feGaussianBlur stdDeviation="20"/></filter>
<rect width="1024" height="1024" fill="url(#{u}sky)"/>
<g filter="url(#{u}soft)" fill="#fff" opacity="0.85"><ellipse cx="250" cy="640" rx="200" ry="60"/><ellipse cx="760" cy="610" rx="230" ry="70"/></g>
<g filter="url(#{u}blur6)">{bokeh}</g>
<path d="M0 760 Q 280 640 560 700 T 1024 660 V 1024 H 0 Z" fill="url(#{u}grass)"/>
<path d="M0 760 Q 280 640 560 700 T 1024 660" fill="none" stroke="#F4FFD8" stroke-opacity="0.85" stroke-width="10" filter="url(#{u}blur6)"/>
<circle cx="490" cy="470" r="120" fill="#7FD6FF" opacity="0.55" filter="url(#{u}halo)"/>
<circle cx="490" cy="470" r="78" fill="url(#{u}core)"/>
<ellipse cx="470" cy="436" rx="34" ry="20" fill="#fff" opacity="0.85"/>
<circle cx="490" cy="470" r="226" fill="url(#{u}soap)"/>
<circle cx="490" cy="470" r="224" fill="none" stroke="url(#{u}iris)" stroke-width="9" opacity="0.9"/>
<path d="M 318 360 A 200 200 0 0 1 420 278" fill="none" stroke="#fff" stroke-width="26" stroke-linecap="round" opacity="0.9" filter="url(#{u}blur6)"/>
<circle cx="640" cy="620" r="16" fill="#fff" opacity="0.7"/>
<circle cx="790" cy="300" r="58" fill="url(#{u}soap)"/><circle cx="790" cy="300" r="57" fill="none" stroke="url(#{u}iris)" stroke-width="4" opacity="0.85"/><ellipse cx="770" cy="276" rx="16" ry="9" fill="#fff" opacity="0.8"/>
<circle cx="250" cy="760" r="34" fill="url(#{u}soap)"/><circle cx="250" cy="760" r="33" fill="none" stroke="url(#{u}iris)" stroke-width="3" opacity="0.85"/>
<path d="{sparkle(712, 200, 30)}" fill="#fff"/>
<path d="{sparkle(300, 250, 18)}" fill="#fff" opacity="0.9"/>
<path d="{sparkle(860, 520, 14)}" fill="#fff" opacity="0.8"/>"""


def r_jar(u):
    top, side = 730, 66
    return f"""
<linearGradient id="{u}wall" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F1EEE8"/><stop offset="1" stop-color="#D9D3C9"/></linearGradient>
<radialGradient id="{u}vig" cx="0.5" cy="0.45" r="0.7"><stop offset="0.55" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="0.16"/></radialGradient>
<filter id="{u}linen" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="0.9 0.9" numOctaves="2" seed="3"/><feColorMatrix values="0 0 0 0 0.35  0 0 0 0 0.3  0 0 0 0 0.25  0 0 0 0.10 0"/><feComposite in2="SourceGraphic" operator="in"/></filter>
<filter id="{u}grain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="0.004 0.09" numOctaves="3" seed="7"/><feColorMatrix values="0 0 0 0 0.18  0 0 0 0 0.09  0 0 0 0 0.03  0 0 0 0.55 0"/><feComposite in2="SourceGraphic" operator="in"/></filter>
<linearGradient id="{u}woodTop" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#B07A4C"/><stop offset="1" stop-color="#8C5A32"/></linearGradient>
<linearGradient id="{u}woodSide" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#4E2F17"/><stop offset="0.3" stop-color="#7A4C29"/><stop offset="0.7" stop-color="#6B4122"/><stop offset="1" stop-color="#3E2412"/></linearGradient>
<linearGradient id="{u}brass" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FBE6A2"/><stop offset="0.5" stop-color="#D4A646"/><stop offset="1" stop-color="#9C7224"/></linearGradient>
<linearGradient id="{u}jar" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#fff" stop-opacity="0.38"/><stop offset="0.22" stop-color="#fff" stop-opacity="0.06"/><stop offset="0.75" stop-color="#fff" stop-opacity="0.04"/><stop offset="1" stop-color="#fff" stop-opacity="0.32"/></linearGradient>
<radialGradient id="{u}pearl" cx="0.38" cy="0.32" r="0.7"><stop offset="0" stop-color="#E9F7FF"/><stop offset="0.3" stop-color="#6CC6FA"/><stop offset="1" stop-color="#0D5FB2"/></radialGradient>
<rect width="1024" height="1024" fill="url(#{u}wall)"/>
<rect width="1024" height="1024" fill="#fff" filter="url(#{u}linen)"/>
<rect width="1024" height="1024" fill="url(#{u}vig)"/>
<ellipse cx="512" cy="{top + side + 66}" rx="330" ry="40" fill="#000" opacity="0.32" filter="url(#{u}blur14)"/>
<path d="M 202 {top} V {top + side} A 310 60 0 0 0 822 {top + side} V {top} Z" fill="url(#{u}woodSide)"/>
<path d="M 202 {top} V {top + side} A 310 60 0 0 0 822 {top + side} V {top} Z" fill="#fff" filter="url(#{u}grain)"/>
<ellipse cx="512" cy="{top}" rx="310" ry="60" fill="url(#{u}woodTop)"/>
<ellipse cx="512" cy="{top}" rx="310" ry="60" fill="#fff" filter="url(#{u}grain)"/>
<ellipse cx="512" cy="{top}" rx="308" ry="58" fill="none" stroke="#E7B987" stroke-opacity="0.6" stroke-width="3"/>
<rect x="452" y="{top + 58}" width="120" height="34" rx="6" fill="url(#{u}brass)"/>
<rect x="453" y="{top + 59}" width="118" height="10" rx="5" fill="#fff" opacity="0.35"/>
<ellipse cx="512" cy="{top - 2}" rx="96" ry="18" fill="#2B1608" opacity="0.45" filter="url(#{u}blur6)"/>
<circle cx="512" cy="{top - 82}" r="84" fill="url(#{u}pearl)"/>
<ellipse cx="486" cy="{top - 122}" rx="30" ry="18" fill="#fff" opacity="0.9"/>
<path d="M 306 {top} V 470 A 206 206 0 0 1 718 470 V {top}" fill="url(#{u}jar)"/>
<path d="M 306 {top} V 470 A 206 206 0 0 1 718 470 V {top}" fill="none" stroke="#fff" stroke-opacity="0.85" stroke-width="5"/>
<path d="M 306 {top} V 470 A 206 206 0 0 1 718 470 V {top}" fill="none" stroke="#5B5145" stroke-opacity="0.22" stroke-width="2" transform="translate(0 2)"/>
<ellipse cx="512" cy="{top}" rx="206" ry="30" fill="none" stroke="#fff" stroke-opacity="0.55" stroke-width="5"/>
<rect x="338" y="440" width="24" height="{top - 470}" rx="12" fill="#fff" opacity="0.75" filter="url(#{u}blur6)"/>
<rect x="674" y="470" width="10" height="{top - 500}" rx="5" fill="#fff" opacity="0.6"/>
<path d="M 360 400 A 170 170 0 0 1 470 304" fill="none" stroke="#fff" stroke-width="18" stroke-linecap="round" opacity="0.85" filter="url(#{u}blur6)"/>
<circle cx="512" cy="248" r="26" fill="#fff" fill-opacity="0.35" stroke="#fff" stroke-opacity="0.9" stroke-width="4"/>
<rect x="500" y="268" width="24" height="10" rx="4" fill="#fff" opacity="0.6"/>"""


def r_gloss(u):
    notch = 46
    return f"""
<linearGradient id="{u}blueBg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#74CCFF"/><stop offset="1" stop-color="#1569D6"/></linearGradient>
<radialGradient id="{u}lift" cx="0.5" cy="1" r="0.7"><stop offset="0" stop-color="#9BE4FF" stop-opacity="0.55"/><stop offset="1" stop-color="#9BE4FF" stop-opacity="0"/></radialGradient>
<linearGradient id="{u}ticket" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#E4EEF8"/></linearGradient>
<linearGradient id="{u}gloss" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.6"/><stop offset="1" stop-color="#fff" stop-opacity="0.1"/></linearGradient>
<filter id="{u}drop" x="-30%" y="-30%" width="160%" height="170%"><feDropShadow dx="0" dy="14" stdDeviation="12" flood-color="#06306E" flood-opacity="0.45"/></filter>
<mask id="{u}notches"><rect width="1024" height="1024" fill="#fff"/><circle cx="246" cy="522" r="{notch}" fill="#000"/><circle cx="778" cy="522" r="{notch}" fill="#000"/></mask>
<rect width="1024" height="1024" fill="url(#{u}blueBg)"/>
<rect width="1024" height="1024" fill="url(#{u}lift)"/>
<g filter="url(#{u}drop)"><g mask="url(#{u}notches)"><rect x="246" y="366" width="532" height="312" rx="40" fill="url(#{u}ticket)"/></g></g>
<line x1="636" y1="398" x2="636" y2="646" stroke="#A9C6E4" stroke-width="10" stroke-dasharray="20 16" stroke-linecap="round"/>
<circle cx="452" cy="522" r="86" fill="url(#{u}blue)"/>
<ellipse cx="452" cy="484" rx="56" ry="30" fill="url(#{u}spec)"/>
<ellipse cx="512" cy="-130" rx="780" ry="610" fill="url(#{u}gloss)"/>"""


def r_metal(u):
    rings = "".join(
        f'<circle cx="512" cy="512" r="{r}" fill="none" stroke="{"#fff" if i % 2 else "#000"}" stroke-opacity="{0.22 if i % 2 else 0.045}" stroke-width="3"/>'
        for i, r in enumerate(range(28, 238, 6))
    )
    cx = cy = 512
    def pt(a, r):
        t = math.radians(a)
        return cx + r * math.sin(t), cy - r * math.cos(t)
    a0, a1, ae = -135, 135, 60
    R = 306
    (x0, y0), (x1, y1), (xe, ye) = pt(a0, R), pt(a1, R), pt(ae, R)
    xi, yi = pt(ae, 190)
    return f"""
<linearGradient id="{u}alu" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#EEEFF1"/><stop offset="1" stop-color="#BFC2C7"/></linearGradient>
<filter id="{u}brush" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="0.002 0.55" numOctaves="2" seed="11"/><feColorMatrix values="0 0 0 0 0.3  0 0 0 0 0.31  0 0 0 0 0.33  0 0 0 0.35 0"/><feComposite in2="SourceGraphic" operator="in"/></filter>
<linearGradient id="{u}knob" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FBFBFC"/><stop offset="1" stop-color="#A9ACB2"/></linearGradient>
<linearGradient id="{u}bevel" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#6E7178"/></linearGradient>
<filter id="{u}led" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="9" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
<rect width="1024" height="1024" fill="url(#{u}alu)"/>
<rect width="1024" height="1024" fill="#fff" filter="url(#{u}brush)"/>
<path d="M {x0:.1f} {y0:.1f} A {R} {R} 0 1 1 {x1:.1f} {y1:.1f}" fill="none" stroke="#7D8087" stroke-opacity="0.55" stroke-width="30" stroke-linecap="round"/>
<path d="M {x0:.1f} {y0 + 2:.1f} A {R} {R} 0 1 1 {x1:.1f} {y1 + 2:.1f}" fill="none" stroke="#fff" stroke-opacity="0.6" stroke-width="30" stroke-linecap="round" transform="translate(0 3)" opacity="0.5"/>
<path d="M {x0:.1f} {y0:.1f} A {R} {R} 0 1 1 {x1:.1f} {y1:.1f}" fill="none" stroke="#5E6168" stroke-width="22" stroke-linecap="round"/>
<path d="M {x0:.1f} {y0:.1f} A {R} {R} 0 1 1 {xe:.1f} {ye:.1f}" fill="none" stroke="#5FC4FF" stroke-width="14" stroke-linecap="round" filter="url(#{u}led)"/>
<circle cx="512" cy="530" r="262" fill="#000" opacity="0.28" filter="url(#{u}blur14)"/>
<circle cx="512" cy="512" r="258" fill="url(#{u}bevel)"/>
<circle cx="512" cy="512" r="242" fill="url(#{u}knob)"/>
{rings}
<circle cx="512" cy="512" r="242" fill="none" stroke="#fff" stroke-opacity="0.5" stroke-width="2"/>
<circle cx="{xi:.1f}" cy="{yi:.1f}" r="22" fill="#5FC4FF" filter="url(#{u}led)"/>
<circle cx="{xi:.1f}" cy="{yi:.1f}" r="10" fill="#E8F8FF"/>"""


def r_web2(u):
    cy = 440
    return f"""
<linearGradient id="{u}paper" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset="0.66" stop-color="#F1F3F6"/><stop offset="0.66" stop-color="#E6E9EE"/><stop offset="1" stop-color="#FFFFFF"/></linearGradient>
<linearGradient id="{u}burst" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7AD6FF"/><stop offset="1" stop-color="#0F78DB"/></linearGradient>
<linearGradient id="{u}half" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.65"/><stop offset="1" stop-color="#fff" stop-opacity="0.18"/></linearGradient>
<linearGradient id="{u}fadeG" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.38"/><stop offset="0.45" stop-color="#fff" stop-opacity="0"/></linearGradient>
<mask id="{u}fade" maskUnits="userSpaceOnUse" x="0" y="{cy + 230}" width="1024" height="400"><rect x="0" y="{cy + 230}" width="1024" height="400" fill="url(#{u}fadeG)"/></mask>
<clipPath id="{u}top"><rect x="0" y="0" width="1024" height="{cy}"/></clipPath>
<filter id="{u}bdrop" x="-30%" y="-30%" width="160%" height="170%"><feDropShadow dx="0" dy="10" stdDeviation="10" flood-color="#0A4A94" flood-opacity="0.35"/></filter>
<defs><g id="{u}badge">
<path d="{star(512, cy, 18, 262, 236)}" fill="url(#{u}burst)"/>
<path d="{star(512, cy, 18, 262, 236)}" fill="url(#{u}half)" clip-path="url(#{u}top)"/>
<path d="{star(512, cy, 18, 256, 230)}" fill="none" stroke="#fff" stroke-opacity="0.5" stroke-width="4"/>
<circle cx="512" cy="{cy}" r="124" fill="none" stroke="#fff" stroke-width="30"/>
<circle cx="512" cy="{cy}" r="56" fill="#fff"/>
</g></defs>
<rect width="1024" height="1024" fill="url(#{u}paper)"/>
<g mask="url(#{u}fade)"><use href="#{u}badge" transform="translate(0 {2 * (cy + 262) + 8}) scale(1 -1)"/></g>
<g filter="url(#{u}bdrop)"><use href="#{u}badge"/></g>"""


# ---------- menu bar glyphs, none of them a microphone ----------

def rg_aqua():
    d = "M2 9a7 7 0 1 0 14 0a7 7 0 1 0 -14 0Z M4.9 6.2a4.1 2.1 0 1 0 8.2 0a4.1 2.1 0 1 0 -8.2 0Z"
    return f'<path d="{d}" fill="currentColor" fill-rule="evenodd"/>', f'<path d="{d}" fill="{BLUE}" fill-rule="evenodd"/>'


def rg_aero():
    base = f'<circle cx="7.8" cy="10" r="6.2" fill="none" stroke="currentColor" stroke-width="1.4"/><path d="M15 0.8 L15.7 2.8 L17.6 3.5 L15.7 4.2 L15 6.2 L14.3 4.2 L12.4 3.5 L14.3 2.8 Z" fill="currentColor"/>'
    return base + '<circle cx="7.8" cy="10" r="2.3" fill="currentColor"/>', base + f'<circle cx="7.8" cy="10" r="2.7" fill="{BLUE}"/>'


def rg_jar():
    base = '<path d="M4.2 15 V8.6 A4.8 4.8 0 0 1 13.8 8.6 V15" fill="none" stroke="currentColor" stroke-width="1.4"/><circle cx="9" cy="2.4" r="1.2" fill="currentColor"/><line x1="2" y1="15.8" x2="16" y2="15.8" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"/>'
    return base + '<circle cx="9" cy="12" r="2" fill="currentColor"/>', base + f'<circle cx="9" cy="12" r="2.3" fill="{BLUE}"/>'


def rg_ticket():
    t = '<path d="M3.5 4 H14.5 A2 2 0 0 1 16.5 6 V7.2 A1.8 1.8 0 0 0 16.5 10.8 V12 A2 2 0 0 1 14.5 14 H3.5 A2 2 0 0 1 1.5 12 V10.8 A1.8 1.8 0 0 0 1.5 7.2 V6 A2 2 0 0 1 3.5 4 Z" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linejoin="round"/><path d="M12.4 5.8 V12.2" stroke="currentColor" stroke-width="1.2" stroke-dasharray="1.3 1.3"/>'
    return t + '<circle cx="7.2" cy="9" r="2" fill="currentColor"/>', t + f'<circle cx="7.2" cy="9" r="2.3" fill="{BLUE}"/>'


def rg_knob():
    base = '<circle cx="9" cy="9" r="6.6" fill="none" stroke="currentColor" stroke-width="1.4"/>'
    return base + '<circle cx="11.9" cy="7.3" r="1.6" fill="currentColor"/>', base + f'<circle cx="11.9" cy="7.3" r="1.9" fill="{BLUE}"/>'


def rg_badge():
    b = f'<path d="{star(9, 9, 12, 7.8, 6.5)}" fill="none" stroke="currentColor" stroke-width="1.3" stroke-linejoin="round"/>'
    return b + '<circle cx="9" cy="9" r="2.4" fill="currentColor"/>', b + f'<circle cx="9" cy="9" r="2.8" fill="{BLUE}"/>'


RETRO = [
    ("aqua", "Aqua gel", r_aqua, rg_aqua),
    ("aero", "Frutiger Aero", r_aero, rg_aero),
    ("jar", "Bell jar", r_jar, rg_jar),
    ("gloss", "Gloss ticket", r_gloss, rg_ticket),
    ("metal", "Brushed metal", r_metal, rg_knob),
    ("web2", "Web 2.0 badge", r_web2, rg_badge),
]


def retro_svg(fn, u, size=None, label=None):
    from gen import LIGHT, common_defs
    sz = f' width="{size}" height="{size}"' if size else ""
    aria = f' role="img" aria-label="{label}"' if label else ' aria-hidden="true"'
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"{sz}{aria} style="display:block">
<defs>{common_defs(LIGHT, u)}</defs>
<path d="{SQ}" fill="#fff" filter="url(#{u}icosh)"/>
<g clip-path="url(#{u}clip)">{fn(u)}</g>
<path d="{SQ}" fill="none" stroke="url(#{u}rim)" stroke-width="5" clip-path="url(#{u}clip)"/>
<path d="{SQ}" fill="none" stroke="rgba(0,0,0,0.12)" stroke-width="2"/>
</svg>"""
