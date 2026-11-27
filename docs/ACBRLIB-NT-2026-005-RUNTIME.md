# ACBrLib NFe — NT 2026.005

## Escopo

Este documento é exclusivo do produto `agente-local` (versão 1.0.240). Ele
não deve ser confundido com o `margin-edge-agent`.

O `agente-local` usa `@projetoacbr/acbrlib-nfe-node` e a classe
`ACBrLibNFeMT`. Por isso, o artefato compatível é a DLL **Win64 / Cdecl / MT**:

`C:\ACBr\Projetos\ACBrLib\Fontes\NFe\bin\Windows\MT\Cdecl\ACBrNFe64.dll`

| Propriedade | Valor validado em 27/11/2026 |
| --- | --- |
| arquitetura | PE x64 |
| ABI | MT / Cdecl |
| versão ACBrLib | `1.5.0.503` |
| SHA-256 | `8F876FE538F8ABE53A8B980FEE5C2459B427A44A6A190E4E11621A4C9E98FA19` |

A variante ST/Cdecl não é intercambiável com essa DLL e não deve ser
distribuída com o agente.

## Schemas

Os schemas de NFe são sincronizados de
`C:\ACBr\Exemplos\ACBrDFe\Schemas\NFe` para
`acbrlib/data/Schemas/NFe`. O conjunto validado possui 207 XSD e inclui:

- `tpRegimeIBSCBS` e `cAtivSN` em `leiauteNFe_v4.00.xsd`;
- `gTribSN`, `gIBSSN` e `gCBSSN` em `DFeTiposBasicos_v1.00.xsd`.

Os schemas de NFSe do agente são preservados. O bundle
`vendor/schemas.zip` é um ZIP verdadeiro, validado pela assinatura `PK` e
pela leitura integral do diretório central. SHA-256 atual:

`4A7DE3597AE92BD94153803D3E7A98F13E77F5A2E09C7B3A79B8A5421C7A074D`

## Proteções de emissão

O driver executa o seguinte fluxo antes de abrir comunicação com a SEFAZ:

1. carrega o `documentIni` recebido do Margin Engine;
2. assina o documento;
3. valida o XML contra os XSD;
4. obtém o XML novamente pela ACBrLib;
5. confirma o round-trip de `tpRegimeIBSCBS`, `cAtivSN`, `gTribSN`,
   `pIBSSN` e `pCBSSN`;
6. bloqueia permanentemente com motivo
   `ACBR_NT_2026005_INCOMPATIVEL` se a DLL descartar qualquer campo;
7. somente depois permite o envio.

O kill switch fiscal também remove os grupos do Simples Nacional
(`gTribSN`, `gIBSSN`, `gCBSSN` e totalizadores) quando a Reforma Tributária
não está liberada ou o backend está indisponível no flush.

## Backup e validação

O payload anterior foi preservado em:

`C:\ProgramData\MarginEngine\Backups\agente-local-nt-2026-005`

Evidências da atualização:

- DLL MT inicializada e finalizada em três ciclos nativos;
- 207 XSD de NFe presentes no fonte e no bundle;
- integridade completa do ZIP aprovada;
- testes de round-trip, kill switch e bundle aprovados;
- nenhum documento enviado à SEFAZ durante a atualização;
- nenhum instalador gerado nesta etapa.

Não havia serviço Windows do `agente-local` instalado ou em execução neste
terminal; portanto a mudança foi aplicada ao fonte e ao payload de build, sem
interromper o `Margin Edge Agent`.
