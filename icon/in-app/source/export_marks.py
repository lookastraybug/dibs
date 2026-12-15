import shutil, os
from render import render
from mark import MARKS
OUT = "export_inapp/in-app"
for t, m, fn in MARKS:
    base = f"DibsMark-{t}-{m}"
    px = {}
    for n in (128, 256, 512, 1024):
        p = f"/tmp/{base}-{n}px.png"; render(fn(f"{t}{m}{n}"), p, n); px[n] = p
    for pt in (128, 256, 512):
        shutil.copy(px[pt], f"{OUT}/{base}-{pt}.png"); shutil.copy(px[pt * 2], f"{OUT}/{base}-{pt}@2x.png")
    open(f"{OUT}/source/{base}.svg", "w").write(fn(f"{t}{m}"))
for f in ("mark.py", "aqua.py", "export_marks.py"):
    shutil.copy(f, f"{OUT}/source/{f}")
