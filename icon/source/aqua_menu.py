"""Dibs menu bar glyphs, Aqua gel family. 18 x 18 pt. None of them is a microphone.
Template glyphs are black on transparent; macOS tints them. Listening is a small colour gel."""

RING = '<circle cx="9" cy="9" r="6.6" fill="none" stroke="INK" stroke-width="1.5"/>'
DROP = "M2 9a7 7 0 1 0 14 0a7 7 0 1 0 -14 0Z M5.5 5.9a3.5 1.85 0 1 0 7 0a3.5 1.85 0 1 0 -7 0Z"


def svg(body, defs="", size=18):
    return raw(body, defs, size).replace("INK", "#000")


def raw(body, defs="", size=18):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 18 18" width="{size}" height="{size}">'
            f'{"<defs>" + defs + "</defs>" if defs else ""}{body}</svg>')


def ready(u="r"):
    return svg(f'<path d="{DROP}" fill="INK" fill-rule="evenodd"/>')


def listening(u="l"):
    d = f"""<radialGradient id="{u}g" cx="0.5" cy="0.92" r="0.95" fx="0.5" fy="0.98"><stop offset="0" stop-color="#BDEEFF"/><stop offset="0.42" stop-color="#36ABF3"/><stop offset="1" stop-color="#0B55C4"/></radialGradient>
<linearGradient id="{u}s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.95"/><stop offset="1" stop-color="#fff" stop-opacity="0.1"/></linearGradient>"""
    b = f"""<circle cx="9" cy="9" r="7.4" fill="url(#{u}g)"/>
<circle cx="9" cy="9" r="7.05" fill="none" stroke="#0A3F95" stroke-opacity="0.6" stroke-width="0.7"/>
<ellipse cx="9" cy="5.6" rx="4.6" ry="2.9" fill="url(#{u}s)"/>"""
    return svg(b, d)


def off(u="o"):
    d = f'<mask id="{u}m" maskUnits="userSpaceOnUse" x="0" y="0" width="18" height="18"><rect width="18" height="18" fill="#fff"/><line x1="2.2" y1="15.8" x2="15.8" y2="2.2" stroke="#000" stroke-width="4"/></mask>'
    b = f'<g mask="url(#{u}m)">{RING}</g><line x1="3" y1="15" x2="15" y2="3" stroke="INK" stroke-width="1.5" stroke-linecap="round"/>'
    return svg(b, d)


def problem(u="p"):
    d = f'<mask id="{u}m" maskUnits="userSpaceOnUse" x="0" y="0" width="18" height="18"><rect width="18" height="18" fill="#fff"/><circle cx="14.2" cy="14.2" r="5" fill="#000"/></mask>'
    b = (f'<g mask="url(#{u}m)"><path d="{DROP}" fill="INK" fill-rule="evenodd"/></g>'
         '<path d="M12.4 12.4 L16 16 M16 12.4 L12.4 16" stroke="INK" stroke-width="1.4" stroke-linecap="round"/>')
    return svg(b, d)


def busy(u="b"):
    dots = "".join(f'<circle cx="{x}" cy="9" r="1.15" fill="INK"/>' for x in (6, 9, 12))
    return svg(RING + dots)


def download(u="d"):
    return svg(RING + '<path d="M9 5.4 V12.2 M6.4 9.7 L9 12.3 L11.6 9.7" fill="none" stroke="INK" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"/>')


# name, function, is template, app states it stands for
GLYPHS = [
    ("Ready", ready, True, "ready"),
    ("Listening", listening, False, "starting the microphone, listening, recording your voice"),
    ("Busy", busy, True, "loading, checking, typing"),
    ("Download", download, True, "downloading the models"),
    ("Off", off, True, "models or voice not set up, not working"),
    ("Problem", problem, True, "ready, with a problem to show"),
]


def for_page(fn, u, color):
    """The same glyph for an HTML page, drawn in the menu bar text colour."""
    import aqua_menu
    orig = aqua_menu.svg
    aqua_menu.svg = lambda body, defs="", size=18: raw(body, defs, size).replace("INK", "currentColor")
    try:
        s = fn(u)
    finally:
        aqua_menu.svg = orig
    return s.replace("<svg ", f'<svg style="display:block;color:{color}" aria-hidden="true" ', 1)
