#!/usr/bin/env python3
"""From the art sources of a round of the wide dungeons to the game's files (R112).

    python3 bake.py <folder of the round: rock/ floor/ things/ all/> <the game's folder>

writes  game/art/deep/       the pictures (as they are, no dot changed), pieces.json + pieces.bin (every small thing), tones1.png tones2.png (the colours of
                             the finished picture: the art's lens folded into a table of 64 x 64 x 64, slices of blue under each other)
        game/view3d/deep/    the shaders
        ../made_of.json      (beside src/) which source files, by md5, the present files come from: a changed line there means "the port is older than the art"
What the game says in its own GDScript (the rules for laying stones, floor, things) is NOT made here: made_of.json lists those sources too ("by hand").
Only Python's own library is needed. After it: godot --headless --path game --import.
"""
import gzip, hashlib, json, re, struct, sys, zlib
from pathlib import Path

HERE = Path(__file__).resolve().parent
PICTURES = {  # game file: (source, small versions of it for far away)
    **{f"stones{m}.png": (f"rock/atlas{m}.png", True) for m in (1, 2)}, **{f"stones{m}_n.png": (f"rock/atlas{m}_n.png", False) for m in (1, 2)},
    **{f"relief{m}.png": (f"rock/relief{m}.png", False) for m in (1, 2)},
    **{f"top{m}.png": (f"all/top{m}.png", True) for m in (1, 2)}, **{f"top{m}_n.png": (f"all/top{m}_n.png", False) for m in (1, 2)},
    **{f"raw{m}.png": (f"all/raw{m}.png", True) for m in (1, 2)}, **{f"raw{m}_n.png": (f"all/raw{m}_n.png", False) for m in (1, 2)},
    **{f"far{m}.png": (f"all/far{m}.png", False) for m in (1, 2)},
    **{f"pave{m}_{k}.png": (f"floor/pave{m}_{k}.png", False) for m in (1, 2) for k in "cso"},
    "earth.png": ("floor/earth.png", False), "dice.png": ("floor/noise.png", False), "footing.png": ("floor/stone.png", False),
    "things.png": ("things/things.png", False), "things_n.png": ("things/things_n.png", False),
}
SHADERS = {  # game file: (source, what it is)
    "rock.gdshader": ("all/rock.gdshader", "A wide dungeon's rock (DeepRock): hewn stones and broken faces, and the tops, which sink into the dark away from the floors."),
    "cut.gdshader": ("all/cut.gdshader", "Ore, rubble, the arch of the stairs and cracks: pictures with a cut-out shape on a wide dungeon's rock (DeepRock)."),
    "shade.gdshader": ("rock/shade.gdshader", "The dark along the foot of a wide dungeon's walls (DeepRock), in whole dots. UV.x = 0 at the wall, 1 at its end."),
    "glint.gdshader": ("rock/glint.gdshader", "A spark on ore: a cross of whole dots. INSTANCE_CUSTOM = phase, light of the wall lamps there, rhythm."),
    "day.gdshader": ("rock/day.gdshader", "The day at the top of a wide dungeon's stairs."),
    "shaft.gdshader": ("rock/shaft.gdshader", "The light that falls down a wide dungeon's stairs."),
    "ground.gdshader": ("floor/ground.gdshader", "A wide dungeon's floor (DeepFloor) by world place: paving, earth, moss, ash, sick skin, water, from two small pictures of the grid (ask, more)."),
    "small.gdshader": ("floor/solid.gdshader", "The footing under a wide dungeon's walls and what lies about (DeepFloor). UV2.x > 0 = worked stone."),
    "things.gdshader": ("all/things.gdshader", "What stands in a wide dungeon (DeepThings). COLOR.rgb = painted shade / 2, COLOR.a = 0: a carved picture, each dot with its own normal; UV2.x = sway, UV2.y = glow."),
    "flame.gdshader": ("things/flame.gdshader", "All fires of a wide dungeon (DeepAir). UV = corner, UV2 = size, phase; COLOR.r = 0 a torch, .5 a candle, 1 the shrine's red."),
    "halo.gdshader": ("things/halo.gdshader", "Soft air round every flame (DeepAir). UV2 = size, phase; COLOR = tint, its strength in a."),
    "paint.gdshader": ("things/paint.gdshader", "Painted light and shade over a wide dungeon's stones (DeepAir): it multiplies. UV2 = strength, sort (DeepAir.Paint)."),
    "dust.gdshader": ("things/dust.gdshader", "Motes in the light of a lamp or over sick ground (DeepAir). UV2 = seed, sort (0 dust, 1 spore)."),
    "far.gdshader": ("all/far.gdshader", "Dark teeth of rock at the near edge of a wide dungeon's floors (DeepTeeth)."),
    "warn.gdshader": ("all/warn.gdshader", "What a fight writes on a wide dungeon's floor (DeepWarn). INSTANCE_CUSTOM = shape (DeepWarn.Shape), filled 0..1, size, second size; COLOR = way (rg), length, strength."),
}
INCLUDES = {"dots.gdshaderinc": "rock/dots.gdshaderinc", "fire.gdshaderinc": "all/fire.gdshaderinc"}
BY_HAND = ["plan/grid.gd", "rock/part.gd", "floor/part.gd", "things/part.gd", "all/part.gd", "all/hours.json", "all/mk.py", "rock/atlas.json"]
LUMA = (.2126, .7152, .0722)


def md5(p): return hashlib.md5(p.read_bytes()).hexdigest()


def settings(png, small):
    """Exactly the dots of the file: no compression, no invented colour under alpha 0, never remade for a video card's own format."""
    uid = ""
    old = png.with_name(png.name + ".import")
    if old.exists():
        m = re.search(r'^uid=.*$', old.read_text(), re.M)
        uid = m.group(0) + "\n" if m else ""
    old.write_text(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n{uid}\n[params]\n\ncompress/mode=0\nmipmaps/generate={str(small).lower()}\nprocess/fix_alpha_border=false\ndetect_3d/compress_to=0\n')


def picture_type(b):
    kind = b[25]
    assert b[:8] == b"\x89PNG\r\n\x1a\n" and b[24] == 8 and kind in (0, 2, 3, 4, 6), "an 8 bit PNG"


def pieces(src, out):
    """things.mesh and small.mesh (a line of json, then raw arrays) as one list of corners each, without an index: place, normal, uv, uv2 (sway, glow), colour as four floats."""
    data, said = bytearray(), {}
    for sort, mesh, info in (("things", "things/things.mesh", "things/things.json"), ("floor", "floor/small.mesh", "floor/small.json")):
        more = json.loads((src / info).read_text())
        with open(src / mesh, "rb") as f:
            for s in json.loads(f.readline()):
                a = {k: f.read(n) for k, n in s["arrays"].items()}
                n = len(a["v"]) // 12
                order = struct.unpack(f"<{len(a['i']) // 4}i", a["i"]) if "i" in a else range(n)
                e = {"at": len(data), "n": len(order)}
                for k, size, none in (("v", 12, None), ("n", 12, None), ("uv", 8, bytes(8)), ("uv2", 8, bytes(8)), ("c", 16, struct.pack("<4f", 1, 1, 1, 1))):
                    b = a.get(k)
                    data += b"".join(b[i * size:i * size + size] if b else none for i in order)
                m = more.get(s["name"])
                if sort == "things": e.update({k: v for k, v in m.items() if k != "tris"})
                elif m: e["high"] = m[1]
                said[f"{sort}/{s['name']}"] = e
    (out / "pieces.bin").write_bytes(gzip.compress(bytes(data), 9, mtime=0))
    (out / "pieces.json").write_text(json.dumps({"bytes": len(data), "pieces": said}, separators=(",", ":")) + "\n")


def tones(look):
    """things/lens.gdshader without its corners and its fringe, for every colour of a 64 x 64 x 64 table."""
    a = look["lens_args"]
    step = lambda lo, hi, x: (lambda q: q * q * (3 - 2 * q))(min(max((x - lo) / (hi - lo), 0.), 1.))
    dot = lambda c: sum(x * y for x, y in zip(c, LUMA))
    lo, hi = a.get("step_", (.10, .42))
    out = bytearray()
    for b in range(64):
        for g in range(64):
            for r in range(64):
                c = [(v + .5) / 64 for v in (r, g, b)]
                y = dot(c)
                c = [y + (v - y) * a.get("vivid", 1) for v in c]
                lit = step(lo, hi, y)
                plain = 1 - step(.25, .62, (max(c) - min(c)) / max(max(c), .02))
                for tone, k in ((a["cool"], (1 - lit) * (.35 + .65 * plain)), (a["warm"], lit * plain)):
                    k *= tone[3]
                    c = [v * (1 - k) + y * t / dot(tone[:3]) * k for v, t in zip(c, tone)]
                out += bytes(round(min(max(v, 0.), 1.) * 255) for v in c)
    return bytes(out)


def png(rgb, w, h):
    part = lambda k, d: struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    rows = b"".join(b"\0" + rgb[y * w * 3:(y + 1) * w * 3] for y in range(h))
    return b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + part(b"IDAT", zlib.compress(rows, 9)) + part(b"IEND", b"")


WATER = (
    ('c = vec3(0.012, 0.011, 0.016);',
     'c = mix(c * vec3(0.24, 0.31, 0.36), vec3(0.010, 0.013, 0.019), 0.25 + 0.65 * smoothstep(0.66, 0.92, p));    // shallow at its edge: the stones are seen through it'),
    ('EMISSION = mix(vec3(0.0030, 0.0026, 0.0038), vec3(0.0125, 0.0108, 0.0140), smoothstep(0.40, 0.75, band) * smoothstep(0.80, 0.68, p));    // black, with a breath of the walls on it',
     'EMISSION = mix(vec3(0.0022, 0.0030, 0.0042), vec3(0.0085, 0.0115, 0.0150), smoothstep(0.45, 0.80, band) * smoothstep(0.85, 0.68, p));    // a breath of the walls on it'),
    ("if (p < 0.675 && n.r > 0.40) { c = vec3(0.14, 0.13, 0.15); EMISSION = vec3(0.010, 0.009, 0.012); }    // the water's skin at its rim",
     "if (p < 0.675 && n.r > 0.40) { c = vec3(0.12, 0.14, 0.16); EMISSION = vec3(0.007, 0.009, 0.012); }    // the water's skin at its rim"),
    ("if (wet > 0.5 && !LIGHT_IS_DIRECTIONAL) {    // black water gives a lamp back in broken dashes, thickest where the lamp's mirror image would stand: drawn, not reckoned",
     "if (wet > 0.5 && !LIGHT_IS_DIRECTIONAL) {    // the water gives a lamp back in broken dashes, thickest where the lamp's mirror image would stand: drawn, not reckoned"),
    ('float dash = texelFetch(dice, ivec2(mod(vec2(floor((q.x + sin(q.y * 0.9 + TIME * 0.8) * 3.0) / 2.5), q.y * 11.0), 512.0)), 0).r;',
     'float dash = texelFetch(dice, ivec2(mod(vec2(floor((q.x + sin(floor(q.y / 2.0) * 1.7 + TIME * 0.8) * 3.0) / 3.5), floor(q.y / 2.0) * 11.0), 512.0)), 0).r;'),
    ('DIFFUSE_LIGHT += (0.10 * exp(-side * side * 2.2 - up * up * 1.2) + on * (0.08 + 0.26 * near)) * min(ATTENUATION, 0.5) * LIGHT_COLOR / PI * 0.55 / ALBEDO;',
     'DIFFUSE_LIGHT += (0.07 * exp(-side * side * 2.2 - up * up * 1.2) + on * 0.16 * near) * min(ATTENUATION, 0.5) * LIGHT_COLOR / PI * 0.55 / ALBEDO;'),
)

# The holes for whoever stands behind go by the way the camera looks (MapCam.yaw), not by the map's south: name -> the line the include stands before, and
# what is told anew.
LOOK = {
    "things.gdshader": ("global uniform float shine;", (
        ("if (at.z < folk[i].y + 0.25 || at.y < 0.35) { continue; }", "vec2 near = by_look(at.xz - folk[i].xy);\n\t\tif (near.y < 0.25 || at.y < 0.35) { continue; }"),
        ("vec3 p = at + (at - eye) * (at.z - folk[i].y) / (eye.z - at.z);", "vec3 p = at + (at - eye) * near.y / by_look(eye.xz - at.xz).y;"),
        ("vec2((p.x - folk[i].x) / folk[i].z,", "vec2(by_look(p.xz - folk[i].xy).x / folk[i].z,"))),
}
# What is drawn in the rock over the stairs opens about people behind it (gate.gdshaderinc, the game's own): name -> the line its include stands before.
GATED = {
    "rock.gdshader": "uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_enable;",
    "cut.gdshader": "uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;",
    "day.gdshader": "void fragment() {", "shaft.gdshader": "void fragment() {",
}


def gated(text, name):
    if name == "rock.gdshader":  # the round had it for this one alone, and for a camera in the south
        text, n = re.subn(r"^uniform (?:vec4 gate|vec4 folk|int many)\b.*\n", "", text, flags=re.M)
        text, k = re.subn(r"^\tif \(at\.x > gate\.x.*?^\t}\n", "", text, flags=re.M | re.S)
        assert (n, k) == (3, 1), (n, k)
    if "varying vec3 at;" not in text:
        text = text.replace("void fragment() {", "varying vec3 at;\nvoid vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }\nvoid fragment() {", 1)
        assert text.count("void vertex()") == 1, name
    before = GATED[name] if GATED[name] != "void fragment() {" else "varying vec3 at;"
    assert text.count("\n" + before + "\n") == 1, name
    text = text.replace("\n" + before + "\n", '\n#include "res://view3d/deep/gate.gdshaderinc"\n' + before + "\n")
    opens = "gate_open" if name == "rock.gdshader" else "arch_open"
    return text.replace("void fragment() {\n", "void fragment() {\n\tif (%s(at, CAMERA_POSITION_WORLD)) { discard; }\n" % opens, 1)


def shader(text, says, name):
    text = re.sub(r"^global uniform float bench_time;.*\n", "", text, flags=re.M)
    text = text.replace("bench_time", "TIME")
    text = re.sub(r'#include "res://m/cave/\w+/(\w+\.gdshaderinc)"', r'#include "res://view3d/deep/\1"', text)
    out, head = [], True
    for line in text.split("\n"):
        if head and line.startswith("//"): continue  # the round's own header; ours stands instead
        if line.startswith("render_mode"):
            out += [line, "// " + says] if says else [line]
            continue
        if line.startswith(("void ", "vec4 ", "vec3 ", "uniform ", "varying ", "global ")): head = False
        out.append(line)
    if name == "things.gdshader":  # the shrine and the pillars flash when they are hit
        i = next(i for i, l in enumerate(out) if l.startswith("varying "))
        out.insert(i, "instance uniform vec3 tint = vec3(1.0);")
        assert sum("ALBEDO = c.rgb * COLOR.rgb * 2.0;" in l for l in out) == 1
        out = [l.replace("ALBEDO = c.rgb * COLOR.rgb * 2.0;", "ALBEDO = c.rgb * COLOR.rgb * 2.0 * tint;") for l in out]
    if name == "warn.gdshader":  # who runs along a lane hits as far before and behind him as aside: round ends
        for old, new in (("float w = c_.z * 32.0;", "float w = c_.z * 32.0;\n\t\t\t\tfloat round_ = step(0.5, c_.w);\n\t\t\t\tif (round_ > 0.5) { v = length(vec2(u - clamp(u, 0.0, L), v)); in_ = 1.0; done = step(u + w, fill * (L + w * 2.0)); }"),
                         ("(step(abs(u - L), 1.0))", "step(abs(u - L), 1.0) * (1.0 - round_)")):
            assert sum(old in l for l in out) == 1, old
            out = [l.replace(old, new) for l in out]
    if name == "ground.gdshader":  # shallower water, through which the stones are seen: black, it looked like a hole
        for old, new in WATER:
            assert sum(l.strip() == old for l in out) == 1, old
            out = [l.replace(old, new) if l.strip() == old else l for l in out]
    if name in LOOK:
        before, news = LOOK[name]
        out.insert(out.index(before), '#include "res://view3d/by_look.gdshaderinc"')
        for old, new in news:
            assert sum(old in l for l in out) == 1, old
            out = [l.replace(old, new) for l in out]
    if name in GATED: out = gated("\n".join(out), name).split("\n")
    if not says: out = [f"// Shared by the wide dungeons' shaders ({name})."] + out
    text = "\n".join(out)
    if name == "fire.gdshaderinc": text = re.sub(r"\btint\b", "warmth", text)  # things.gdshader's is another one
    text = re.sub(r"[ \t]*// (?=[^\n]*(?:\bdg\d|\.py\b|cave/|part\.gd|my own))[^\n]*", "", text)  # words about the round's own files
    assert "res://m/" not in text and "bench" not in text, name
    return text.rstrip("\n") + "\n"


def main():
    src, game = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
    assert (game / "project.godot").exists(), "the game's folder"
    art, code = game / "art/deep", game / "view3d/deep"
    art.mkdir(exist_ok=True)
    code.mkdir(exist_ok=True)
    used = {}
    for name, (f, small) in PICTURES.items():
        b = (src / f).read_bytes()
        picture_type(b)
        (art / name).write_bytes(b)
        settings(art / name, small)
        used[f] = md5(src / f)
    pieces(src, art)
    looks = json.loads((src / "all/hours.json").read_text())
    for m in "12":
        (art / f"tones{m}.png").write_bytes(png(tones(looks["d" + m]), 64, 64 * 64))
        settings(art / f"tones{m}.png", False)
    for name, f in INCLUDES.items(): (code / name).write_text(shader((src / f).read_text(), "", name))
    for name, (f, says) in SHADERS.items(): (code / name).write_text(shader((src / f).read_text(), says, name))
    for f in ["things/things.mesh", "things/things.json", "floor/small.mesh", "floor/small.json", *INCLUDES.values(), *(f for f, _ in SHADERS.values())]: used[f] = md5(src / f)
    (HERE.parent / "made_of.json").write_text(json.dumps({"made here": dict(sorted(used.items())), "by hand": {f: md5(src / f) for f in BY_HAND}}, indent=1) + "\n")
    print(f"art {sum(p.stat().st_size for p in art.iterdir()) / 1e6:.1f} MB, {len(SHADERS) + len(INCLUDES)} shaders")


if __name__ == "__main__": main()
