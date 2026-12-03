/**
 * Renderiza cupom PDV em tags ACBr PosPrinter.
 * Paridade visual com print/escpos/impressoraCore.js — QR sempre via tag ACBr.
 */
const { toThermalText, toThermalDoc } = require("../thermalText");
const { normalizarCupomPayload, resolverQrCodeNfce } = require("./cupomValidate");
const {
  isNfceModelo65,
  portalConsultaDocumento,
  tituloCupomFiscal,
  tituloBlocoDocumentoFiscal,
  linhaNumeroSerieDocumento,
} = require("../documentosFiscais");
const {
  tagQrCodeSeguro,
  tagBarcode,
  tagLogoHeader,
  tagSegundaViaBanner,
  tagCorte,
  tagBarcodesList,
} = require("./acbrTags");
const {
  corpo,
  destaque,
  ceDestaque,
  linhaCorpo,
  ceCorpo,
  cabecalhoLoja,
} = require("./cupomContraste");
const {
  getThermalCols,
  sepEq,
  sepDash,
  col2,
  formatChaveLines,
  buildCupomItemLines,
  buildCupomItemHeader,
  buildCupomItemDescription,
} = require("./thermalCols");

const LABEL_PGTO = {
  dinheiro: "DINHEIRO",
  pix: "PIX",
  debito: "CARTAO DEBITO",
  credito: "CARTAO CREDITO",
  fiado: "FIADO",
  voucher: "VOUCHER",
};

function tx(value) {
  return toThermalText(value);
}

function wrapThermalText(text, cols) {
  const max = Math.max(16, Number(cols) || 42);
  const raw = String(text || "").replace(/\s+/g, " ").trim();
  if (!raw) return [];
  const out = [];
  let rest = raw;
  while (rest.length > max) {
    let cut = rest.lastIndexOf(" ", max);
    if (cut < Math.floor(max * 0.5)) cut = max;
    out.push(rest.slice(0, cut).trim());
    rest = rest.slice(cut).trim();
  }
  if (rest) out.push(rest);
  return out;
}

function fmtR$(v) {
  return (
    "R$ " +
    Number(v || 0).toLocaleString("pt-BR", {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2,
    })
  );
}

function formatarLinhaEndereco(empresa) {
  return require("./empresaCabecalhoTermico").formatarLinhaEnderecoEmpresa(empresa);
}

function renderBarcodesPayload(payload) {
  const out = [];
  if (payload.ean13) {
    const bc = tagBarcode("EAN13", String(payload.ean13).replace(/\D/g, ""));
    if (bc) out.push(bc);
  }
  if (payload.ean8) {
    const bc = tagBarcode("EAN8", String(payload.ean8).replace(/\D/g, ""));
    if (bc) out.push(bc);
  }
  if (payload.code128) {
    const bc = tagBarcode("CODE128", payload.code128);
    if (bc) out.push(bc);
  }
  if (payload.pdf417) {
    const bc = tagBarcode("PDF417", payload.pdf417);
    if (bc) out.push(bc);
  }
  out.push(...tagBarcodesList(payload.barcodes));
  return out;
}

/**
 * @param {object} rawPayload
 * @returns {string}
 */
function renderCupomTags(rawPayload) {
  const payload = normalizarCupomPayload(rawPayload);
  const empresa = payload.empresa || {};
  const itens = payload.itens || [];
  const COLS = getThermalCols();
  const isFiscal =
    !payload.naoFiscal &&
    !payload.cupomSemFiscal &&
    !!(payload.chaveNfe && String(payload.chaveNfe).trim());
  const {
    FOOTER,
    bannersStatusCupom,
    seriePadraoCupom,
    footerAcbrTagsCompact,
    linhasIdDocumentoFiscal,
    resolveQrMensagensCompact,
  } = require("./cupomLayoutShared");
  const { resolveCupomLayoutProfile } = require("./cupomLayoutProfile");
  let paperMm = 80;
  let fontBCfg = false;
  let espacoCfg = null;
  let fiscalCompactoCfg = false;
  try {
    const lc = require("./printerLocalConfig").ler();
    paperMm = Number(lc?.paperMm) || 80;
    fontBCfg = lc?.cupomLayoutFontB === true;
    espacoCfg = lc?.cupomLayoutEspacoEntreLinhas;
    fiscalCompactoCfg = lc?.cupomFiscalCompactoLiberado === true;
  } catch (_) {}
  const perfilCfg =
    payload.cupomLayoutPerfil ||
    (() => {
      try {
        return require("./printerLocalConfig").ler()?.cupomLayoutPerfil;
      } catch (_) {
        return null;
      }
    })();
  const profile = resolveCupomLayoutProfile({
    perfil: perfilCfg,
    isFiscal,
    paperMm,
    fontB: fontBCfg,
    espacoEntreLinhas: espacoCfg,
    cupomFiscalCompactoLiberado: fiscalCompactoCfg,
  });
  const compacto = profile.id !== "PADRAO";
  // Font B / EspacoEntreLinhas: só se override terminal (default off). ACBr:
  // <c> condensado — NÃO emitir até cliente validar em papel (profile.fontB).
  void profile.fontB;
  void profile.espacoEntreLinhas;
  const lines = [];

  lines.push("</zera>");
  const logoHdr = tagLogoHeader(payload);
  if (logoHdr) lines.push(logoHdr);
  if (require("./segundaVia").deveExibirBannerSegundaVia(payload)) lines.push(tagSegundaViaBanner());

  lines.push(
    cabecalhoLoja(
      tx((empresa.nomeFantasia || empresa.razaoSocial || "ESTABELECIMENTO").toUpperCase()),
    ),
  );
  const fantasia = String(empresa.nomeFantasia || "").trim();
  const razao = String(empresa.razaoSocial || "").trim();
  if (razao && fantasia && fantasia.toUpperCase() !== razao.toUpperCase()) {
    lines.push(ceCorpo(tx(razao)));
  }
  if (empresa.cnpj) lines.push(ceCorpo(`CNPJ: ${toThermalDoc(empresa.cnpj)}`));
  const end = formatarLinhaEndereco(empresa);
  if (end) lines.push(ceCorpo(end.slice(0, COLS)));
  if (empresa.cidade) {
    lines.push(ceCorpo(tx(`${empresa.cidade}${empresa.uf ? " - " + empresa.uf : ""}`).slice(0, COLS)));
  }
  if (empresa.telefone) lines.push(ceCorpo(`Tel: ${toThermalDoc(empresa.telefone)}`));
  lines.push("</linha_dupla>");

  lines.push(ceDestaque(isFiscal ? tituloCupomFiscal(payload.chaveNfe) : "CUPOM NAO FISCAL"));
  for (const banner of bannersStatusCupom(payload)) {
    lines.push(ceDestaque(banner));
  }
  lines.push(sepEq());

  const dt = new Date(payload.emitidoEm || Date.now());
  lines.push(corpo(col2("Nro:", payload.numeroVenda || "")));
  lines.push(corpo(col2("Data:", `${dt.toLocaleDateString("pt-BR")} ${dt.toLocaleTimeString("pt-BR")}`)));
  if (payload.operador) lines.push(corpo(col2("Operador:", tx(payload.operador))));
  if (payload.nomeCliente && payload.nomeCliente !== "Consumidor") {
    lines.push(corpo(col2("Cliente:", tx(payload.nomeCliente).slice(0, 28))));
  }
  if (payload.cpfCliente) lines.push(corpo(col2("CPF:", toThermalDoc(payload.cpfCliente))));
  if (payload.cnpjCliente) lines.push(corpo(col2("CNPJ:", toThermalDoc(payload.cnpjCliente))));
  const enderecoCupom = tx(
    payload.enderecoCliente || payload.enderecoEntrega || "",
  ).trim();
  if (enderecoCupom) {
    lines.push(sepDash());
    lines.push(corpo("Endereco entrega:"));
    for (const line of wrapThermalText(enderecoCupom, COLS)) {
      lines.push(corpo(line));
    }
  }
  const obsCupom = tx(payload.observacao || "").trim();
  if (obsCupom) {
    if (!enderecoCupom) lines.push(sepDash());
    lines.push(corpo("Obs:"));
    for (const line of wrapThermalText(obsCupom, COLS)) {
      lines.push(corpo(line));
    }
  }

  lines.push(sepDash());
  lines.push(linhaCorpo(buildCupomItemHeader(COLS)));
  lines.push(sepDash());

  itens.forEach((item, idx) => {
    const nome = tx(buildCupomItemDescription(item.codigo, item.nome));
    const total = item.total ?? Number(item.precoUnitario) * Number(item.quantidade);
    const valUnit = Number(item.precoUnitario).toLocaleString("pt-BR", {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2,
    });
    const valTotal = Number(total).toLocaleString("pt-BR", {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2,
    });
    for (const line of buildCupomItemLines({
      cols: COLS,
      idx,
      nome,
      valUnit,
      valTotal,
    })) {
      lines.push(corpo(line));
    }
    if (item.porPeso) {
      const casasKg = Math.round(Number(item.quantidade) * 10000) % 10 === 0 ? 3 : 4;
      const kg = Number(item.quantidade).toLocaleString("pt-BR", {
        minimumFractionDigits: casasKg,
        maximumFractionDigits: casasKg,
      });
      lines.push(corpo(`   ${kg} kg x ${fmtR$(item.precoUnitario)}/kg`));
    } else if (Number(item.quantidade) > 1) {
      lines.push(corpo(`   ${item.quantidade} un x ${fmtR$(item.precoUnitario)}`));
    }
  });

  const desconto = Number(payload.desconto || 0);
  const encargos = Array.isArray(payload.encargos)
    ? payload.encargos.filter((e) => Number(e?.valor || 0) > 0)
    : [];
  const acrescimo = encargos.length > 0
    ? encargos.reduce((s, e) => s + Number(e.valor || 0), 0)
    : Number(payload.acrescimo || 0);
  const totalFinal = Number(payload.total || 0);
  const subtotal = totalFinal + desconto - acrescimo;
  const pagamentos =
    Array.isArray(payload.pagamentos) && payload.pagamentos.length > 0
      ? payload.pagamentos
      : [
          {
            forma: payload.formaPagamento || "dinheiro",
            valor: Number(payload.valorRecebido || 0) > 0 ? Number(payload.valorRecebido) : totalFinal,
            troco: Number(payload.troco || 0),
            pixCopiaCola: payload.pixCopiaCola,
          },
        ];
  const valorRecebido = Number(
    payload.valorRecebido ||
      pagamentos.reduce((s, pg) => s + Number(pg.valor || 0), 0),
  );
  let troco = Number(payload.troco ?? 0);
  if (!troco) {
    troco = pagamentos.reduce((s, pg) => s + Number(pg.troco || 0), 0);
  }
  if (!troco && valorRecebido > totalFinal) {
    troco = valorRecebido - totalFinal;
  }

  lines.push(sepDash());
  if (desconto > 0 || acrescimo > 0) {
    lines.push(corpo(col2("Subtotal:", fmtR$(subtotal))));
  }
  if (desconto > 0) {
    lines.push(destaque(col2("Desconto:", "- " + fmtR$(desconto))));
  }
  if (encargos.length > 0) {
    for (const e of encargos) {
      lines.push(destaque(col2(`${String(e.descricao || "Acréscimo").slice(0, 28)}:`, "+ " + fmtR$(e.valor))));
    }
  } else if (acrescimo > 0) {
    lines.push(destaque(col2("Acréscimo:", "+ " + fmtR$(acrescimo))));
  }
  if (!(compacto && profile.collapseTotalSeps)) {
    lines.push(sepEq());
  }
  lines.push(ceDestaque(`TOTAL: ${fmtR$(totalFinal)}`));
  if (!(compacto && profile.collapseTotalSeps)) {
    lines.push(sepEq());
  } else {
    lines.push(sepDash());
  }

  for (const pg of pagamentos) {
    const label = LABEL_PGTO[pg.forma] || String(pg.forma || "").toUpperCase();
    const aplicado = Number(pg.valor || 0) - Number(pg.troco || 0);
    if (label) lines.push(corpo(col2("Pagamento:", `${label} ${fmtR$(aplicado)}`)));
    if (pg.forma === "pix" && pg.pixCopiaCola) {
      lines.push("</linha_simples>");
      lines.push(ceCorpo("PIX Copia e Cola"));
      lines.push(tagQrCodeSeguro(String(pg.pixCopiaCola)));
      lines.push("</linha_simples>");
    }
  }

  if (troco > 0) {
    lines.push(corpo(col2("Recebido:", fmtR$(valorRecebido))));
    lines.push(sepDash());
    lines.push(ceDestaque(`TROCO: ${fmtR$(troco)}`));
    lines.push(sepDash());
  }

  const totalVols = itens.reduce((s, i) => s + Number(i.quantidade || 0), 0);
  if (!(compacto && profile.omitVolumes)) {
    lines.push(corpo(col2("Volumes:", `${Math.round(totalVols)} item(ns)`)));
  }

  if (isFiscal) {
    try {
      const { resolverIbptCupom, formatarTextoIbptCupom } = require("../fiscalIbpt");
      const ibpt = resolverIbptCupom(payload);
      const textoIbpt = ibpt ? formatarTextoIbptCupom(ibpt, totalFinal) : "";
      if (textoIbpt) {
        lines.push(sepDash());
        lines.push(ceCorpo(textoIbpt));
      }
    } catch (_) {}
    if (!(compacto && profile.compactChaveProtocolo)) {
      lines.push(sepDash());
    } else if (!profile.collapseTotalSeps) {
      lines.push(sepDash());
    }
    lines.push(ceDestaque(tituloBlocoDocumentoFiscal(payload.chaveNfe)));
    const linhaNs = payload.numeroNfe
      ? linhaNumeroSerieDocumento(payload.chaveNfe, payload.numeroNfe, payload.serieNfe, {
          seriePadrao: seriePadraoCupom(),
        })
      : "";
    for (const idLine of linhasIdDocumentoFiscal({
      linhaNumeroSerie: linhaNs,
      protocolo: payload.protocolo,
      cols: COLS,
      compact: !!(compacto && profile.compactChaveProtocolo),
    })) {
      lines.push(corpo(idLine));
    }
    if (!(compacto && profile.compactChaveProtocolo)) {
      lines.push("</linha_simples>");
    }
    lines.push(ceCorpo("Chave de acesso"));
    for (const line of formatChaveLines(payload.chaveNfe, COLS)) {
      lines.push(ceCorpo(line));
    }

    const qr = resolverQrCodeNfce(payload);
    const portal =
      qr != null
        ? `Consulte em ${portalConsultaDocumento(payload.chaveNfe, qr)}`
        : null;
    const qrMsg = resolveQrMensagensCompact(profile, { portalLine: portal });
    if (qrMsg.portalLine) lines.push(ceCorpo(qrMsg.portalLine));
    if (qr && isNfceModelo65(payload.chaveNfe)) {
      if (!qrMsg.omitSeps) lines.push("</linha_simples>");
      if (qrMsg.qrLabelBefore) lines.push(ceCorpo(qrMsg.qrLabelBefore));
      lines.push(tagQrCodeSeguro(qr));
      if (!qrMsg.omitSeps) lines.push("</linha_simples>");
      if (qrMsg.qrLabelAfter) lines.push(ceCorpo(qrMsg.qrLabelAfter));
    }
    renderBarcodesPayload(payload).forEach((bc) => lines.push(bc));
  } else {
    const extras = renderBarcodesPayload(payload);
    if (extras.length) {
      lines.push(sepDash());
      extras.forEach((bc) => lines.push(bc));
    }
  }

  if (compacto && profile.compactFooter) {
    for (const t of footerAcbrTagsCompact(profile, { ceCorpo })) {
      lines.push(t);
    }
  } else {
    // PADRAO — sequência histórica (não alterar).
    lines.push("</linha_simples>");
    lines.push(ceCorpo(FOOTER.obrigado));
    lines.push(ceCorpo(FOOTER.volte));
    lines.push(ceCorpo(FOOTER.pdv));
  }

  lines.push(tagCorte());

  return lines.join("\n") + "\n";
}

function renderPaginaTeste() {
  const cfg = require("./printerLocalConfig").ler();
  const logo = require("./printerLogo").ler();
  const logoLine = logo.ativo ? "Logo: configurado (BMP)" : "Logo: nao configurado";
  let versao = "1.0.0";
  try {
    versao = require("../../package.json").version || versao;
  } catch (_) {}
  const factory = require("./factory");
  const driver = factory.getDriverInfo?.() || {};
  const { modoContraste } = require("./cupomContraste");
  const perfil = cfg.cupomLayoutPerfil || "PADRAO";
  const pageCode = cfg.pageCode != null ? String(cfg.pageCode) : "?";
  return `</zera>
</linha_dupla>
${tagLogoHeader()}${ceDestaque("TESTE IMPRESSORA")}
${ceCorpo(`Margin Engine v${versao}`)}
</linha_simples>
Driver: ${driver.label || driver.provider || "PosPrinter"}
Modelo: ${cfg.modelo}
Porta: ${cfg.porta}
Contraste: ${modoContraste()}
Largura: ${cfg.colunas || getThermalCols()} colunas (${Number(cfg.colunas) <= 32 ? "58mm" : "80mm"})
Perfil cupom: ${perfil}
PaginaDeCodigo: ${pageCode}
${logoLine}
</linha_simples>
Texto corpo — Ç Ã Á É Ê Ó Ú ° R$ acentuação UTF-8
${destaque("NEGRITO (destaque)")}  <e>EXPANDIDO</e>  <c>CONDENSADO</c>
</linha_simples>
${ceCorpo("QR Code NFC-e teste")}
${tagQrCodeSeguro("https://marginengine.com.br/teste-impressora")}
</linha_simples>
${ceCorpo("PIX Copia e Cola teste")}
${tagQrCodeSeguro("00020126580014br.gov.bcb.pix0136123e4567-e12b-12d1-a456-426655440000")}
</linha_simples>
${ceCorpo("Codigos de barras")}
${tagBarcode("EAN13", "7894900011517") || ""}
${tagBarcode("EAN8", "96385074") || ""}
${tagBarcode("CODE128", "MARGIN-TESTE-128") || ""}
</linha_simples>
${ceCorpo("Gaveta + corte parcial abaixo")}
${tagCorte("partial")}
`;
}

module.exports = {
  renderCupomTags,
  renderPaginaTeste,
  renderBarcodesPayload,
  tagQrCodeSeguro,
  getThermalCols,
};
