import subprocess, os, tempfile, sys
def render(svg, out, w, h=None, scale=1, bg="transparent"):
    h = h or w
    html = f'<!doctype html><html><head><style>html,body{{margin:0;padding:0;background:{bg};overflow:hidden}}body>svg{{display:block;width:{w}px;height:{h}px}}</style></head><body>{svg}</body></html>'
    fd, path = tempfile.mkstemp(suffix=".html", dir="/tmp")
    os.write(fd, html.encode()); os.close(fd)
    subprocess.run(["google-chrome", "--headless=new", "--no-sandbox", "--disable-gpu", "--hide-scrollbars",
                    f"--window-size={w},{h}", f"--force-device-scale-factor={scale}", "--default-background-color=00000000",
                    f"--screenshot={out}", path], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    os.remove(path)
