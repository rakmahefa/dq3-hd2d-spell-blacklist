#!/usr/bin/env bash
# Teste l'enveloppe (modèle compilé + faux module) et le mode décompilation.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; T="$(mktemp -d)"; cd "$T"
python3 "$ROOT/tools/build_template.py" >/dev/null
luac5.1 -o fake.lub "$ROOT/tests/fixtures/fake_module.lua"
echo "== enveloppe"
python3 "$ROOT/tools/make_wrapper.py" fake.lub wrapped.lub
mkdir w && (cd w && lua5.1 "$ROOT/tests/ai_test.lua" ../wrapped.lub)
echo "== mode décompilation"
python3 "$ROOT/tools/patch_ai.py" "$ROOT/tests/fixtures/fake_module.lua" patched.lua
luac5.1 -o patched.lub patched.lua
mkdir d && (cd d && lua5.1 "$ROOT/tests/ai_test.lua" ../patched.lub)
