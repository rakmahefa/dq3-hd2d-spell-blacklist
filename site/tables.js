/* Lecture des DataTables Unreal (propriétés étiquetées, UE 4.27) et génération de dq3_noms.txt. */
(function (root, factory) {
  if (typeof module === "object" && module.exports) module.exports = factory();
  else root.DQ3Tables = factory();
})(typeof self !== "undefined" ? self : this, function () {
  "use strict";

  function fstr(dv, u8, o) {
    const n = dv.getInt32(o, true); o += 4;
    if (n === 0) return ["", o];
    if (n > 0) return [new TextDecoder("latin1").decode(u8.subarray(o, o + n - 1)), o + n];
    return [new TextDecoder("utf-16le").decode(u8.subarray(o, o - 2 * n - 2)), o - 2 * n];
  }

  function nameTable(uasset) {
    const dv = new DataView(uasset.buffer, uasset.byteOffset, uasset.byteLength);
    if (dv.getUint32(0, true) !== 0x9e2a83c1) throw new Error("Ce n'est pas un fichier .uasset (signature absente).");
    let o = 20;
    const customVersions = dv.getInt32(o, true); o += 4 + customVersions * 20 + 4;
    o = fstr(dv, uasset, o)[1]; o += 4;
    const count = dv.getInt32(o, true), offset = dv.getInt32(o + 4, true);
    const names = []; o = offset;
    for (let i = 0; i < count; i++) { const [s, p] = fstr(dv, uasset, o); names.push(s); o = p + 4; }
    return names;
  }

  /** Renvoie { ligne: { champ: valeur } } pour un DataTable cuit (.uasset + .uexp). */
  function parseTable(uasset, uexp) {
    const N = nameTable(uasset);
    const dv = new DataView(uexp.buffer, uexp.byteOffset, uexp.byteLength);
    const fname = (o) => {
      const i = dv.getInt32(o, true), num = dv.getInt32(o + 4, true);
      if (i < 0 || i >= N.length) throw new Error("Table illisible (index de nom invalide) : le jeu a peut-être changé de format.");
      return [N[i] + (num ? "_" + (num - 1) : ""), o + 8];
    };
    function props(o) {
      const d = {};
      for (;;) {
        let name; [name, o] = fname(o);
        if (name === "None") return [d, o];
        let typ; [typ, o] = fname(o);
        const size = dv.getInt32(o, true); o += 8; let val = null;
        if (typ === "StructProperty") o += 24;
        else if (typ === "BoolProperty") { val = !!uexp[o]; o += 1; }
        else if (["ByteProperty", "EnumProperty", "ArrayProperty", "SetProperty"].includes(typ)) o += 8;
        else if (typ === "MapProperty") o += 16;
        const guid = uexp[o]; o += 1 + 16 * guid;
        if (typ === "StrProperty") val = fstr(dv, uexp, o)[0];
        else if (typ === "NameProperty" || typ === "EnumProperty") val = fname(o)[0];
        else if (typ === "IntProperty") val = dv.getInt32(o, true);
        d[name] = val; o += size;
      }
    }
    let [, o] = props(0); o += 4;
    const n = dv.getInt32(o, true); o += 4;
    const rows = {};
    for (let i = 0; i < n; i++) { let k; [k, o] = fname(o); [rows[k], o] = props(o); }
    return rows;
  }

  /** Nom affiché=ID1,ID2 pour tous les sorts et aptitudes utilisables par le groupe. */
  function genNames(magic, noun, language) {
    const prefix = "TEXT_NOUN_" + language + "_";
    const by = new Map();
    for (const [id, row] of Object.entries(magic)) {
      if (row.SkillUser === "ESkillUser::ENEMY") continue;
      const key = (row.NameTextId || "").replace("Txt_", prefix);
      const n = noun[key];
      const name = n && (n.SinglarNoun_M || n.ListNoun_M || n.SinglarNoun_N);
      if (!name || name.includes("<")) continue;
      if (!by.has(name)) by.set(name, []);
      by.get(name).push(id);
    }
    const lines = [];
    for (const name of [...by.keys()].sort()) {
      const keep = by.get(name).filter((i) => !i.includes("_ITEM_") && !i.includes("_ENEMY_"));
      if (keep.length) lines.push(name + "=" + keep.join(","));
    }
    return lines;
  }

  return { parseTable, genNames, nameTable };
});
