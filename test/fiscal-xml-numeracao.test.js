const { test, after } = require("node:test");
const assert = require("node:assert/strict");
const fs = require("fs");
const os = require("os");
const path = require("path");

const dir = fs.mkdtempSync(path.join(os.tmpdir(), "fiscal-xml-num-"));
process.env.FISCAL_NUMERACAO_DB = path.join(dir, "numeracao.db");
process.env.PDV_DISPOSITIVO_ID = "terminal-teste";
const cnpj = "12345678000199";
const { PATHS } = require("../marginPaths");
const xmlAnterior = PATHS.xml;
PATHS.xml = dir;
const { lerXmlAutorizado, maiorNumeroXml } = require("../fiscalXmlNumeracao");
const numeracao = require("../fiscalNumeracao");

after(() => {
  PATHS.xml = xmlAnterior;
  fs.rmSync(dir, { recursive: true, force: true });
});

function xml({ modelo = "65", serie = 1, numero = 3811, cStat = "100", emitente = cnpj, tpAmb = "1" } = {}) {
  const chave = `312611${emitente}${modelo}${String(serie).padStart(3, "0")}${String(numero).padStart(9, "0")}1${"12345678"}0`;
  return `<?xml version="1.0"?><nfeProc xmlns="http://www.portalfiscal.inf.br/nfe"><NFe><infNFe Id="NFe${chave}"><ide><mod>${modelo}</mod><serie>${serie}</serie><nNF>${numero}</nNF><tpAmb>${tpAmb}</tpAmb></ide><emit><CNPJ>${emitente}</CNPJ></emit></infNFe></NFe><protNFe><infProt><chNFe>${chave}</chNFe><cStat>${cStat}</cStat></infProt></protNFe></nfeProc>`;
}

test("lê XML autorizado independentemente do nome do arquivo", () => {
  const d = lerXmlAutorizado(xml({ modelo: "55", serie: 2, numero: 139 }), "exportacao-outro-sistema.xml");
  assert.deepEqual({ modelo: d.modelo, serie: d.serie, numero: d.numero }, { modelo: "55", serie: 2, numero: 139 });
  assert.equal(lerXmlAutorizado(xml({ cStat: "101" })), null);
  assert.equal(lerXmlAutorizado(xml().replace("<nNF>3811</nNF>", "<nNF>3812</nNF>")), null);
});

test("varredura separa emitente, modelo, série e ambiente", () => {
  fs.writeFileSync(path.join(dir, "ultimo-nfce.xml"), xml());
  fs.writeFileSync(path.join(dir, "ultimo-nfe.xml"), xml({ modelo: "55", serie: 2, numero: 139 }));
  fs.writeFileSync(path.join(dir, "outro-cnpj.xml"), xml({ numero: 999999, emitente: "98765432000199" }));
  fs.writeFileSync(path.join(dir, "homologacao.xml"), xml({ numero: 999998, tpAmb: "2" }));
  fs.writeFileSync(path.join(dir, "nao-autorizada.xml"), xml({ numero: 999997, cStat: "101" }));
  assert.equal(maiorNumeroXml(dir, { cnpj, modelo: "65", serie: "1", tpAmb: "1" }), 3811);
  assert.equal(maiorNumeroXml(dir, { cnpj, modelo: "55", serie: "2", tpAmb: "1" }), 139);
});

test("XML copiado após a primeira varredura é percebido na próxima emissão", () => {
  assert.equal(maiorNumeroXml(dir, { cnpj, modelo: "55", serie: "2", tpAmb: "1" }), 139);
  fs.writeFileSync(path.join(dir, "migrado-agora.xml"), xml({ modelo: "55", serie: 2, numero: 140 }));
  assert.equal(maiorNumeroXml(dir, { cnpj, modelo: "55", serie: "2", tpAmb: "1" }), 140);
});

test("bootstrap nunca reduz contador existente quando os XML copiados são mais antigos", () => {
  numeracao.definirUltimoNumero("1", 4000, "65");
  assert.equal(numeracao.bootstrapDesdeXmlCanonicos("1", "65", { cnpjEmitente: cnpj, tpAmb: "1" }), 3811);
  assert.equal(numeracao.consultarUltimo("1", "65"), 4000);
  assert.equal(numeracao.reservarProximoNumero("1", "65").numero, 4001);
  assert.equal(numeracao.bootstrapDesdeXmlCanonicos("2", "55", { cnpjEmitente: cnpj, tpAmb: "1" }), 140);
  assert.equal(numeracao.reservarProximoNumero("2", "55").numero, 141);
});
