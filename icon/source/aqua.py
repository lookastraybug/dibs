"""Dibs app icon, Aqua gel. Layers drawn on a 1024 canvas, full bleed (macOS 26+ masks the icon itself)."""
import math
from gen import SQ

CX, CY, R = 512, 500, 330  # the gel (was 492 / 270; arya wanted a bigger orb)


def P(dark):
    if dark:
        return dict(s0="#2C2D31", s1="#26272B", wash0="rgba(255,255,255,0.06)", wash1="rgba(0,0,0,0.25)",
                    top="#0A4FB8", mid="#2E9BF0", bot="#9FDDFF", rim="#05265E", sh="#000000", shOp=0.6, light="#4FC3FF")
    return dict(s0="#FFFFFF", s1="#EEF0F4", wash0="rgba(255,255,255,0.55)", wash1="rgba(150,165,190,0.22)",
                top="#0B55C4", mid="#36ABF3", bot="#BDEEFF", rim="#0A3F95", sh="#0B2F6B", shOp=0.34, light="#7FD7FF")


def defs(u, p, period=16):
    h = period // 2
    return f"""
<pattern id="{u}pin" width="{period}" height="{period}" patternUnits="userSpaceOnUse"><rect width="{period}" height="{h}" fill="{p['s0']}"/><rect y="{h}" width="{period}" height="{h}" fill="{p['s1']}"/></pattern>
<linearGradient id="{u}wash" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{p['wash0']}"/><stop offset="0.45" stop-color="{p['wash0']}" stop-opacity="0"/><stop offset="1" stop-color="{p['wash1']}"/></linearGradient>
<radialGradient id="{u}gel" cx="0.5" cy="0.92" r="0.95" fx="0.5" fy="0.98"><stop offset="0" stop-color="{p['bot']}"/><stop offset="0.42" stop-color="{p['mid']}"/><stop offset="1" stop-color="{p['top']}"/></radialGradient>
<radialGradient id="{u}caustic" cx="0.5" cy="1" r="0.55"><stop offset="0" stop-color="#F0FCFF" stop-opacity="0.95"/><stop offset="0.6" stop-color="#C8F2FF" stop-opacity="0.25"/><stop offset="1" stop-color="#C8F2FF" stop-opacity="0"/></radialGradient>
<radialGradient id="{u}edge" cx="0.5" cy="0.5" r="0.5"><stop offset="0.82" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="{p['rim']}" stop-opacity="0.45"/></radialGradient>
<linearGradient id="{u}shine" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.96"/><stop offset="0.55" stop-color="#fff" stop-opacity="0.45"/><stop offset="1" stop-color="#fff" stop-opacity="0.04"/></linearGradient>
<radialGradient id="{u}shadow" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="{p['sh']}" stop-opacity="{p['shOp']}"/><stop offset="1" stop-color="{p['sh']}" stop-opacity="0"/></radialGradient>
<radialGradient id="{u}cast" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="{p['light']}" stop-opacity="0.55"/><stop offset="1" stop-color="{p['light']}" stop-opacity="0"/></radialGradient>
<filter id="{u}soft" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="3"/></filter>
"""


def background(u, p):
    return f'<rect width="1024" height="1024" fill="url(#{u}pin)"/><rect width="1024" height="1024" fill="url(#{u}wash)"/>'


def shadow(u, p):
    fy = CY + R + 40
    return f"""<ellipse cx="{CX}" cy="{fy}" rx="{R * 0.92:.0f}" ry="54" fill="url(#{u}shadow)"/>
<ellipse cx="{CX}" cy="{fy - 6}" rx="{R * 0.5:.0f}" ry="26" fill="url(#{u}cast)"/>"""


def gel(u, p):
    return f"""<circle cx="{CX}" cy="{CY}" r="{R}" fill="url(#{u}gel)"/>
<circle cx="{CX}" cy="{CY}" r="{R}" fill="url(#{u}caustic)"/>
<circle cx="{CX}" cy="{CY}" r="{R}" fill="url(#{u}edge)"/>
<circle cx="{CX}" cy="{CY}" r="{R - 2.5}" fill="none" stroke="{p['rim']}" stroke-opacity="0.5" stroke-width="5"/>
<path d="M {CX - R * 0.78:.1f} {CY + R * 0.52:.1f} A {R * 0.94:.1f} {R * 0.94:.1f} 0 0 0 {CX + R * 0.78:.1f} {CY + R * 0.52:.1f}" fill="none" stroke="#F4FDFF" stroke-opacity="0.7" stroke-width="7" stroke-linecap="round" filter="url(#{u}soft)"/>"""


def shine(u, p):
    return f"""<ellipse cx="{CX}" cy="{CY - R * 0.5:.1f}" rx="{R * 0.68:.1f}" ry="{R * 0.42:.1f}" fill="url(#{u}shine)"/>"""


def full(u, dark=False, period=16, masked=False, size=None, shadow_on=True):
    p = P(dark)
    sz = f' width="{size}" height="{size}"' if size else ""
    inner = background(u, p) + (shadow(u, p) if shadow_on else "") + gel(u, p) + shine(u, p)
    if masked:
        rim = "rgba(255,255,255,0.12)" if dark else "rgba(0,0,0,0.12)"
        body = f"""<filter id="{u}ico" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dx="0" dy="12" stdDeviation="14" flood-color="#000" flood-opacity="0.28"/></filter>
<clipPath id="{u}clip"><path d="{SQ}"/></clipPath>
</defs>
<path d="{SQ}" fill="{p['s1']}" filter="url(#{u}ico)"/>
<g clip-path="url(#{u}clip)"><g transform="translate(100 100) scale({824 / 1024})">{inner}</g></g>
<path d="{SQ}" fill="none" stroke="{rim}" stroke-width="2"/>"""
        return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"{sz} style="display:block"><defs>{defs(u, p, period)}{body}</svg>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"{sz} style="display:block"><defs>{defs(u, p, period)}</defs>{inner}</svg>'


def layer(u, which, dark=False, period=16):
    p = P(dark)
    body = {"background": background, "shadow": shadow, "gel": gel, "shine": shine}[which](u, p)
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>{defs(u, p, period)}</defs>{body}</svg>'


# ---------- small sizes, drawn for the pixel grid ----------
def small(u, px, dark=False):
    """16 and 32 px: no pinstripes, a bigger gel, a simpler shine. Drawn inside the Big Sur squircle."""
    p = P(dark)
    bg0, bg1 = ("#FFFFFF", "#E7EAF0") if not dark else ("#36373C", "#242529")
    r = 330
    cy = 500
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="{px}" height="{px}" style="display:block"><defs>{defs(u, p)}
<linearGradient id="{u}bgs" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{bg0}"/><stop offset="1" stop-color="{bg1}"/></linearGradient>
<clipPath id="{u}clip"><path d="{SQ}"/></clipPath></defs>
<path d="{SQ}" fill="url(#{u}bgs)"/>
<g clip-path="url(#{u}clip)">
<circle cx="512" cy="{cy}" r="{r}" fill="url(#{u}gel)"/>
<circle cx="512" cy="{cy}" r="{r}" fill="url(#{u}caustic)"/>
<circle cx="512" cy="{cy}" r="{r - 6}" fill="none" stroke="{p['rim']}" stroke-opacity="0.75" stroke-width="{12 if px <= 16 else 9}"/>
<ellipse cx="512" cy="{cy - r * 0.46:.0f}" rx="{r * 0.64:.0f}" ry="{r * 0.38:.0f}" fill="url(#{u}shine)"/>
</g>
<path d="{SQ}" fill="none" stroke="{'rgba(255,255,255,0.14)' if dark else 'rgba(0,0,0,0.16)'}" stroke-width="{18 if px <= 16 else 10}"/>
</svg>"""
