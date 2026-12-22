#!/usr/bin/env python3
"""Fabrique BattlePlayerAIModule.lub : le bytecode d'origine est inséré dans le modèle compilé.
Usage : make_wrapper.py original.lub sortie.lub [modele.luac]
Le modèle (ai-patch/wrapper.luac) est produit par `python3 tools/build_template.py` ou par la CI."""
import sys, struct, pathlib

MARK = b"<<DQ3BL-ORIGINAL-MODULE>>"

def embed(template: bytes, original: bytes) -> bytes:
    if template.count(MARK + b"\0") != 1:
        raise ValueError("marqueur introuvable dans le modèle")
    if original[:5] != b"\x1bLua\x51":
        raise ValueError("le fichier d'origine n'est pas du bytecode Lua 5.1")
    pos = template.index(MARK + b"\0")
    if struct.unpack_from("<Q", template, pos - 8)[0] != len(MARK) + 1:
        raise ValueError("format de constante inattendu (Lua 5.1, size_t 8 octets requis)")
    new = struct.pack("<Q", len(original) + 1) + original + b"\0"
    return template[: pos - 8] + new + template[pos + len(MARK) + 1 :]

if __name__ == "__main__":
    here = pathlib.Path(__file__).resolve().parent.parent / "ai-patch"
    src, dst = sys.argv[1:3]
    tpl = pathlib.Path(sys.argv[3] if len(sys.argv) > 3 else here / "wrapper.luac").read_bytes()
    pathlib.Path(dst).write_bytes(embed(tpl, pathlib.Path(src).read_bytes()))
