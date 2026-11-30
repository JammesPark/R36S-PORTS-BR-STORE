# R36SPORTSBR STORE

Loja independente de ports e ferramentas para o R36S, construída como uma versão modificada do projeto de Lag do Lira, publicada sob **GPL-3.0**.

> **Baseado no R36S PORT HUB, por Lag do Lira**  
> https://youtube.com/@lagdolira

**Status:** versão 0.6.7-beta

**Temas:** Force Nexus — Jedi e Sith incluídos. Tema Padrão, Neon Grid, Wii Blue e Pastel Pop são opcionais em Configurações → Temas → Baixar Novos Temas. Ao atualizar, o tema legado anteriormente selecionado é preservado offline. com identificadores internos R36SBR; o catálogo próprio e a distribuição de atualizações do aplicativo usa o canal público R36S-PORTS-BR-STORE-UPDATES. Não é uma versão oficial do projeto original.

## Idiomas da interface

A loja permite escolher **Português (Brasil)**, **English**, **Español** e **Русский** na primeira abertura ou em Configurações > Preferências > Idioma. A escolha é salva sem afetar temas, dados ou ports. A tradução espanhola cobre os textos principais; quando uma mensagem ainda não tiver tradução em espanhol, o aplicativo usa a versão inglesa como alternativa. Os catálogos externos podem fornecer descrições em espanhol com `description_es` e `short_es`.

## Downloads de cada versao

O GitHub Actions publica **tres arquivos separados de cada compilacao**:

- `R36SPORTSBR_STORE_<versao>.zip`: pacote completo para instalar manualmente no console.
- `R36SPORTSBR_STORE_<versao>_UPDATE.zip`: atualizacao destinada ao gerenciador da STORE (manifesto + arquivos instalaveis; sem pastas extras). No canal atual e um UPDATE completo, nao incremental.
- `R36SPORTSBR_STORE_<versao>_CODIGO_FONTE.zip`: codigo-fonte completo da **mesma revisao Git**, incluindo `game/` (Lua / LOVE), `tools/`, scripts de testes, documentacao, catalogos, temas, launcher, licencas, avisos de autoria e workflows.

Os tres ZIPs sao disponibilizados como **artefatos do workflow de build** e posteriormente nos Assets da Release publica. Os links de Source code (zip/tar.gz) adicionados automaticamente pelo GitHub sao extras e nao substituem o ZIP de fontes completo. O codigo-fonte nao precisa ser copiado para o SD1/SD2, pois os scripts auxiliares sao ferramentas de desenvolvimento usadas no PC. Os avisos e direitos do projeto original sao preservados.

## Instalação (SD1)

1. Extraia o conteúdo do ZIP de instalação na pasta `/roms/ports/` do cartão do console.
2. Execute `R36S PORTS BR STORE.sh` pelo EmulationStation.
3. O runtime LÖVE 11.5 do PortMaster precisa estar instalado no sistema.

A loja permite selecionar SD1 ou SD2 ao instalar ports. A identificação em Meus Ports, a proteção contra sobreposição e o Analisador SD1/SD2 foram mantidos.
A loja em si usa um diretório próprio: `r36sportsbrstore/`, separado do projeto original, e não o substitui.

## Fontes de download e atualização

A URL de atualização (C.UPDATE_URL) aponta apenas para o repositório público R36S-PORTS-BR-STORE-UPDATES; o catálogo R36S BR continua separado e configurável. Configure URLs próprias em `config.lua` ou nos arquivos de URL descritos nessa configuração. O catálogo local inicial está vazio. A URL de BIOS também não está definida.

## Código-fonte e licença

Distribuído sob **GNU GPL-3.0**. O código Lua editável deve acompanhar as distribuições desta versão. Veja `source/` no pacote de código-fonte, `LICENSE` e `NOTICE.md`. Conserve todos os créditos de autoria e licenças de terceiros. Código-fonte da base: https://github.com/liralflsti-wq/r36s-port-hub

## Avisos

A R36SPORTSBR STORE é independente do projeto de origem. Não está afiliada aos fabricantes do dispositivo, à equipe PortMaster ou aos titulares dos direitos sobre jogos. O usuário deve respeitar a licença de cada conteúdo instalado.

## Alteracoes tecnicas 0.0.4-beta

Os identificadores internos de ambiente (`R36SBR_*`), logs e novos arquivos temporarios usam a identidade da R36SPORTSBR STORE.
As rotinas preservam leitura de alguns marcadores legados para reconhecer temas e recuperar uma operacao do PortMaster interrompida; isso nao reutiliza a identidade visual antiga.
Autores dos temas e ferramentas herdados continuam creditados.

**Pendencias visuais, a pedido do responsavel pela loja:** alterar depois o rotulo `PORT HUB` na tela de informacoes do console e revisar as imagens que ainda exibam a marca antiga.

## Recuperacao de arquivos 0.0.6-beta

Os 30 arquivos do projeto-base que estavam ausentes foram restaurados, preservando as personalizacoes da STORE. A copia integral do catalogo do Lira esta disponivel como contingencia offline, sem modificar o catalogo proprio. O fluxo de importacao destrutiva foi desativado, mantendo o historico. Inventario completo: [docs/preservacao/AUDITORIA.md](docs/preservacao/AUDITORIA.md).

## Versionamento e entregas

A versao oficial da STORE e definida em `game/config.lua` (`C.VERSION` e `C.VERSION_NUM`).
A numeracao da versao, o ZIP instalavel e o manifesto de integridade sao sincronizados pelo GitHub Actions.

- Consultar: `python3 tools/version.py get`
- Validar: `python3 tools/version.py check`
- Nova entrega de correcoes: `python3 tools/version.py bump patch --note "Resumo da entrega"`
- Entrega de novas funcionalidades: `python3 tools/version.py bump minor --note "Resumo da entrega"`

O comando de incremento atualiza a configuracao, o status dos READMEs e o `CHANGELOG.md`. A compilacao gera um `update_manifest.json` novo; manifestos antigos nao devem ser copiados do repositorio.
Isso **nao habilita atualizacao online** sem configurar uma fonte de distribuicao acessivel ao console.

Historico: [CHANGELOG.md](CHANGELOG.md).

## Ferramentas auxiliares adaptadas (0.0.7-beta)

Os geradores de assinaturas DTB, BIOS e artes foram adaptados para a estrutura da STORE. **Executam apenas no ambiente de desenvolvimento** e seus resultados são salvos em `build/`, sem sobrescrever a interface, os catálogos, o launcher, as bases de hardware e BIOS atuais ou as regras de SD1/SD2. Originais e autoria preservados em `docs/preservacao/original/tools/`. Consulte `tools/README.md`.

## Atualizações incrementais (0.0.8-beta → 0.0.9-beta)

O ZIP `_UPDATE.zip` para 0.0.8-beta compara os arquivos instaláveis contra a Release **0.0.7-beta aprovada**, com SHA-256 fixado. Só inclui os arquivos modificados (normalmente `r36sportsbrstore/game.love`) e `update_manifest.json` com `min_version` e `max_version` correspondentes à base `0.0.7`. Para instalação nova ou versões não compatíveis, use o ZIP completo.

A build gera os três pacotes, mas a publicação da Release pública continua **manual**, após teste no console e aprovação da versão. O atualizador protege dados de usuário e executa backup antes da instalação.

## Correção das logos — 0.0.9-beta

Ajustada a posição vertical de `dev_logo` em **Sobre** e ampliado o cabeçalho inicial dos temas Neon Grid Edition, Wii Blue Edition e Pastel Pop Edition, sem trocar suas imagens originais. A atualização online usa o canal público `R36S-PORTS-BR-STORE-UPDATES`; o pacote incremental requer a versão instalada **0.0.8-beta** e troca somente `game.love`, preservando catálogos, configurações e SD1/SD2.

## Popup de atualizações (0.0.10-beta)

A STORE verifica o canal online em segundo plano. Se encontrar versão nova, exibe uma janela na tela inicial com **Atualizar agora** (inicia o download pela internet) e **Agora não** (retorna ao menu). A instalação exige confirmação; nenhum pacote é instalado automaticamente. O banner deslizante continua como lembrete. O workflow de distribuição online gera o UPDATE a partir do último instalador oficial publicado, preserva catálogos, configurações e SD1/SD2, e publica os três pacotes com código-fonte.
