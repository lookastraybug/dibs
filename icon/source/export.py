import sys, os, json, struct, shutil
sys.path.insert(0, '.')
import aqua, aqua_menu
from render import render

OUT = sys.argv[1]
shutil.rmtree(OUT, ignore_errors=True)
icon = f"{OUT}/Dibs.icon"; assets = f"{icon}/Assets"
os.makedirs(assets); os.makedirs(f"{OUT}/Dibs.iconset"); os.makedirs(f"{OUT}/menubar"); os.makedirs(f"{OUT}/source", exist_ok=True)

# 1. Icon Composer layers, full bleed, 1024
for dark in (False, True):
    sfx = "-dark" if dark else ""
    for which in ("background", "shadow", "gel"):
        render(aqua.layer(f"L{which}{sfx}", which, dark), f"{assets}/{which}{sfx}.png", 1024)
render(aqua.layer("Lshine", "shine"), f"{assets}/shine.png", 1024)

def spec(light, dark):
    return [{"value": light}, {"appearance": "dark", "value": dark}]

flat = {"shadow": {"kind": "none", "opacity": 0.5}, "specular": False, "translucency": {"enabled": False, "value": 0.5}, "blur-material": None}
doc = {
    "fill-specializations": spec({"solid": "srgb:0.93333,0.94118,0.95686,1.00000"}, {"solid": "srgb:0.15294,0.15686,0.16863,1.00000"}),
    "groups": [
        {"name": "Gel", "layers": [
            {"name": "shine", "image-name": "shine.png", "glass": False},
            {"name": "gel", "image-name-specializations": spec("gel.png", "gel-dark.png"), "glass": False},
        ], **flat},
        {"name": "Shadow", "layers": [
            {"name": "shadow", "image-name-specializations": spec("shadow.png", "shadow-dark.png"), "glass": False},
        ], **flat},
        {"name": "Pinstripes", "layers": [
            {"name": "pinstripes", "image-name-specializations": spec("background.png", "background-dark.png"), "glass": False},
        ], **flat},
    ],
    "supported-platforms": {"squares": ["macOS"]},
}
json.dump(doc, open(f"{icon}/icon.json", "w"), indent=2)

# 2. Full-bleed squares (what macOS 26 masks itself)
render(aqua.full("F", False), f"{OUT}/Dibs-1024.png", 1024)
render(aqua.full("Fd", True), f"{OUT}/Dibs-1024-dark.png", 1024)

# 3. Pre-masked iconset and .icns (Big Sur grid: 824 body inside 1024), hand-drawn 16 and 32
def masked(px):
    if px <= 32:
        return aqua.small(f"S{px}", px)
    period = max(16, round(2 * 1024 / (px * 0.805)))
    return aqua.full(f"M{px}", False, period=period, masked=True)
sizes = {}
for px in (16, 32, 64, 128, 256, 512, 1024):
    path = f"/tmp/dibs-masked-{px}.png"
    render(masked(px), path, px)
    sizes[px] = path
names = [("icon_16x16.png", 16), ("icon_16x16@2x.png", 32), ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
         ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256), ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
         ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024)]
for n, px in names:
    shutil.copy(sizes[px], f"{OUT}/Dibs.iconset/{n}")
chunks = [(b"icp4", 16), (b"icp5", 32), (b"icp6", 64), (b"ic07", 128), (b"ic08", 256), (b"ic09", 512), (b"ic10", 1024),
          (b"ic11", 32), (b"ic12", 64), (b"ic13", 256), (b"ic14", 512)]
body = b""
for t, px in chunks:
    data = open(sizes[px], "rb").read()
    body += t + struct.pack(">I", len(data) + 8) + data
open(f"{OUT}/Dibs.icns", "wb").write(b"icns" + struct.pack(">I", len(body) + 8) + body)

# 4. Menu bar glyphs: SVG plus PNG at 1x and 2x. "Template" in the name makes NSImage treat it as a template.
for name, fn, template, _ in aqua_menu.GLYPHS:
    base = f"DibsMenu{name}{'Template' if template else ''}"
    s = fn(f"g{name}")
    open(f"{OUT}/menubar/{base}.svg", "w").write(s)
    render(s, f"{OUT}/menubar/{base}.png", 18)
    render(s, f"{OUT}/menubar/{base}@2x.png", 18, scale=2)

# 5. Sources
for f in ("aqua.py", "aqua_menu.py", "gen.py", "render.py", "export.py"):
    shutil.copy(f, f"{OUT}/source/{f}")
print("done")
