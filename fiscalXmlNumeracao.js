/** Lê somente XML de emissão própria com protocolo de autorização para bootstrap de nNF. */
const fs = require("fs");
const path = require("path");

const MAX_XML_BYTES = 4 * 1024 * 1024;
const MAX_NUMERO = 999999999;
const xmlCache = new Map();

function bloco(xml, tag) {
  const re = new RegExp(`<([A-Za-z_][\\w.-]*:)?${tag}\\b[^>]*>([\\s\\S]*?)<\\/\\1?${tag}\\s*>`, "i");
  return xml.match(re)?.[2] || "";
}

function campo(xml, tag) {
  return bloco(xml, tag).replace(/<[^>]*>/g, "").trim();
}

function lerXmlAutorizado(xml, nomeArquivo = "") {
  if (typeof xml !== "string" || xml.length > MAX_XML_BYTES || /<!DOCTYPE|<!ENTITY/i.test(xml)) return null;
  if (!/<(?:[A-Za-z_][\w.-]*:)?nfeProc\b/i.test(xml)) return null;
  const inf = xml.match(/<(?:[A-Za-z_][\w.-]*:)?infNFe\b([^>]*)>([\s\S]*?)<\/(?:[A-Za-z_][\w.-]*:)?infNFe\s*>/i);
  if (!inf) return null;
  const chaveId = inf[1].match(/\bId\s*=\s*["']NFe(\d{44})["']/i)?.[1];
  const ide = bloco(inf[2], "ide");
  const emit = bloco(inf[2], "emit");
  const prot = bloco(xml, "protNFe");
  if (!ide || !emit || !prot) return null;
  const chaveProt = campo(prot, "chNFe");
  const cStat = campo(prot, "cStat");
  const cnpj = campo(emit, "CNPJ").replace(/\D/g, "");
  const modelo = campo(ide, "mod");
  const serie = Number(campo(ide, "serie"));
  const numero = Number(campo(ide, "nNF"));
  const tpAmb = campo(ide, "tpAmb");
  if (!chaveId || chaveId !== chaveProt || !["100", "150"].includes(cStat)) return null;
  if (!/^(55|65)$/.test(modelo) || !/^\d{14}$/.test(cnpj)) return null;
  if (!Number.isInteger(serie) || serie < 0 || serie > 999) return null;
  if (!Number.isInteger(numero) || numero < 1 || numero > MAX_NUMERO) return null;
  if (!/^[12]$/.test(tpAmb)) return null;
  if (chaveId.slice(6, 20) !== cnpj || chaveId.slice(20, 22) !== modelo ||
      Number(chaveId.slice(22, 25)) !== serie || Number(chaveId.slice(25, 34)) !== numero) return null;
  const chaveNome = nomeArquivo.match(/^(\d{44})/)?.[1];
  if (chaveNome && chaveNome !== chaveId) return null;
  return { cnpj, modelo, serie, numero, tpAmb, chave: chaveId };
}

function maiorNumeroXml(xmlDir, { cnpj, modelo, serie, tpAmb } = {}) {
  const cnpjFiltro = String(cnpj || "").replace(/\D/g, "");
  if (!/^\d{14}$/.test(cnpjFiltro)) return 0;
  let max = 0;
  const visitar = (dir) => {
    let entries;
    try { entries = fs.readdirSync(dir, { withFileTypes: true }); } catch { return; }
    for (const ent of entries) {
      const full = path.join(dir, ent.name);
      if (ent.isDirectory()) { visitar(full); continue; }
      if (!ent.isFile() || !/\.xml$/i.test(ent.name)) continue;
      try {
        const stat = fs.statSync(full);
        if (stat.size > MAX_XML_BYTES) continue;
        const cached = xmlCache.get(full);
        const unchanged = cached && cached.size === stat.size && cached.mtimeMs === stat.mtimeMs &&
          cached.ctimeMs === stat.ctimeMs;
        const doc = unchanged ? cached.doc : lerXmlAutorizado(fs.readFileSync(full, "utf8"), ent.name);
        if (!unchanged) {
          if (xmlCache.size > 10000) xmlCache.clear();
          xmlCache.set(full, { size: stat.size, mtimeMs: stat.mtimeMs, ctimeMs: stat.ctimeMs, doc });
        }
        if (doc && doc.cnpj === cnpjFiltro && doc.modelo === String(modelo) &&
            doc.serie === Number(serie) && (!tpAmb || doc.tpAmb === String(tpAmb))) {
          max = Math.max(max, doc.numero);
        }
      } catch { /* XML inválido ou removido durante a varredura */ }
    }
  };
  visitar(xmlDir);
  return max;
}

function limparCacheXml() { xmlCache.clear(); }

module.exports = { lerXmlAutorizado, maiorNumeroXml, limparCacheXml };
