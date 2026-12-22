// Le JS et le Python doivent produire exactement le même fichier, et seule la ligne « i » change.
// Usage : node tests/richtext_test.js dossier_jeu_factice
const fs = require("fs"), cp = require("child_process"), os = require("os"), path = require("path");
const R = require("../site/richtext.js");
const base = path.join(process.argv[2], "Game/Content/Nicola/Data/RichText/RichTextStyleFieldItem");
const ua = new Uint8Array(fs.readFileSync(base + ".uasset")), ue = new Uint8Array(fs.readFileSync(base + ".uexp"));
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "rt-"));
cp.execFileSync("python3", [path.join(__dirname, "../tools/patch_richtext.py"), base + ".uasset", base + ".uexp", path.join(tmp, "py.uexp")]);
const js = R.patch(ua, ue);
let fails = 0;
const check = (l, c) => { console.log((c ? "ok   " : "ECHEC ") + l); if (!c) fails++; };
check("JS et Python produisent le même fichier", Buffer.compare(Buffer.from(js), fs.readFileSync(path.join(tmp, "py.uexp"))) === 0);
check("taille inchangée", js.length === ue.length);
const dv = (u8, o) => new DataView(u8.buffer, u8.byteOffset).getFloat32(o, true);
const oi = R.colorOffset(ua, ue, "i"), ob = R.colorOffset(ua, ue, "b"), od = R.colorOffset(ua, ue, "Default");
check("ligne b : orange brûlé", Math.abs(dv(js, ob) - 0.6) < 1e-6 && Math.abs(dv(js, ob + 4) - 0.09) < 1e-6 && dv(js, ob + 8) === 0);
check("ligne i : jaune", Math.abs(dv(js, oi + 4) - 0.85) < 1e-6 && Math.abs(dv(js, oi + 8) - 0.1) < 1e-6);
check("ligne Default : inchangée", dv(js, od) === 1 && dv(js, od + 4) === 1 && dv(js, od + 8) === 1);
let rejected = false; try { R.patch(ua, ue, { inconnue: [1, 1, 1, 1] }); } catch (e) { rejected = /introuvable/.test(e.message); }
check("ligne inconnue refusée avec un message clair", rejected);
process.exit(fails ? 1 : 0);
