// Usage : node tests/pak_test.js dossier_fixtures [chemin_repak]
const fs = require("fs"), path = require("path"), crypto = require("crypto"), cp = require("child_process");
const Pak = require("../site/pak.js");
const dir = process.argv[2], repak = process.argv[3];
const expected = JSON.parse(fs.readFileSync(path.join(dir, "expected.json")));
const key = fs.readFileSync(path.join(dir, "key.txt"), "utf8");
const sha = (u8) => crypto.createHash("sha256").update(u8).digest("hex");
let fails = 0;
const check = (label, cond) => { console.log((cond ? "ok   " : "ECHEC ") + label); if (!cond) fails++; };

function fileSource(file) {
  const fd = fs.openSync(file, "r"), size = fs.fstatSync(fd).size;
  return { size, read: async (o, l) => { const b = Buffer.alloc(l); fs.readSync(fd, b, 0, l, o); return new Uint8Array(b); } };
}

(async () => {
  for (const [name, withKey] of [["plain_v11", false], ["zlib_v11", false], ["zlib_v8b", false],
    ["enc_v8b", true], ["encindex_plain_v11", true], ["encindex_zlib_v11", true]]) {
    try {
      const pak = await Pak.open(fileSource(path.join(dir, name + ".pak")), withKey ? key : "");
      check(`${name} : ${pak.count} entrées, version ${pak.version}`, pak.count === 4);
      let ok = true;
      for (const [p, h] of Object.entries(expected)) ok = ok && pak.has(p) && sha(await pak.read(p)) === h;
      check(`${name} : contenus identiques`, ok);
      check(`${name} : find()`, pak.find("/d.dat").length === 1);
    } catch (e) { check(`${name} : ${e.message}`, false); }
  }
  // clé manquante ou fausse
  try { await Pak.open(fileSource(path.join(dir, "encindex_plain_v11.pak")), ""); check("clé absente refusée", false); }
  catch (e) { check("clé absente refusée : " + e.message, /clé AES/.test(e.message)); }
  try { await Pak.open(fileSource(path.join(dir, "encindex_plain_v11.pak")), "0x" + "11".repeat(32)); check("mauvaise clé refusée", false); }
  catch (e) { check("mauvaise clé refusée", true); }
  try { Pak.parseKey("zz"); check("clé invalide refusée", false); } catch (e) { check("clé invalide refusée", true); }

  // écriture : relue par notre lecteur, puis par repak
  const files = [
    { path: "Game/Content/LuaScriptBin/Src/Nicola_Handling/Battle/Test.lub", data: crypto.randomBytes(3000) },
    { path: "Game/Content/Other/vide.bin", data: new Uint8Array(0) },
  ];
  const built = await Pak.build(files);
  const mine = await Pak.open(Pak.bytesSource(built), "");
  check("écriture : relue par le lecteur", mine.count === 2 && sha(await mine.read(files[0].path)) === sha(files[0].data));
  if (repak) {
    const tmp = fs.mkdtempSync("/tmp/pakw-"); fs.writeFileSync(path.join(tmp, "w.pak"), built);
    const info = cp.execFileSync(repak, ["info", path.join(tmp, "w.pak")]).toString();
    check("écriture : repak reconnaît V8B", /version: V8B/.test(info) && /2 file entries/.test(info));
    cp.execFileSync(repak, ["unpack", "-o", path.join(tmp, "o"), path.join(tmp, "w.pak")]);
    const back = fs.readFileSync(path.join(tmp, "o", files[0].path));
    check("écriture : repak extrait le même contenu", sha(back) === sha(files[0].data));
  }
  process.exit(fails ? 1 : 0);
})();
