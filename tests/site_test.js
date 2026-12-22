// Test d'intégration de la page : faux DOM, faux jeu (tests/make_game_fixture.py), pak plain V11.
// Usage : node tests/site_test.js fake_game.pak
const fs = require("fs"), path = require("path"), vm = require("vm"), cp = require("child_process"), os = require("os");
const site = path.join(__dirname, "..", "site");
const Pak = require("../site/pak.js");
let fails = 0;
const check = (label, cond) => { console.log((cond ? "ok   " : "ECHEC ") + label); if (!cond) fails++; };

const els = {}, saved = [];
const el = (id) => (els[id] ||= { id, value: "", files: [], disabled: false, innerHTML: "", textContent: "", className: "", handlers: {},
  addEventListener(t, f) { this.handlers[t] = f; } });
const document = { getElementById: el, body: { appendChild() {} },
  createElement: () => ({ click() { saved.push({ name: this.download, blob: this.blob }); }, remove() {}, set href(v) { this.blob = v; }, get href() { return this.blob; } }) };
const blobs = new Map();
const ctx = { document, console: { log: console.log, error() {} }, Blob, URL: { createObjectURL: (b) => { const u = "blob:" + blobs.size; blobs.set(u, b); return u; }, revokeObjectURL() {} },
  setTimeout, fetch: async (u) => { const p = path.join(__dirname, "..", "ai-patch", path.basename(u)); return fs.existsSync(p)
    ? { ok: true, arrayBuffer: async () => fs.readFileSync(p).buffer.slice(fs.readFileSync(p).byteOffset) } : { ok: false, status: 404 }; },
  DQ3Pak: Pak, DQ3Tables: require("../site/tables.js"), DQ3Wrapper: require("../site/wrapper.js"), DQ3Richtext: require("../site/richtext.js") };
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(path.join(site, "app.js"), "utf8"), ctx);
const click = async (id) => { await els[id].handlers.click(); await new Promise((r) => setTimeout(r, 50)); };
const text = () => els.status.textContent;
const data = async (name) => new Uint8Array(await blobs.get(saved.filter((s) => s.name === name).pop().blob).arrayBuffer());

(async () => {
  els.yellow = el("yellow"); els.yellow.checked = true; els.pak = el("pak"); els.pak.files = [new File([fs.readFileSync(process.argv[2])], "fake.pak")];
  await click("open");
  check("ouverture : message de succès", els.status.className === "ok" && /Script de l'IA trouvé/.test(text()));
  check("boutons activés, langue TEST proposée", !els.build.disabled && /TEST/.test(els.lang.innerHTML));

  await click("build");
  check("construction : pak téléchargé", saved.some((s) => s.name === "DQ3Blacklist_P.pak") && els.status.className === "ok");
  const built = await data("DQ3Blacklist_P.pak");
  const pak = await Pak.open(Pak.bytesSource(built), "");
  check("pak construit : style jaune inclus", pak.count === 2 && pak.find("RichTextStyleFieldItem.uexp").length === 1 && /jaune/.test(text()) && /orange/.test(text()));
  const lub = await pak.read(pak.find("BattlePlayerAIModule.lub")[0]);
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "site-")); fs.writeFileSync(path.join(tmp, "m.lub"), lub);
  const r = cp.spawnSync("lua5.1", [path.join(__dirname, "ai_test.lua"), path.join(tmp, "m.lub")], { cwd: fs.mkdtempSync(path.join(os.tmpdir(), "sw-")) });
  check("le module du pak construit passe les tests Lua", r.status === 0);

  els.lang.value = "TEST"; await click("names");
  const names = new TextDecoder().decode(await data("dq3_noms.txt")).trim().split("\n");
  check("noms : Illusion sans variante objet, Tornade avec ses variantes, rien d'ennemi",
    JSON.stringify(names) === JSON.stringify(["Illusion=MAGIC_SUPPORT_MAGIC_MANUSA", "Tornade=MAGIC_ATTACK_MAGIC_BAGI,MAGIC_MONSTER_SKILL_BR_GROUP_BAGI"]));

  await click("list");
  check("liste des fichiers exportée", /DataTable\/GOP_Magic\.uasset/.test(new TextDecoder().decode(await data("liste-pak.txt"))));
  els.path.value = "Game/Content/Nicola/Data/DataTable/GOP_Magic.uexp"; await click("extract");
  check("extraction d'un fichier", saved.some((s) => s.name === "GOP_Magic.uexp"));
  els.path.value = "Game/inexistant"; await click("extract");
  check("fichier absent : message d'erreur clair", els.status.className === "err" && /absent du pak/.test(text()));

  els.pak.files = []; await click("open");
  check("sans fichier : message d'erreur", els.status.className === "err" && /choisis/.test(text()));
  process.exit(fails ? 1 : 0);
})();
