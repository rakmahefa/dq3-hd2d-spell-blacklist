#!/usr/bin/env python3
"""Recolore une ligne de style de texte riche (RichTextStyleFieldItem) en place : aucune taille ne change.
Usage : patch_richtext.py fichier.uasset fichier.uexp sortie.uexp [ligne=i] [r g b a = 1 0.85 0.1 1]"""
import struct, sys

def fstr(b, o):
    n = struct.unpack_from("<i", b, o)[0]; o += 4
    if n > 0: return b[o:o + n - 1].decode("latin1"), o + n
    if n < 0: return b[o:o - 2 * n - 2].decode("utf-16le"), o - 2 * n
    return "", o

def name_table(a):
    if struct.unpack_from("<I", a, 0)[0] != 0x9E2A83C1: raise ValueError("pas un .uasset")
    o = 20; cv = struct.unpack_from("<i", a, o)[0]; o += 4 + cv * 20 + 4
    _, o = fstr(a, o); o += 4
    cnt, off = struct.unpack_from("<ii", a, o); o = off; names = []
    for _ in range(cnt):
        s, o = fstr(a, o); names.append(s); o += 4
    return names

TAGGED = {"TextBlockStyle", "SlateColor", "SlateFontInfo", "RichTextStyleRow"}

def color_offset(uasset, uexp, row_name="i"):
    """Décalage des 16 octets (4 floats) de TextStyle.ColorAndOpacity.SpecifiedColor de la ligne demandée."""
    N, b = name_table(uasset), uexp
    def fname(o):
        i, n = struct.unpack_from("<ii", b, o)
        if not 0 <= i < len(N): raise ValueError("table illisible (format inattendu)")
        return N[i] + (f"_{n - 1}" if n else ""), o + 8
    def props(o):
        d = {}
        while True:
            name, o = fname(o)
            if name == "None": return d, o
            typ, o = fname(o); size = struct.unpack_from("<i", b, o)[0]; o += 8; extra = None
            if typ == "StructProperty": extra, o = fname(o); o += 16
            elif typ in ("ByteProperty", "EnumProperty", "ArrayProperty", "SetProperty"): extra, o = fname(o)
            elif typ == "MapProperty": o += 16
            elif typ == "BoolProperty": o += 1
            o += 1 + 16 * b[o]; end = o + size; val = None
            if typ == "StructProperty" and extra in TAGGED: val, _ = props(o)
            elif typ == "StructProperty" and extra == "LinearColor": val = o
            d[name] = val; o = end
    _, o = props(0); o += 4
    n = struct.unpack_from("<i", b, o)[0]; o += 4
    for _ in range(n):
        key, o = fname(o); row, o = props(o)
        if key == row_name:
            try: return row["TextStyle"]["ColorAndOpacity"]["SpecifiedColor"]
            except (KeyError, TypeError): raise ValueError("la ligne n'a pas de couleur TextStyle.ColorAndOpacity")
    raise ValueError(f"ligne « {row_name} » introuvable")

def patch(uasset, uexp, row="i", rgba=(1.0, 0.85, 0.1, 1.0)):
    off = color_offset(uasset, uexp, row)
    out = bytearray(uexp); struct.pack_into("<4f", out, off, *rgba)
    return bytes(out)

if __name__ == "__main__":
    a, e, out = sys.argv[1:4]
    row = sys.argv[4] if len(sys.argv) > 4 else "i"
    rgba = tuple(float(x) for x in sys.argv[5:9]) if len(sys.argv) >= 9 else (1.0, 0.85, 0.1, 1.0)
    data = patch(open(a, "rb").read(), open(e, "rb").read(), row, rgba)
    open(out, "wb").write(data)
    print(f"ligne « {row} » : couleur {rgba}")
