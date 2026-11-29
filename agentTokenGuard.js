/** Valida a credencial física e, quando informado, o terminal da operação. */
function validarAcessoAgente({ config, obrigatorio, token, dispositivoEsperado }) {
  if (obrigatorio && (!token || !config.agentToken || token !== config.agentToken)) {
    return {
      status: 401,
      body: {
        erro: "Token do agente ausente ou inválido. Reative o terminal pelo painel para sincronizar o token.",
      },
    };
  }
  if (
    dispositivoEsperado != null &&
    String(dispositivoEsperado) !== String(config.dispositivoId || "")
  ) {
    return {
      status: 409,
      body: {
        erro: "O agente pertence a outro terminal. Confira a ativação deste caixa antes de vender ou emitir.",
        codigo: "AGENTE_TERMINAL_DIVERGENTE",
      },
    };
  }
  return null;
}

module.exports = { validarAcessoAgente };
