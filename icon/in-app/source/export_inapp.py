import shutil
from render import render
from inapp import VARIANTS
OUT = "export_inapp/in-app"
for name, mode, fn in VARIANTS:
    base = f"DibsIcon-{name}-{mode}"
    px_files = {}
    for px in (128, 256, 512, 1024):
        p = f"/tmp/{base}-{px}px.png"
        render(fn(f"{name[0]}{mode[0]}{px}"), p, px)
        px_files[px] = p
    for pt in (128, 256, 512):
        shutil.copy(px_files[pt], f"{OUT}/{base}-{pt}.png")
        shutil.copy(px_files[pt * 2], f"{OUT}/{base}-{pt}@2x.png")
    open(f"{OUT}/source/{base}.svg", "w").write(fn(f"{name[0]}{mode[0]}"))
for f in ("inapp.py", "gen.py", "retro.py", "render.py", "export_inapp.py"):
    shutil.copy(f, f"{OUT}/source/{f}")
