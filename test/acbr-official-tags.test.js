#!/usr/bin/env node
const assert = require("node:assert/strict");

const { payloadCupom12, stubPrinterCols } = require("./fixtures/cupomLayout12");

stubPrinterCols(48, "PADRAO");

const { renderCupomTags } = require("../print/cupomAcbrTags");
const { tagBarcode, tagQrCode } = require("../print/acbrTags");
const { qrPrecisaBmp } = require("../print/qrCodeAcbrBmp");
const { resolveModeloAcbrSeguro } = require("../print/printerModelMap");
const { medirTags } = require("../print/cupomLayoutMetrics");

const payload = payloadCupom12(2, { fiscal: true, perfil: "PADRAO" });
payload.exibirLogo = false;
const tags = renderCupomTags(payload);

// URL NFC-e com pipes deve permanecer íntegra no comando QR nativo do ACBr.
assert.match(payload.qrcodeNfe, /\|/);
assert.ok(tags.includes(`<qrcode>${payload.qrcodeNfe}</qrcode>`));
assert.ok(!tags.includes("{{ME_QR_BMP}}"));
assert.ok(!tags.includes("<bmp>"));
assert.equal(medirTags(tags).qrCount, 1, "métrica deve reconhecer o QR nativo");

// TACBrTagProcessor compara o nome completo: atributos XML seriam ignorados.
assert.doesNotMatch(tags, /<(?:qrcode|barcode|bmp)\s+[^>]*>/i);
assert.match(tags, /<qrcode_tipo>2<\/qrcode_tipo>/);
assert.match(tags, /<qrcode_largura>\d+<\/qrcode_largura>/);
assert.match(tags, /<qrcode_error>[0-3]<\/qrcode_error>/);

// Centralização física: ESC a centro e retorno explícito à esquerda.
assert.match(tags, /<\/ce><e><n>LOJA DEMO<\/n><\/e><\/ae>/);
assert.match(tags, /<\/ce><n>\*\*\* SEGUNDA VIA \*\*\*<\/n><\/e><\/ae>|<\/ce><n>CUPOM FISCAL NFC-e<\/n><\/ae>/);
assert.doesNotMatch(tags, /<ce>[\s\S]*\n[\s\S]*<\/ce>/);

// Barcode também usa os blocos oficiais, sem a tag inexistente <barcode>.
const barcode = tagBarcode("CODE128", "ABC123", {
  altura: 40,
  largura: 2,
  exibeCodigo: false,
});
assert.equal(
  barcode,
  "</ce><barra_mostrar>0</barra_mostrar><barra_largura>2</barra_largura>" +
    "<barra_altura>40</barra_altura><code128>ABC123</code128></ae>",
);

const qr = tagQrCode("abc|2|1", { tipo: 2, moduleSize: 4, errorLevel: "M" });
assert.ok(qr.includes("<qrcode>abc|2|1</qrcode>"));
assert.ok(qr.startsWith("</ce>"));
assert.ok(qr.endsWith("</ae>"));

const prevBmp = process.env.PRINTER_QR_BMP;
delete process.env.PRINTER_QR_BMP;
assert.equal(qrPrecisaBmp(payload.qrcodeNfe), false);
if (prevBmp !== undefined) process.env.PRINTER_QR_BMP = prevBmp;

// Hooks USB/DLL opcionais nunca mudam o protocolo de RAW/TCP/COM para ppTexto.
assert.equal(resolveModeloAcbrSeguro("1", "/hooks-x86"), "1");

console.log("acbr-official-tags.test.js ok");
