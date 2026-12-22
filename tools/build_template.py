#!/usr/bin/env python3
"""Compose ai-patch/wrapper.lua + core.lua puis compile avec luac5.1 -> ai-patch/wrapper.luac"""
import pathlib, subprocess, sys
root = pathlib.Path(__file__).resolve().parent.parent / "ai-patch"
src = (root / "wrapper.lua").read_text().replace("--CORE--", (root / "core.lua").read_text())
out = root / "build"
out.mkdir(exist_ok=True)
(out / "wrapper_full.lua").write_text(src)
# chemin relatif => nom de source identique partout (sortie reproductible)
subprocess.check_call(["luac5.1", "-o", "../wrapper.luac", "wrapper_full.lua"], cwd=out)
print("ai-patch/wrapper.luac écrit")
