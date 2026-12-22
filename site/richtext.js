/* Recolore une ligne de style de texte riche (RichTextStyleFieldItem) en place, sans changer la taille. */
(function (root, factory) {
  if (typeof module === "object" && module.exports) module.exports = factory(require("./tables.js"));
  else root.DQ3Richtext = factory(root.DQ3Tables);
})(typeof self !== "undefined" ? self : this, function (Tables) {
  "use strict";
  const TAGGED = new Set(["TextBlockStyle", "SlateColor", "SlateFontInfo", "RichTextStyleRow"]);

  /** Décalage des 16 octets de TextStyle.ColorAndOpacity.SpecifiedColor pour la ligne demandée. */
  function colorOffset(uasset, uexp, rowName) {
    const N = Tables.nameTable(uasset);
    const dv = new DataView(uexp.buffer, uexp.byteOffset, uexp.byteLength);
    const fname = (o) => {
      const i = dv.getInt32(o, true), n = dv.getInt32(o + 4, true);
      if (i < 0 || i >= N.length) throw new Error("Table illisible (format inattendu).");
      return [N[i] + (n ? "_" + (n - 1) : ""), o + 8];
    };
    function props(o) {
      const d = {};
      for (;;) {
        let name; [name, o] = fname(o);
        if (name === "None") return [d, o];
        let typ; [typ, o] = fname(o);
        const size = dv.getInt32(o, true); o += 8; let extra = null;
        if (typ === "StructProperty") { [extra, o] = fname(o); o += 16; }
        else if (["ByteProperty", "EnumProperty", "ArrayProperty", "SetProperty"].includes(typ)) [extra, o] = fname(o);
        else if (typ === "MapProperty") o += 16;
        else if (typ === "BoolProperty") o += 1;
        o += 1 + 16 * uexp[o];
        const end = o + size; let val = null;
        if (typ === "StructProperty" && TAGGED.has(extra)) val = props(o)[0];
        else if (typ === "StructProperty" && extra === "LinearColor") val = o;
        d[name] = val; o = end;
      }
    }
    let o = props(0)[1] + 4;
    const n = dv.getInt32(o, true); o += 4;
    for (let r = 0; r < n; r++) {
      let key; [key, o] = fname(o);
      let row; [row, o] = props(o);
      if (key === rowName) {
        const off = row.TextStyle && row.TextStyle.ColorAndOpacity && row.TextStyle.ColorAndOpacity.SpecifiedColor;
        if (typeof off !== "number") throw new Error("La ligne « " + rowName + " » n'a pas de couleur de texte.");
        return off;
      }
    }
    throw new Error("Ligne « " + rowName + " » introuvable dans la table de styles.");
  }

  const DEFAULTS = { i: [1.0, 0.85, 0.1, 1.0], b: [0.6, 0.09, 0.0, 1.0] };

  /** Recolore les lignes demandées (par défaut i = jaune, b = orange brûlé) ; renvoie un nouveau tableau. */
  function patch(uasset, uexp, colors) {
    const out = new Uint8Array(uexp);
    const dv = new DataView(out.buffer);
    for (const [row, rgba] of Object.entries(colors || DEFAULTS)) {
      const off = colorOffset(uasset, out, row);
      rgba.forEach((v, i) => dv.setFloat32(off + 4 * i, v, true));
    }
    return out;
  }
  return { colorOffset, patch, DEFAULTS };
});
