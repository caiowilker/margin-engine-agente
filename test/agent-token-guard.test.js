const { test } = require("node:test");
const assert = require("node:assert/strict");
const { validarAcessoAgente } = require("../agentTokenGuard");

const config = { agentToken: "token-caixa-1", dispositivoId: 17 };

test("aceita token e dispositivo do mesmo caixa", () => {
  assert.equal(validarAcessoAgente({ config, obrigatorio: true, token: "token-caixa-1", dispositivoEsperado: "17" }), null);
});

test("recusa credencial de outro agente", () => {
  const falha = validarAcessoAgente({ config, obrigatorio: true, token: "token-caixa-2", dispositivoEsperado: "17" });
  assert.equal(falha.status, 401);
});

test("recusa dispositivo divergente mesmo com token válido", () => {
  const falha = validarAcessoAgente({ config, obrigatorio: true, token: "token-caixa-1", dispositivoEsperado: "18" });
  assert.equal(falha.status, 409);
  assert.equal(falha.body.codigo, "AGENTE_TERMINAL_DIVERGENTE");
});

test("mantém compatibilidade de chamadas antigas sem identificador", () => {
  assert.equal(validarAcessoAgente({ config, obrigatorio: true, token: "token-caixa-1" }), null);
});

test("agente ainda não ativado recusa operação destinada a outro dispositivo", () => {
  const falha = validarAcessoAgente({
    config: { agentToken: null, dispositivoId: null },
    obrigatorio: false,
    dispositivoEsperado: "17",
  });
  assert.equal(falha.status, 409);
});
