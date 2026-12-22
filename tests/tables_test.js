// Usage : node tests/tables_test.js dossier_extrait noms_attendus.txt
const fs = require("fs"), T = require("../site/tables.js");
const D = process.argv[2] + "/Game/Content/Nicola/Data/DataTable/";
const load = (n) => T.parseTable(new Uint8Array(fs.readFileSync(D + n + ".uasset")), new Uint8Array(fs.readFileSync(D + n + ".uexp")));
const lines = T.genNames(load("GOP_Magic"), load("GOP_Text_Noun_FRENCH"), "FRENCH");
const expected = fs.readFileSync(process.argv[3], "utf8").trim().split("\n");
const sameCount = lines.length === expected.length;
const sameAll = lines.every((l, i) => l === expected[i]);
console.log((sameCount ? "ok   " : "ECHEC ") + lines.length + " noms (attendu " + expected.length + ")");
console.log((sameAll ? "ok   " : "ECHEC ") + "identiques ligne par ligne à la version Python");
process.exit(sameCount && sameAll ? 0 : 1);
