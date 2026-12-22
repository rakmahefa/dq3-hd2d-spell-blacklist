// Le JS et le Python doivent produire exactement le même fichier.
const fs = require("fs"), cp = require("child_process"), os = require("os"), path = require("path");
const W = require("../site/wrapper.js");
const root = path.join(__dirname, "..");
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "w-"));
cp.execFileSync("luac5.1", ["-o", path.join(tmp, "f.lub"), path.join(root, "tests/fixtures/fake_module.lua")]);
cp.execFileSync("python3", [path.join(root, "tools/make_wrapper.py"), path.join(tmp, "f.lub"), path.join(tmp, "py.lub")]);
const js = W.embed(new Uint8Array(fs.readFileSync(path.join(root, "ai-patch/wrapper.luac"))), new Uint8Array(fs.readFileSync(path.join(tmp, "f.lub"))));
const same = Buffer.compare(Buffer.from(js), fs.readFileSync(path.join(tmp, "py.lub"))) === 0;
console.log((same ? "ok   " : "ECHEC ") + "JS et Python produisent le même fichier");
let rejected = false; try { W.embed(new Uint8Array(fs.readFileSync(path.join(root, "ai-patch/wrapper.luac"))), new Uint8Array([1, 2, 3, 4, 5])); } catch (e) { rejected = true; }
console.log((rejected ? "ok   " : "ECHEC ") + "un fichier qui n'est pas du Lua 5.1 est refusé");
fs.writeFileSync(path.join(tmp, "js.lub"), js);
const T = fs.mkdtempSync(path.join(os.tmpdir(), "wt-"));
const r = cp.spawnSync("lua5.1", [path.join(root, "tests/ai_test.lua"), path.join(tmp, "js.lub")], { cwd: T });
console.log((r.status === 0 ? "ok   " : "ECHEC ") + "le fichier fabriqué en JS passe les tests Lua");
process.exit(same && rejected && r.status === 0 ? 0 : 1);
