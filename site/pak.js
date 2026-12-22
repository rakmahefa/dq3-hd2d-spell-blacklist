/* Lecture / écriture de fichiers .pak Unreal Engine (V8 à V11 en lecture, V8B en écriture).
   Tout se fait en local : le fichier n'est jamais envoyé nulle part. */
(function (root, factory) {
  if (typeof module === "object" && module.exports) module.exports = factory(require("./vendor/aes-js.js"));
  else root.DQ3Pak = factory(root.aesjs);
})(typeof self !== "undefined" ? self : this, function (aesjs) {
  "use strict";
  const MAGIC = 0x5a6f12e1;
  const enc = new TextEncoder();

  /* ---------- sources de données ---------- */
  function blobSource(file) {
    return { size: file.size, read: async (o, l) => new Uint8Array(await file.slice(o, o + l).arrayBuffer()) };
  }
  function bytesSource(u8) {
    return { size: u8.length, read: async (o, l) => u8.subarray(o, o + l) };
  }

  /* ---------- curseur binaire ---------- */
  class Cur {
    constructor(u8) { this.u8 = u8; this.dv = new DataView(u8.buffer, u8.byteOffset, u8.byteLength); this.p = 0; }
    byte() { return this.u8[this.p++]; }
    u32() { const v = this.dv.getUint32(this.p, true); this.p += 4; return v; }
    i32() { const v = this.dv.getInt32(this.p, true); this.p += 4; return v; }
    u64() { const v = Number(this.dv.getBigUint64(this.p, true)); this.p += 8; return v; }
    bytes(n) { const v = this.u8.subarray(this.p, this.p + n); this.p += n; return v; }
    fstring() {
      const n = this.i32();
      if (n > 100000 || n < -100000) throw new Error("Données illisibles (clé AES incorrecte ?).");
      if (n === 0) return "";
      if (n > 0) { const s = String.fromCharCode(...this.bytes(n - 1)); this.p += 1; return s; }
      const m = -n; const raw = this.bytes(m * 2); this.p += 0;
      return new TextDecoder("utf-16le").decode(raw.subarray(0, (m - 1) * 2));
    }
  }

  /* ---------- AES-256 ECB ---------- */
  const align16 = (n) => (n + 15) & ~15;
  function decryptEcb(key, data) {
    const out = new Uint8Array(data.length);
    const ecb = new aesjs.ModeOfOperation.ecb(key);
    for (let i = 0; i < data.length; i += 16) out.set(ecb.decrypt(data.subarray(i, i + 16)), i);
    return out;
  }
  function parseKey(text) {
    let t = (text || "").trim();
    if (/^0x/i.test(t)) t = t.slice(2);
    if (/^[0-9a-fA-F]{64}$/.test(t)) return Uint8Array.from(t.match(/../g).map((h) => parseInt(h, 16)));
    try {
      const b = atob(t); if (b.length === 32) return Uint8Array.from(b, (c) => c.charCodeAt(0));
    } catch (e) { /* pas du base64 */ }
    throw new Error("Clé AES invalide : 64 caractères hexadécimaux (0x…) attendus.");
  }

  /* ---------- décompression ---------- */
  async function inflate(u8, format) {
    const ds = new DecompressionStream(format);
    const w = ds.writable.getWriter(); w.write(u8); w.close();
    return new Uint8Array(await new Response(ds.readable).arrayBuffer());
  }

  /* ---------- ouverture ---------- */
  const FOOTERS = [[11, 221], [10, 221], [9, 222], [8, 221], [8, 189]];

  async function open(src, keyText) {
    const key = keyText && keyText.trim() ? parseKey(keyText) : null;
    let footer = null;
    for (const [ver, size] of FOOTERS) {
      if (src.size < size) continue;
      const f = await src.read(src.size - size, size);
      const c = new Cur(f);
      const guidLen = 16;
      c.p = guidLen + 1; // GUID + indicateur de chiffrement
      const magic = c.u32(), version = c.u32();
      if (magic === MAGIC && version === ver) {
        c.p = guidLen;
        const encrypted = c.byte() === 1; c.u32(); c.u32();
        const indexOffset = c.u64(), indexSize = c.u64(); c.bytes(20);
        if (ver === 9) c.byte();
        const names = [];
        const nNames = size === 189 ? 4 : 5;
        for (let i = 0; i < nNames; i++) {
          const raw = c.bytes(32); let e = raw.indexOf(0); if (e < 0) e = 32;
          names.push(String.fromCharCode(...raw.subarray(0, e)));
        }
        footer = { version: ver, encrypted, indexOffset, indexSize, names };
        break;
      }
    }
    if (!footer) throw new Error("Pied de fichier .pak non reconnu (versions 8 à 11 gérées). Est-ce bien Game-WindowsNoEditor.pak ?");

    async function region(off, size) {
      if (!footer.encrypted) return src.read(off, size);
      if (!key) throw new Error("Ce pak est chiffré : la clé AES est nécessaire.");
      return decryptEcb(key, await src.read(off, align16(size))).subarray(0, size);
    }

    const idx = new Cur(await region(footer.indexOffset, footer.indexSize));
    const mount = idx.fstring();
    if (!/^[\x20-\x7e]{0,260}$/.test(mount)) throw new Error("Index illisible : clé AES incorrecte ?");
    const entries = new Map(); // chemin -> entrée
    const base = mount.replace(/^(\.\.\/)+/, "");
    const clean = (p) => (base + p).replace(/^\/+/, "");

    function readFullEntry(c) { // FPakEntry complète (index plat, V8/V9 et entrées non encodées)
      const e = { offset: c.u64(), size: c.u64(), uncompressed: c.u64(), method: c.u32() };
      c.bytes(20);
      e.blocks = [];
      if (e.method) { const n = c.u32(); for (let i = 0; i < n; i++) e.blocks.push([c.u64(), c.u64()]); }
      e.encrypted = c.byte() & 1 ? true : false;
      e.blockSize = c.u32();
      e.relative = true;
      return e;
    }

    const count = idx.u32();
    if (footer.version >= 10) {
      idx.u64(); // graine de hachage
      let pathHash = null, fullDir = null;
      if (idx.u32()) { pathHash = [idx.u64(), idx.u64()]; idx.bytes(20); }
      if (idx.u32()) { fullDir = [idx.u64(), idx.u64()]; idx.bytes(20); }
      const encoded = idx.bytes(idx.u32());
      const nonEncoded = [];
      const nCount = idx.u32();
      for (let i = 0; i < nCount; i++) nonEncoded.push(readFullEntry(idx));
      if (!fullDir) throw new Error("Ce pak n'a pas d'index de répertoires complet (non géré).");
      const dir = new Cur(await region(fullDir[0], fullDir[1]));
      const nDirs = dir.i32();
      for (let d = 0; d < nDirs; d++) {
        const dname = dir.fstring(); const nFiles = dir.i32();
        for (let f = 0; f < nFiles; f++) {
          const fname = dir.fstring(); const off = dir.i32();
          entries.set(clean(dname + fname), off >= 0 ? decodeEntry(encoded, off) : nonEncoded[-off - 1]);
        }
      }
    } else {
      for (let i = 0; i < count; i++) { const name = idx.fstring(); entries.set(clean(name), readFullEntry(idx)); }
    }

    function decodeEntry(buf, off) {
      const c = new Cur(buf); c.p = off;
      const v = c.u32();
      const e = { encrypted: !!(v & (1 << 22)), method: (v >>> 23) & 0x3f, relative: true };
      const nBlocks = (v >>> 6) & 0xffff;
      let bs = v & 0x3f; bs = bs === 0x3f ? c.u32() : bs << 11;
      e.blockSize = bs;
      e.offset = v & 0x80000000 ? c.u32() : c.u64();
      e.uncompressed = v & 0x40000000 ? c.u32() : c.u64();
      e.size = e.method ? (v & 0x20000000 ? c.u32() : c.u64()) : e.uncompressed;
      e.blocks = [];
      if (nBlocks > 0) {
        let pos = 53 + 4 + nBlocks * 16;
        if (nBlocks === 1 && !e.encrypted) e.blocks.push([pos, pos + e.size]);
        else for (let i = 0; i < nBlocks; i++) {
          const s = c.u32(); e.blocks.push([pos, pos + s]); pos += e.encrypted ? align16(s) : s;
        }
      }
      return e;
    }

    async function read(path) {
      const e = entries.get(path);
      if (!e) throw new Error("Fichier absent du pak : " + path);
      const head = 53 + (e.method ? 4 + e.blocks.length * 16 : 0);
      const dec = async (u8, n) => {
        if (!e.encrypted) return u8.subarray(0, n);
        if (!key) throw new Error("Entrée chiffrée : clé AES nécessaire.");
        return decryptEcb(key, u8).subarray(0, n);
      };
      if (!e.method) {
        const raw = await src.read(e.offset + head, e.encrypted ? align16(e.size) : e.size);
        return dec(raw, e.size);
      }
      const name = footer.names[e.method - 1];
      const fmt = name === "Zlib" ? "deflate" : name === "Gzip" ? "gzip" : null;
      if (!fmt) throw new Error("Compression « " + name + " » non gérée dans le navigateur. Utilise les scripts en ligne de commande (repak).");
      const parts = []; let total = 0;
      for (const [s, t] of e.blocks) {
        const raw = await src.read(e.offset + s, e.encrypted ? align16(t - s) : t - s);
        const chunk = await inflate(await dec(raw, t - s), fmt);
        parts.push(chunk); total += chunk.length;
      }
      const out = new Uint8Array(total); let p = 0;
      for (const c of parts) { out.set(c, p); p += c.length; }
      return out.subarray(0, e.uncompressed);
    }

    return {
      version: footer.version, encrypted: footer.encrypted, mount, count: entries.size,
      compression: footer.names.filter(Boolean),
      paths: () => [...entries.keys()].sort(),
      has: (p) => entries.has(p), read,
      find: (suffix) => [...entries.keys()].filter((p) => p.toLowerCase().endsWith(suffix.toLowerCase())),
    };
  }

  /* ---------- écriture (V8B, sans compression ni chiffrement) ---------- */
  class Out {
    constructor() { this.parts = []; this.len = 0; }
    push(u8) { this.parts.push(u8); this.len += u8.length; }
    u8(v) { this.push(Uint8Array.of(v)); }
    u32(v) { const b = new Uint8Array(4); new DataView(b.buffer).setUint32(0, v, true); this.push(b); }
    u64(v) { const b = new Uint8Array(8); new DataView(b.buffer).setBigUint64(0, BigInt(v), true); this.push(b); }
    fstring(s) { const b = enc.encode(s); this.u32(b.length + 1); this.push(b); this.u8(0); }
    zeros(n) { this.push(new Uint8Array(n)); }
    done() { const o = new Uint8Array(this.len); let p = 0; for (const c of this.parts) { o.set(c, p); p += c.length; } return o; }
  }
  const sha1 = async (u8) => new Uint8Array(await crypto.subtle.digest("SHA-1", u8));

  async function build(files, mount) {
    mount = mount || "../../../";
    const body = new Out(), index = new Out();
    index.fstring(mount); index.u32(files.length);
    for (const f of files) {
      const hash = await sha1(f.data);
      const record = (offset) => {
        const r = new Out();
        r.u64(offset); r.u64(f.data.length); r.u64(f.data.length); r.u32(0); r.push(hash); r.u8(0); r.u32(0);
        return r.done();
      };
      const offset = body.len;
      body.push(record(0)); body.push(f.data); // en-tête dans le fichier : décalage 0
      index.fstring(f.path); index.push(record(offset));
    }
    const indexBytes = index.done();
    const out = new Out();
    const bodyBytes = body.done();
    out.push(bodyBytes); out.push(indexBytes);
    out.zeros(16); out.u8(0); out.u32(MAGIC); out.u32(8);
    out.u64(bodyBytes.length); out.u64(indexBytes.length); out.push(await sha1(indexBytes));
    out.zeros(160);
    return out.done();
  }

  return { open, build, blobSource, bytesSource, parseKey, align16 };
});
