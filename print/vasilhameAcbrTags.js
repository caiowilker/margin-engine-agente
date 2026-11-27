/**
 * Comprovante não fiscal de empréstimo de vasilhame (caução) — tags ACBr.
 * Isolado de cupom fiscal / pedido / caixa (mesmo padrão de pedidoAcbrTags.js).
 */
const { toThermalText } = require("../thermalText");
const {
  tagLogoHeader,
  tagCorte,
  tagBarcode,
  tagSegundaViaBanner,
  barcodeTagsWithCode39Fallback,
} = require("./acbrTags");
const { centralizar } = require("./cupomContraste");
const { sepEq, sepDash, getThermalCols } = require("./thermalCols");
const { deveExibirBannerSegundaVia } = require("./segundaVia");
const { linhasCabecalhoEmpresaTags } = require("./empresaCabecalhoTermico");

function tx(v) {
  return toThermalText(v);
}

function fmtR$(cents) {
  const n = Number(cents || 0) / 100;
  return (
    "R$ " +
    n.toLocaleString("pt-BR", {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2,
    })
  );
}

function normalizarVasilhamePayload(raw = {}) {
  const p = raw && typeof raw === "object" ? raw : {};
  const codigo = String(p.codigoTransacao || p.codigo || "").trim().toUpperCase();
  const clickId = String(p.clickId || p.click_id || "").trim();
  const motivo = String(p.motivo || "").trim();
  const reimpressao =
    p.reimpressao === true ||
    clickId.length > 0 ||
    /reimpress|segunda/.test(motivo.toLowerCase());
  return {
    ...p,
    naoFiscal: true,
    cupomSemFiscal: true,
    codigoTransacao: codigo,
    tipoNome: p.tipoNome || p.tipo || "",
    tipoCodigo: p.tipoCodigo || "",
    clienteNome: p.clienteNome || p.cliente || "",
    quantidade: p.quantidade != null ? Number(p.quantidade) : null,
    caucaoCents: p.caucaoCents != null ? Number(p.caucaoCents) : 0,
    dataMovimento: p.dataMovimento || p.data || "",
    dataPrevistaDevolucao: p.dataPrevistaDevolucao || p.prevista || "",
    operador: p.operador || "",
    observacao: p.observacao || "",
    empresa: p.empresa || null,
    reimpressao,
    clickId,
    motivo: reimpressao
      ? motivo || "reimpressao_vasilhame"
      : motivo,
  };
}

function renderVasilhameTags(rawPayload = {}) {
  const payload = normalizarVasilhamePayload(rawPayload);
  const COLS = getThermalCols();
  const lines = ["</zera>", tagLogoHeader(payload)];

  if (deveExibirBannerSegundaVia(payload)) {
    lines.push(tagSegundaViaBanner());
  }

  lines.push(...linhasCabecalhoEmpresaTags(payload.empresa, COLS));

  lines.push(
    sepEq(),
    centralizar("<n>EMPRESTIMO DE VASILHAME</n>"),
    centralizar("Comprovante nao fiscal"),
    sepEq(),
  );

  if (payload.clienteNome) {
    lines.push(`Cliente : ${tx(payload.clienteNome)}`);
  }
  if (payload.tipoNome || payload.tipoCodigo) {
    const tipo = [payload.tipoNome, payload.tipoCodigo ? `(${payload.tipoCodigo})` : ""]
      .filter(Boolean)
      .join(" ");
    lines.push(`Tipo    : ${tx(tipo)}`);
  }
  if (payload.quantidade != null && !Number.isNaN(payload.quantidade)) {
    lines.push(`Qtde    : ${payload.quantidade}`);
  }
  if (payload.dataMovimento) {
    lines.push(`Saida   : ${tx(payload.dataMovimento)}`);
  }
  if (payload.dataPrevistaDevolucao) {
    lines.push(`Devolucao: ${tx(payload.dataPrevistaDevolucao)}`);
  }
  if (payload.operador) {
    lines.push(`Operador: ${tx(payload.operador)}`);
  }

  lines.push(sepDash());
  if (payload.caucaoCents > 0) {
    lines.push(`<n>Caucao retida: ${fmtR$(payload.caucaoCents)}</n>`);
  } else {
    lines.push("Caucao: sem cobranca");
  }

  if (payload.observacao) {
    lines.push(sepDash(), `Obs: ${tx(payload.observacao).slice(0, COLS)}`);
  }

  if (payload.codigoTransacao) {
    // Uma só simbologia CODE128 + texto legível (sem dual CODE39 / QR).
    lines.push(
      sepEq(),
      centralizar("<n>ETIQUETA - COLE NO VASILHAME</n>"),
      centralizar(`<e><n>${tx(payload.codigoTransacao)}</n></e>`),
      centralizar("Apresente na devolucao"),
    );
    const bcOpts = { altura: 64, largura: 2, exibeCodigo: true };
    const bcs = barcodeTagsWithCode39Fallback(
      payload.codigoTransacao,
      bcOpts,
      { forceCode128Fail: payload.__forceCode128Fail === true },
    );
    const bc = bcs[0] || tagBarcode("CODE128", payload.codigoTransacao, bcOpts);
    if (bc) lines.push(bc);
    lines.push(centralizar(`<n>${tx(payload.codigoTransacao)}</n>`));
  }

  lines.push(
    sepEq(),
    centralizar("Documento nao fiscal"),
    centralizar("Nao substitui NFC-e / cupom fiscal"),
    tagCorte(),
  );
  return lines.filter(Boolean).join("\n") + "\n";
}

module.exports = {
  normalizarVasilhamePayload,
  renderVasilhameTags,
};
