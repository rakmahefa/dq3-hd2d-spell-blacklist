#!/usr/bin/env bash
# Lance tous les tests. Variables : REPAK=chemin de repak (sinon cherché dans le PATH)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
REPAK="${REPAK:-$(command -v repak)}"; W="$(mktemp -d)"
step() { echo; echo "=== $1"; }
step "Lua : enveloppe et mode décompilation"; bash tests/run_ai_tests.sh
step "Lua : mod UE4SS (simulation, mode rapide)"; (mkdir -p "$W/mod" && cd "$W/mod" && lua5.1 "$ROOT/tests/mod_test.lua" "$ROOT" fast)
step "Lua : mod UE4SS (simulation, repli sur la recherche complète)"; (mkdir -p "$W/mod2" && cd "$W/mod2" && lua5.1 "$ROOT/tests/mod_test.lua" "$ROOT" slow)
step "Lua : syntaxe"; for f in mod/main.lua ai-patch/core.lua ai-patch/wrapper.lua; do luac5.1 -p "$f"; echo "ok   $f"; done
step "Modèle compilé à jour"; python3 tools/build_template.py >/dev/null; git diff --exit-code -- ai-patch/wrapper.luac >/dev/null && echo "ok   wrapper.luac correspond aux sources"
step "Pak : lecteur et écrivain"; python3 tests/make_fixtures.py "$W/fx" "$REPAK" >/dev/null; node tests/pak_test.js "$W/fx" "$REPAK"
step "Insertion JS = Python"; node tests/wrapper_test.js
step "Page web (faux DOM, faux jeu)"
python3 tests/make_game_fixture.py "$W/game" >/dev/null; node tests/richtext_test.js "$W/game"; "$REPAK" pack --version V11 "$W/game" "$W/fake_game.pak" >/dev/null
node tests/site_test.js "$W/fake_game.pak"
echo; echo "TOUS LES TESTS PASSENT"
