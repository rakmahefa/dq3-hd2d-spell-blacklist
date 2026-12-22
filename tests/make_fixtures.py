#!/usr/bin/env python3
"""Fabrique des paks de test (aucun contenu du jeu).
Usage : make_fixtures.py dossier_sortie chemin_repak
 - plain_v11 / zlib_v11 : écrits par repak (référence fiable)
 - enc_v8b : index ET fichiers chiffrés (écrit ici, relu par repak pour validation)
 - encindex_v11 : paks repak dont l'index est chiffré après coup
"""
import os, struct, subprocess, sys, hashlib, json
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes

out, repak = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
KEY = bytes(range(1, 33))
KEYHEX = "0x" + KEY.hex()

def aes(data):
    data += b"\0" * (-len(data) % 16)
    e = Cipher(algorithms.AES(KEY), modes.ECB()).encryptor()
    return e.update(data) + e.finalize()

def fstr(s):
    b = s.encode("latin1") + b"\0"
    return struct.pack("<i", len(b)) + b

# --- fichiers sources ---
src = os.path.join(out, "src"); files = {
    "Game/Content/Dir/a.bin": os.urandom(5000) + b"A" * 20000,
    "Game/Content/Dir/b.txt": ("héllo ".encode() * 500),
    "Game/Content/c.bin": b"x" * 70000,
    "Game/Content/Nicola/Data/Deep/d.dat": os.urandom(37),
}
for p, d in files.items():
    fp = os.path.join(src, p); os.makedirs(os.path.dirname(fp), exist_ok=True); open(fp, "wb").write(d)
json.dump({p: hashlib.sha256(d).hexdigest() for p, d in files.items()}, open(os.path.join(out, "expected.json"), "w"))
open(os.path.join(out, "key.txt"), "w").write(KEYHEX)

def repak_pack(version, name, *extra):
    subprocess.check_call([repak, "pack", "--version", version, *extra, src, os.path.join(out, name)], stdout=subprocess.DEVNULL)

repak_pack("V11", "plain_v11.pak")
repak_pack("V11", "zlib_v11.pak", "--compression", "Zlib")
repak_pack("V8B", "zlib_v8b.pak", "--compression", "Zlib")

# --- V8B chiffré (index + données) ---
def record(offset, size, usize, encrypted):
    return struct.pack("<QQQI", offset, size, usize, 0) + b"\0" * 20 + bytes([1 if encrypted else 0]) + struct.pack("<I", 0)
body, index = b"", fstr("../../../") + struct.pack("<I", len(files))
for p, d in files.items():
    off = len(body)
    body += record(0, len(d), len(d), True) + aes(d)
    index += fstr(p) + record(off, len(d), len(d), True)
enc_index = aes(index)
footer = b"\0" * 16 + b"\1" + struct.pack("<IIQQ", 0x5A6F12E1, 8, len(body), len(enc_index)) + b"\0" * 20 + b"\0" * 160
open(os.path.join(out, "enc_v8b.pak"), "wb").write(body + enc_index + footer)

# --- V11 : index chiffré après coup ---
for name in ("plain_v11", "zlib_v11"):
    raw = open(os.path.join(out, name + ".pak"), "rb").read()
    foot = raw[-221:]
    idx_off, idx_size = struct.unpack_from("<QQ", foot, 16 + 1 + 8)
    prim = bytearray(raw[idx_off: idx_off + idx_size])
    p = 0
    n = struct.unpack_from("<i", prim, p)[0]; p += 4 + n          # point de montage
    p += 4 + 8                                                     # nombre d'entrées + graine
    regions = []
    for _ in range(2):                                             # index de hachage, index de dossiers
        has = struct.unpack_from("<I", prim, p)[0]; p += 4
        if has:
            off, size = struct.unpack_from("<QQ", prim, p)
            regions.append((p, off, size)); p += 16 + 20
    data_end = min([o for _, o, _ in regions] + [idx_off])
    new, patched = bytearray(raw[:data_end]), bytearray(prim)
    for pos, off, size in regions:
        chunk = aes(raw[off: off + size])
        struct.pack_into("<QQ", patched, pos, len(new), len(chunk)); new += chunk
    enc_prim = aes(bytes(patched)); new_idx_off = len(new); new += enc_prim
    nf = bytearray(foot); nf[16] = 1
    struct.pack_into("<QQ", nf, 16 + 1 + 8, new_idx_off, len(enc_prim))
    open(os.path.join(out, "encindex_" + name.split("_")[0] + "_v11.pak"), "wb").write(bytes(new) + bytes(nf))
print("fixtures dans", out)
