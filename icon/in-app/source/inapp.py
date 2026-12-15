"""In-app Dibs icons for the Native (Liquid Glass) and Sky Glass themes. Same mark as the app icon: a blue drop with a lens on top.
Drawn on the macOS icon grid: 1024 canvas, 824 body, continuous corners."""
from gen import SQ
from retro import sparkle

BODY = "translate(100 100) scale(0.8046875)"  # 1024 art into the 824 body


def wrap(u, inner, defs, rim, dark, size=None):
    sz = f' width="{size}" height="{size}"' if size else ""
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"{sz} style="display:block"><defs>{defs}
<filter id="{u}ico" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dx="0" dy="10" stdDeviation="12" flood-color="#000" flood-opacity="{0.4 if dark else 0.2}"/></filter>
<clipPath id="{u}clip"><path d="{SQ}"/></clipPath>
<linearGradient id="{u}rimG" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="{0.35 if dark else 1}"/><stop offset="0.5" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#fff" stop-opacity="{0.12 if dark else 0.5}"/></linearGradient>
</defs>
<path d="{SQ}" fill="#888" filter="url(#{u}ico)"/>
<g clip-path="url(#{u}clip)"><g transform="{BODY}">{inner}</g></g>
<path d="{SQ}" fill="none" stroke="url(#{u}rimG)" stroke-width="5" clip-path="url(#{u}clip)"/>
<path d="{SQ}" fill="none" stroke="{rim}" stroke-width="2"/>
</svg>"""


def native(u, dark=False, size=None):
    bg0, bg1 = ("#FFFFFF", "#E4E9F1") if not dark else ("#36373D", "#17171A")
    b0, b1 = ("#6CCBFF", "#0A6CF0") if not dark else ("#74CDFF", "#0A66E4")
    cx, cy, r = 512, 492, 262
    lens = (0.74, 0.20) if not dark else (0.55, 0.10)
    defs = f"""
<linearGradient id="{u}bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{bg0}"/><stop offset="1" stop-color="{bg1}"/></linearGradient>
<radialGradient id="{u}top" cx="0.5" cy="0" r="0.8"><stop offset="0" stop-color="#fff" stop-opacity="{0.08 if dark else 0.7}"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>
<linearGradient id="{u}disc" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{b0}"/><stop offset="1" stop-color="{b1}"/></linearGradient>
<radialGradient id="{u}thick" cx="0.5" cy="0.5" r="0.5"><stop offset="0.80" stop-color="#03338A" stop-opacity="0"/><stop offset="1" stop-color="#03338A" stop-opacity="0.28"/></radialGradient>
<radialGradient id="{u}pool" cx="0.5" cy="0.98" r="0.62"><stop offset="0" stop-color="#C6F1FF" stop-opacity="0.95"/><stop offset="0.5" stop-color="#9FE2FF" stop-opacity="0.35"/><stop offset="1" stop-color="#9FE2FF" stop-opacity="0"/></radialGradient>
<linearGradient id="{u}spec" x1="0.2" y1="0" x2="0.8" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="1"/><stop offset="0.3" stop-color="#fff" stop-opacity="0"/><stop offset="0.72" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#fff" stop-opacity="0.75"/></linearGradient>
<linearGradient id="{u}lens" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="{lens[0]}"/><stop offset="1" stop-color="#fff" stop-opacity="{lens[1]}"/></linearGradient>
<linearGradient id="{u}lensRim" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="1"/><stop offset="0.55" stop-color="#fff" stop-opacity="0.1"/><stop offset="1" stop-color="#fff" stop-opacity="0.55"/></linearGradient>
<filter id="{u}drop" x="-40%" y="-40%" width="180%" height="190%"><feDropShadow dx="0" dy="26" stdDeviation="30" flood-color="{'#000' if dark else '#0B3D91'}" flood-opacity="{0.6 if dark else 0.30}"/></filter>
<filter id="{u}b8" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="7"/></filter>
<clipPath id="{u}dc"><circle cx="{cx}" cy="{cy}" r="{r}"/></clipPath>"""
    ly = cy - r * 0.42
    lrx, lry = r * 0.56, r * 0.29
    inner = f"""
<rect width="1024" height="1024" fill="url(#{u}bg)"/>
<rect width="1024" height="1024" fill="url(#{u}top)"/>
<g filter="url(#{u}drop)"><circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}disc)"/></g>
<g clip-path="url(#{u}dc)">
<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}pool)"/>
<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}thick)"/>
<circle cx="{cx}" cy="{cy}" r="{r - 6}" fill="none" stroke="url(#{u}spec)" stroke-width="16" filter="url(#{u}b8)" opacity="0.9"/>
<circle cx="{cx}" cy="{cy}" r="{r - 2.5}" fill="none" stroke="url(#{u}spec)" stroke-width="5"/>
</g>
<ellipse cx="{cx}" cy="{ly:.1f}" rx="{lrx:.1f}" ry="{lry:.1f}" fill="url(#{u}lens)"/>
<ellipse cx="{cx}" cy="{ly:.1f}" rx="{lrx - 2:.1f}" ry="{lry - 2:.1f}" fill="none" stroke="url(#{u}lensRim)" stroke-width="4"/>"""
    return wrap(u, inner, defs, "rgba(255,255,255,0.12)" if dark else "rgba(0,0,0,0.10)", dark, size)


def sky(u, dark=False, size=None):
    if dark:
        stops = [(0, "#0C1A29"), (0.55, "#1B3A57"), (0.78, "#2B5576"), (1, "#25504F")]
        cloud, bokeh, gel = 0.14, 0.10, ("#0A4DB0", "#3AA8F2", "#A8E4FF")
    else:
        stops = [(0, "#2386E4"), (0.55, "#86CFFF"), (0.78, "#E4F6FF"), (1, "#CDEFC6")]
        cloud, bokeh, gel = 0.85, 0.22, ("#0B55C4", "#36ABF3", "#BDEEFF")
    cx, cy, r = 512, 478, 236
    st = "".join(f'<stop offset="{o}" stop-color="{c}"/>' for o, c in stops)
    defs = f"""
<linearGradient id="{u}sky" x1="0" y1="0" x2="0" y2="1">{st}</linearGradient>
<linearGradient id="{u}gloss" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="{0.10 if dark else 0.35}"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
<radialGradient id="{u}gel" cx="0.5" cy="0.92" r="0.95" fx="0.5" fy="0.98"><stop offset="0" stop-color="{gel[2]}"/><stop offset="0.42" stop-color="{gel[1]}"/><stop offset="1" stop-color="{gel[0]}"/></radialGradient>
<radialGradient id="{u}caustic" cx="0.5" cy="1" r="0.55"><stop offset="0" stop-color="#F0FCFF" stop-opacity="0.9"/><stop offset="1" stop-color="#C8F2FF" stop-opacity="0"/></radialGradient>
<linearGradient id="{u}shine" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.96"/><stop offset="0.55" stop-color="#fff" stop-opacity="0.45"/><stop offset="1" stop-color="#fff" stop-opacity="0.04"/></linearGradient>
<radialGradient id="{u}halo" cx="0.5" cy="0.5" r="0.5"><stop offset="0.6" stop-color="#9BE0FF" stop-opacity="{0.45 if dark else 0.5}"/><stop offset="1" stop-color="#9BE0FF" stop-opacity="0"/></radialGradient>
<filter id="{u}cl" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="24"/></filter>
<filter id="{u}bk" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="5"/></filter>
<filter id="{u}drop" x="-40%" y="-40%" width="180%" height="190%"><feDropShadow dx="0" dy="20" stdDeviation="22" flood-color="#06244A" flood-opacity="{0.6 if dark else 0.35}"/></filter>"""
    dots = "".join(f'<circle cx="{x}" cy="{y}" r="{rr}" fill="#fff" opacity="{bokeh * k}"/>' for x, y, rr, k in
                   [(190, 230, 44, 1), (300, 150, 20, 1.3), (840, 330, 56, 0.8), (780, 170, 24, 1.3), (160, 560, 28, 0.9), (880, 620, 34, 0.7)])
    inner = f"""
<rect width="1024" height="1024" fill="url(#{u}sky)"/>
<g filter="url(#{u}cl)" fill="#fff" opacity="{cloud}"><ellipse cx="240" cy="780" rx="240" ry="70"/><ellipse cx="790" cy="760" rx="260" ry="80"/></g>
<g filter="url(#{u}bk)">{dots}</g>
<circle cx="{cx}" cy="{cy}" r="{r + 70}" fill="url(#{u}halo)"/>
<g filter="url(#{u}drop)"><circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}gel)"/></g>
<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}caustic)"/>
<circle cx="{cx}" cy="{cy}" r="{r - 2.5}" fill="none" stroke="#fff" stroke-opacity="0.55" stroke-width="5"/>
<ellipse cx="{cx}" cy="{cy - r * 0.5:.0f}" rx="{r * 0.68:.0f}" ry="{r * 0.42:.0f}" fill="url(#{u}shine)"/>
<path d="{sparkle(770, 250, 30)}" fill="#fff" opacity="0.95"/>
<path d="{sparkle(262, 330, 17)}" fill="#fff" opacity="0.85"/>
<rect width="1024" height="512" fill="url(#{u}gloss)"/>"""
    return wrap(u, inner, defs, "rgba(255,255,255,0.18)" if dark else "rgba(10,60,120,0.18)", dark, size)


VARIANTS = [("native", "light", lambda u, s=None: native(u, False, s)), ("native", "dark", lambda u, s=None: native(u, True, s)),
            ("sky", "light", lambda u, s=None: sky(u, False, s)), ("sky", "dark", lambda u, s=None: sky(u, True, s))]
