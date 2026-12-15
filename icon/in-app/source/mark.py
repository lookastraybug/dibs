"""The bare Dibs mark (orb + lens, no squircle), per theme, on a transparent 1024 canvas.
Same drawing as the icons, scaled up: r 400 instead of 330."""
import aqua

CX, CY, R = 512, 488, 400
K = R / 330  # stroke and blur scale against the icons


def shadow_filter(u, dark):
    return (f'<filter id="{u}drop" x="-40%" y="-40%" width="180%" height="190%"><feDropShadow dx="0" dy="{22 * K:.0f}" '
            f'stdDeviation="{24 * K:.0f}" flood-color="{"#000" if dark else "#0B3D91"}" flood-opacity="{0.5 if dark else 0.26}"/></filter>')


def svg(defs, body, size=None):
    sz = f' width="{size}" height="{size}"' if size else ""
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"{sz} style="display:block"><defs>{defs}</defs>{body}</svg>'


def aqua_mark(u, dark=False, size=None):
    p = aqua.P(dark)
    cx, cy, r = CX, CY, R
    defs = aqua.defs(u, p) + shadow_filter(u, dark) + f'<filter id="{u}soft4" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="{3 * K:.1f}"/></filter>'
    body = f"""<g filter="url(#{u}drop)"><circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}gel)"/></g>
<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}caustic)"/>
<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}edge)"/>
<circle cx="{cx}" cy="{cy}" r="{r - 2.5 * K:.1f}" fill="none" stroke="{p['rim']}" stroke-opacity="0.5" stroke-width="{5 * K:.1f}"/>
<path d="M {cx - r * 0.78:.1f} {cy + r * 0.52:.1f} A {r * 0.94:.1f} {r * 0.94:.1f} 0 0 0 {cx + r * 0.78:.1f} {cy + r * 0.52:.1f}" fill="none" stroke="#F4FDFF" stroke-opacity="0.7" stroke-width="{7 * K:.1f}" stroke-linecap="round" filter="url(#{u}soft4)"/>
<ellipse cx="{cx}" cy="{cy - r * 0.5:.1f}" rx="{r * 0.68:.1f}" ry="{r * 0.42:.1f}" fill="url(#{u}shine)"/>"""
    return svg(defs, body, size)


def native_mark(u, dark=False, size=None):
    b0, b1 = ("#6CCBFF", "#0A6CF0") if not dark else ("#74CDFF", "#0A66E4")
    cx, cy, r = CX, CY, R
    blur = lambda n, s: f'<filter id="{u}{n}" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="{s * K:.1f}"/></filter>'
    defs = f"""
<linearGradient id="{u}disc" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{b0}"/><stop offset="1" stop-color="{b1}"/></linearGradient>
<radialGradient id="{u}edge" cx="0.5" cy="0.5" r="0.5"><stop offset="0.78" stop-color="#fff" stop-opacity="0"/><stop offset="0.97" stop-color="#E6F7FF" stop-opacity="0.22"/><stop offset="1" stop-color="#fff" stop-opacity="0.32"/></radialGradient>
<radialGradient id="{u}pool" cx="0.5" cy="0.98" r="0.62"><stop offset="0" stop-color="#C6F1FF" stop-opacity="0.9"/><stop offset="0.5" stop-color="#9FE2FF" stop-opacity="0.3"/><stop offset="1" stop-color="#9FE2FF" stop-opacity="0"/></radialGradient>
<linearGradient id="{u}spec" x1="0.2" y1="0" x2="0.8" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="1"/><stop offset="0.3" stop-color="#fff" stop-opacity="0"/><stop offset="0.72" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#fff" stop-opacity="0.75"/></linearGradient>
<linearGradient id="{u}lensA" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="{0.8 if not dark else 0.62}"/><stop offset="0.5" stop-color="#fff" stop-opacity="0.24"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
<linearGradient id="{u}lensEdge" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.9"/><stop offset="0.35" stop-color="#fff" stop-opacity="0"/></linearGradient>
{shadow_filter(u, dark)}{blur("b8", 8)}{blur("b10", 10)}{blur("b3", 3)}
<clipPath id="{u}dc"><circle cx="{cx}" cy="{cy}" r="{r}"/></clipPath>"""
    ly, lrx, lry = cy - r * 0.44, r * 0.58, r * 0.31
    body = f"""<g filter="url(#{u}drop)"><circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}disc)"/></g>
<g clip-path="url(#{u}dc)">
<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}pool)"/>
<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}edge)"/>
<ellipse cx="{cx}" cy="{ly:.1f}" rx="{lrx:.1f}" ry="{lry:.1f}" fill="url(#{u}lensA)" filter="url(#{u}b10)"/>
<ellipse cx="{cx}" cy="{ly:.1f}" rx="{lrx - 6 * K:.1f}" ry="{lry - 6 * K:.1f}" fill="none" stroke="url(#{u}lensEdge)" stroke-width="{5 * K:.1f}" filter="url(#{u}b3)" opacity="0.8"/>
<circle cx="{cx}" cy="{cy}" r="{r - 7 * K:.1f}" fill="none" stroke="url(#{u}spec)" stroke-width="{18 * K:.1f}" filter="url(#{u}b8)" opacity="0.9"/>
<circle cx="{cx}" cy="{cy}" r="{r - 3 * K:.1f}" fill="none" stroke="url(#{u}spec)" stroke-width="{6 * K:.1f}"/>
</g>"""
    return svg(defs, body, size)


def sky_mark(u, dark=False, size=None):
    gel = ("#0A4DB0", "#3AA8F2", "#A8E4FF") if dark else ("#0B55C4", "#36ABF3", "#BDEEFF")
    cx, cy, r = CX, CY, R
    defs = f"""
<radialGradient id="{u}gel" cx="0.5" cy="0.92" r="0.95" fx="0.5" fy="0.98"><stop offset="0" stop-color="{gel[2]}"/><stop offset="0.42" stop-color="{gel[1]}"/><stop offset="1" stop-color="{gel[0]}"/></radialGradient>
<radialGradient id="{u}caustic" cx="0.5" cy="1" r="0.55"><stop offset="0" stop-color="#F0FCFF" stop-opacity="0.9"/><stop offset="1" stop-color="#C8F2FF" stop-opacity="0"/></radialGradient>
<linearGradient id="{u}shine" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.96"/><stop offset="0.55" stop-color="#fff" stop-opacity="0.45"/><stop offset="1" stop-color="#fff" stop-opacity="0.04"/></linearGradient>
<linearGradient id="{u}rim" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.75"/><stop offset="1" stop-color="#fff" stop-opacity="0.45"/></linearGradient>
{shadow_filter(u, dark)}"""
    body = f"""<g filter="url(#{u}drop)"><circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}gel)"/></g>
<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{u}caustic)"/>
<circle cx="{cx}" cy="{cy}" r="{r - 2.5 * K:.1f}" fill="none" stroke="url(#{u}rim)" stroke-width="{5 * K:.1f}"/>
<ellipse cx="{cx}" cy="{cy - r * 0.5:.0f}" rx="{r * 0.68:.0f}" ry="{r * 0.42:.0f}" fill="url(#{u}shine)"/>"""
    return svg(defs, body, size)


MARKS = [(t, m, f) for t, f in (("aqua", aqua_mark), ("native", native_mark), ("sky", sky_mark))
         for m, f in (("light", lambda u, s=None, f=f: f(u, False, s)), ("dark", lambda u, s=None, f=f: f(u, True, s)))]
