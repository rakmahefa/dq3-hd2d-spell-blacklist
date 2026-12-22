(function () {
  "use strict";
  const $ = (id) => document.getElementById(id);
  const MODULE = "LuaScriptBin/Src/Nicola_Handling/Battle/BattlePlayerAIModule.lub";
  let pak = null;

  function say(text, cls) { const s = $("status"); s.className = cls || ""; s.textContent = text; }
  function save(name, data, type) {
    const blob = new Blob([data], { type: type || "application/octet-stream" });
    const a = document.createElement("a");
    a.href = URL.createObjectURL(blob); a.download = name; document.body.appendChild(a); a.click(); a.remove();
    setTimeout(() => URL.revokeObjectURL(a.href), 10000);
  }
  async function guard(label, fn) {
    try { await fn(); } catch (e) { console.error(e); say("Échec (" + label + ") : " + e.message, "err"); }
  }
  function enable(on) { for (const id of ["build", "names", "list", "extract", "lang", "path"]) $(id).disabled = !on; }

  $("open").addEventListener("click", () => guard("ouverture", async () => {
    enable(false); pak = null;
    const file = $("pak").files[0];
    if (!file) throw new Error("choisis d'abord un fichier .pak.");
    say("Lecture de l'index…");
    pak = await DQ3Pak.open(DQ3Pak.blobSource(file), $("key").value);
    const langs = pak.paths().map((p) => (p.match(/\/GOP_Text_Noun_([A-Z_]+)\.uasset$/) || [])[1]).filter(Boolean);
    $("lang").innerHTML = langs.map((l) => `<option${l === "FRENCH" ? " selected" : ""}>${l}</option>`).join("");
    enable(true);
    say(`Pak ouvert : version ${pak.version}, ${pak.count} fichiers, index ${pak.encrypted ? "chiffré" : "en clair"}, ` +
      `compression : ${pak.compression.join(", ") || "aucune déclarée"}.\n` +
      (pak.find(MODULE).length ? "Script de l'IA trouvé : prêt à construire." : "Attention : script de l'IA introuvable dans ce pak."), "ok");
  }));

  $("build").addEventListener("click", () => guard("construction", async () => {
    const found = pak.find(MODULE);
    if (!found.length) throw new Error("BattlePlayerAIModule.lub est absent de ce pak.");
    say("Extraction du script d'origine…");
    const original = await pak.read(found[0]);
    const res = await fetch("wrapper.luac");
    if (!res.ok) throw new Error("modèle wrapper.luac introuvable sur le site (HTTP " + res.status + ").");
    const template = new Uint8Array(await res.arrayBuffer());
    const patched = DQ3Wrapper.embed(template, original);
    const files = [{ path: found[0], data: patched }];
    let styleNote = "Style jaune non demandé.";
    if ($("yellow").checked) {
      const ua = pak.find("/RichTextStyleFieldItem.uasset"), ue = pak.find("/RichTextStyleFieldItem.uexp");
      if (ua.length && ue.length) {
        try {
          files.push({ path: ue[0], data: DQ3Richtext.patch(await pak.read(ua[0]), await pak.read(ue[0])) });
          styleNote = "Styles recolorés : « i » en jaune et « b » en orange brûlé (ligne d'aide clignotante).";
        } catch (e) { styleNote = "Style jaune non appliqué : " + e.message; }
      } else styleNote = "Style jaune non appliqué : table RichTextStyleFieldItem absente du pak.";
    }
    const out = await DQ3Pak.build(files);
    save("DQ3Blacklist_P.pak", out);
    say(`DQ3Blacklist_P.pak construit (${out.length} octets, ${files.length} fichier(s)).\n${styleNote}\n` +
      "À copier dans Game/Content/Paks/ puis relancer le jeu.\n" +
      "Pour retirer le mod : supprimer ce fichier.", "ok");
  }));

  $("names").addEventListener("click", () => guard("noms", async () => {
    const lang = $("lang").value;
    const get = async (suffix) => {
      const f = pak.find(suffix);
      if (!f.length) throw new Error("fichier absent du pak : " + suffix);
      return pak.read(f[0]);
    };
    say("Lecture des tables…");
    const magic = DQ3Tables.parseTable(await get("/GOP_Magic.uasset"), await get("/GOP_Magic.uexp"));
    const noun = DQ3Tables.parseTable(await get(`/GOP_Text_Noun_${lang}.uasset`), await get(`/GOP_Text_Noun_${lang}.uexp`));
    const lines = DQ3Tables.genNames(magic, noun, lang);
    if (!lines.length) throw new Error("aucun nom trouvé : langue ou format de table inattendu.");
    save("dq3_noms.txt", lines.join("\n") + "\n", "text/plain;charset=utf-8");
    say(`dq3_noms.txt généré : ${lines.length} noms (${lang}).\nÀ copier dans Game/Binaries/Win64/.\nExemple : ${lines[0]}`, "ok");
  }));

  $("list").addEventListener("click", () => guard("liste", async () => {
    save("liste-pak.txt", pak.paths().join("\n") + "\n", "text/plain;charset=utf-8");
    say(`Liste exportée : ${pak.count} fichiers.`, "ok");
  }));

  $("extract").addEventListener("click", () => guard("extraction", async () => {
    const p = $("path").value.trim().replace(/^\/+/, "");
    if (!p) throw new Error("indique un chemin dans le pak.");
    const data = await pak.read(p);
    save(p.split("/").pop(), data);
    say(`Extrait : ${p} (${data.length} octets).`, "ok");
  }));
})();
