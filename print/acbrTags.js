/**
 * Builders de tags ACBr PosPrinter — única fonte para QR, barras, logo e formatação.
 * Defaults QR/corte alinhados a print/cupomLayoutShared.js (paridade com native).
 * @see docs/ACBRLIB-POSPRINTER.md
 */
const {
  resolveCutMode,
  resolveQrPrintOpts,
} = require("./cupomLayoutShared");

/**
 * Tags de bloco reconhecidas literalmente por TACBrTagProcessor.
 *
 * O ACBrPosPrinter não interpreta atributos XML em <qrcode> ou <barcode>.
 * Configurações são blocos separados e cada simbologia possui sua própria tag.
 * Fonte: ACBrConsts.pas + demo oficial ACBrPosPrinter.
 */
const BARCODE_TIPOS = {
  EAN13: "ean13",
  EAN8: "ean8",
  CODE128: "code128",
  CODE39: "code39",
  CODE93: "code93",
  UPCA: "upca",
  UPCE: "upce",
  ITF: "inter",
  CODABAR: "codabar",
  MSI: "msi",
};

const QR_ERROR_ACBR = { L: 0, M: 1, Q: 2, H: 3 };

function cfgNum(name, fallback) {
  const v = process.env[name];
  if (v === undefined || v === "") return fallback;
  const n = Number(v);
  return Number.isFinite(n) ? n : fallback;
}

function tagQrCode(content, opts = {}) {
  const q = resolveQrPrintOpts(opts);
  const error = QR_ERROR_ACBR[q.errorLevel] ?? QR_ERROR_ACBR.M;
  // </ce> e </ae> são comandos persistentes ESC a 1/0. Diferem do bloco
  // <ce>texto</ce>, que apenas completa uma única string com espaços.
  return (
    `</ce>` +
    `<qrcode_tipo>${q.tipo}</qrcode_tipo>` +
    `<qrcode_largura>${q.moduleSize}</qrcode_largura>` +
    `<qrcode_error>${error}</qrcode_error>` +
    `<qrcode>${String(content)}</qrcode>` +
    `</ae>`
  );
}

/**
 * QR NFC-e seguro para POS_Imprimir. O demo oficial do ACBr envia conteúdo
 * NFC-e com "|" diretamente no bloco <qrcode>; BMP fica apenas como override
 * explícito para equipamentos homologados com PRINTER_QR_BMP=true.
 */
function tagQrCodeSeguro(content, opts = {}) {
  const c = String(content || "").trim();
  if (!c) return "";
  const { qrPrecisaBmp, tagQrBmpPlaceholder } = require("./qrCodeAcbrBmp");
  if (qrPrecisaBmp(c)) return tagQrBmpPlaceholder();
  return tagQrCode(c, opts);
}

function tagBarcode(tipo, code, opts = {}) {
  const t = String(tipo || "CODE128").toUpperCase();
  const acbrTag = BARCODE_TIPOS[t];
  if (!acbrTag) return null;
  const altura = opts.altura ?? cfgNum("PRINTER_BARCODE_ALTURA", 50);
  const largura = opts.largura ?? cfgNum("PRINTER_BARCODE_LARGURA", 2);
  const exibeCodigo = opts.exibeCodigo ?? process.env.PRINTER_BARCODE_EXIBE !== "false";
  const content = String(code || "").trim();
  if (!content) return null;
  return (
    `</ce>` +
    `<barra_mostrar>${exibeCodigo ? "1" : "0"}</barra_mostrar>` +
    `<barra_largura>${largura}</barra_largura>` +
    `<barra_altura>${altura}</barra_altura>` +
    `<${acbrTag}>${content}</${acbrTag}>` +
    `</ae>`
  );
}

function tagBarcodeFromSpec(spec) {
  if (!spec) return null;
  if (typeof spec === "string") return tagBarcode("CODE128", spec);
  return tagBarcode(spec.tipo || "CODE128", spec.code || spec.conteudo, spec);
}

function tagBarcodesList(list) {
  if (!Array.isArray(list)) return [];
  return list.map(tagBarcodeFromSpec).filter(Boolean);
}

/** Imagem BMP monocromática — path absoluto, Base64 ou ASCII art */
function tagBmp(conteudo, opts = {}) {
  const c = String(conteudo || "").trim();
  if (!c) return null;
  // TACBrTagProcessor reconhece apenas a tag literal <bmp>. Largura não é
  // atributo válido; a imagem já deve chegar redimensionada/monocromática.
  void opts;
  return `<bmp>${c}</bmp>`;
}

function tagLogoConfig(opts = {}) {
  const { resolveLogoFator } = require("./printerLogoSize");
  const size = resolveLogoFator(opts);
  const kc1 = opts.kc1 ?? process.env.PRINTER_LOGO_KC1 ?? "48";
  const kc2 = opts.kc2 ?? process.env.PRINTER_LOGO_KC2 ?? "49";
  const fx = opts.fatorXEfetivo ?? size.fatorX;
  const fy = opts.fatorYEfetivo ?? size.fatorY;
  const imprimir = opts.imprimir !== false ? "1" : "0";
  return `<logo_imprimir>${imprimir}</logo_imprimir>\n<logo_kc1>${kc1}</logo_kc1>\n<logo_kc2>${kc2}</logo_kc2>\n<logo_fatorx>${fx}</logo_fatorx>\n<logo_fatory>${fy}</logo_fatory>`;
}

function tagLogoArquivo(filePath, opts = {}) {
  if (!filePath) return null;
  const pathNorm = filePath.replace(/\\/g, "/");
  const largura = opts.largura;
  return tagBmp(pathNorm, largura ? { largura } : {});
}

function tagLogoHeader(opts = {}) {
  try {
    const logo = require("./printerLogo");
    const av = logo.avaliarExibicaoLogo
      ? logo.avaliarExibicaoLogo(opts)
      : { ok: logo.deveExibirLogoCupom(opts), reason: null };
    if (!av.ok) return "";
    const info = logo.ler();
    if (!info.ativo || !info.caminhoAbsoluto) return "";
    if (info.modo === "kc") {
      return tagLogoConfig(info) + "\n";
    }
    const size = info.printSize || require("./printerLogoSize").resolveLogoPrintSize(info);
    const bmp = tagLogoArquivo(info.caminhoAbsoluto, { largura: size.bmpLargura });
    return bmp ? `</ce>${bmp}</ae>\n</linha_simples>\n` : "";
  } catch (err) {
    try {
      require("./printerLogo").__test?.setLastSkipReason?.("erro");
    } catch (_) {}
    return "";
  }
}

function tagSegundaViaBanner() {
  // Negrito + linhas de respiro — inconfundível em 58/80mm.
  return (
    "</linha_simples>\n" +
    "</ce><e><n>*** SEGUNDA VIA ***</n></e></ae>\n" +
    "</linha_simples>\n"
  );
}

/**
 * CODE128 com fallback CODE39 (tag-time).
 * `forceCode128Fail` simula firmware/sem suporte — usado em testes.
 */
function barcodeTagsWithCode39Fallback(code, opts = {}, flags = {}) {
  const content = String(code || "").trim();
  if (!content) return [];
  const forceFail = flags.forceCode128Fail === true;
  const tags = [];
  if (!forceFail) {
    const bc128 = tagBarcode("CODE128", content, opts);
    if (bc128) tags.push(bc128);
  }
  if (tags.length === 0 || forceFail) {
    const c39 = content.toUpperCase().replace(/[^0-9A-Z\-.\s/$+%]/g, "");
    if (c39) {
      const bc39 = tagBarcode("CODE39", c39, opts);
      if (bc39) tags.push(bc39);
    }
  }
  return tags;
}

function tagCorte(tipo) {
  const cut = resolveCutMode(tipo);
  if (cut === "none" || cut === "0") return "";
  return cut === "total" || cut === "full" ? "</corte_total>" : "</corte_parcial>";
}

function tagFormato(linhas) {
  return Array.isArray(linhas) ? linhas.filter(Boolean).join("\n") + "\n" : String(linhas || "");
}

/** Negrito — melhora legibilidade em térmicas (evita cupom “apagado”). */
function tagNegrito(texto) {
  const t = String(texto ?? "");
  if (!t) return "";
  if (/<\/?n>/i.test(t)) return t;
  return `<n>${t}</n>`;
}

/** Negrito + expandido — cabeçalho da loja (paridade com ESC/POS size 1,1). */
function tagNegritoExpandido(texto) {
  const t = String(texto ?? "");
  if (!t) return "";
  return `<e><n>${t}</n></e>`;
}

/** @deprecated Evitar após </zera> — pode deixar o cupom apagado em modelo 0 (ppTexto/RAW). */
function tagResetFonte() {
  return "</fn>";
}

module.exports = {
  BARCODE_TIPOS,
  tagQrCode,
  tagQrCodeSeguro,
  tagBarcode,
  barcodeTagsWithCode39Fallback,
  tagBarcodeFromSpec,
  tagBarcodesList,
  tagBmp,
  tagLogoConfig,
  tagLogoArquivo,
  tagLogoHeader,
  tagSegundaViaBanner,
  tagCorte,
  tagFormato,
  tagNegrito,
  tagNegritoExpandido,
  tagResetFonte,
};
