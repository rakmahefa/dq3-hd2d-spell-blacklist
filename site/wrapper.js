/* Insère le module d'origine (bytecode Lua 5.1) dans le modèle compilé ai-patch/wrapper.luac. */
(function (root, factory) {
  if (typeof module === "object" && module.exports) module.exports = factory();
  else root.DQ3Wrapper = factory();
})(typeof self !== "undefined" ? self : this, function () {
  "use strict";
  const MARK = new TextEncoder().encode("<<DQ3BL-ORIGINAL-MODULE>>\0");

  function find(hay, needle) {
    outer: for (let i = 0; i <= hay.length - needle.length; i++) {
      for (let j = 0; j < needle.length; j++) if (hay[i + j] !== needle[j]) continue outer;
      return i;
    }
    return -1;
  }

  function embed(template, original) {
    const pos = find(template, MARK);
    if (pos < 0) throw new Error("Modèle invalide : marqueur introuvable.");
    const sig = [0x1b, 0x4c, 0x75, 0x61, 0x51];
    if (sig.some((b, i) => original[i] !== b))
      throw new Error("Le script extrait n'est pas du bytecode Lua 5.1 : mauvaise clé AES ou format inattendu.");
    const out = new Uint8Array(pos - 8 + 8 + original.length + 1 + (template.length - pos - MARK.length));
    out.set(template.subarray(0, pos - 8), 0);
    new DataView(out.buffer).setBigUint64(pos - 8, BigInt(original.length + 1), true);
    out.set(original, pos);
    out[pos + original.length] = 0;
    out.set(template.subarray(pos + MARK.length), pos + original.length + 1);
    return out;
  }
  return { embed };
});
