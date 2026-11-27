"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const { assertNt2026005RoundTrip } = require("../fiscal/drivers/acbrLibDriver");

const INI = `[Emitente]
tpRegimeIBSCBS=1

[Produto001]
cAtivSN=01

[gTribSN001]
[gIBSSN001]
pIBSSN=1.2500
vIBSSN=1.25
[gCBSSN001]
pCBSSN=2.7500
vCBSSN=2.75
`;

test("aceita XML que preserva integralmente a NT 2026.005", () => {
  const xml = `<NFe><emit><tpRegimeIBSCBS>1</tpRegimeIBSCBS></emit><det><prod><cAtivSN>01</cAtivSN></prod><imposto><IBSCBS><gTribSN><gIBSSN><pIBSSN>1.2500</pIBSSN></gIBSSN><gCBSSN><pCBSSN>2.7500</pCBSSN></gCBSSN></gTribSN></IBSCBS></imposto></det></NFe>`;
  assert.doesNotThrow(() => assertNt2026005RoundTrip(xml, INI));
});

test("bloqueia antes da rede quando a ACBrLib descarta gTribSN", () => {
  const xml = `<NFe><emit><tpRegimeIBSCBS>1</tpRegimeIBSCBS></emit><det><prod><cAtivSN>01</cAtivSN></prod></det></NFe>`;
  assert.throws(
    () => assertNt2026005RoundTrip(xml, INI),
    (error) =>
      error?.permanente === true &&
      error?.motivoFiscal === "ACBR_NT_2026005_INCOMPATIVEL" &&
      /gTribSN/.test(error.message),
  );
});

test("reconhece gTribSN implícito pelos grupos filhos", () => {
  const withoutEmptyParent = INI.replace("[gTribSN001]\n", "");
  assert.throws(
    () => assertNt2026005RoundTrip("<NFe/>", withoutEmptyParent),
    /gTribSN/,
  );
});

test("não interfere em documento que não usa a NT 2026.005", () => {
  assert.doesNotThrow(() =>
    assertNt2026005RoundTrip("<NFe><emit/><det/></NFe>", "[Emitente]\nCRT=1\n"),
  );
});
