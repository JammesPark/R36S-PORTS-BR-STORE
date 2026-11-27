# Capas da PORTS BR STORE — Experimental

Estado em 27/11/2026: **134 de 136 capas confirmadas** no Cloudflare R2.

## Infraestrutura
- Bucket privado exclusivo: `r36s-ports-br-store-covers`, separado da ROM Store.
- Worker: `https://r36s-ports-br-covers.james-spanico.workers.dev`.
- O Worker permite somente GET/HEAD das 136 chaves enumeradas em `src/index.js` e valida a assinatura real das imagens.
- `catalogo_capas.json` contém 136 capas e suas URLs originais.
- A loja na Experimental usa as 134 capas validadas via `game/core/cover_urls.lua`, com fallback para Archive.org.
- Os arquivos `.7z` permanecem hospedados no Archive.org.

## Sem jogos duplicados
- Duas entradas antigas e inacessíveis de **Descent (arquivo 1/2)** foram retiradas do catálogo e do manifesto. A entrada validada `descent-1795527815` foi mantida com nome **Descent** e mesmo ID (preserva o vínculo de instalações anteriores desta entrada).
- **Descent 2** e **Descent 3** são jogos diferentes e continuam.
- Outras publicações repetidas no Archive.org (Evoland - Legendary Edition, Brave Dogs Road e Crystalien Conflict Remake) nunca foram duplicadas no catálogo.
- O catálogo oficial agora tem **136 ports únicos** após aprovação dos testes.

## Pendências finais — somente duas capas
1. Aestheta: `https://archive.org/download/aestheta/Aestheta.png`
2. Farming Simulator 14: `https://archive.org/download/farming-simulator-14/Farming%20Simulator%2014.webp` — converter imagem para PNG ou JPEG ao recuperar.

Resolver apenas no fechamento das melhorias. Não alterar o catálogo do Lira, a ROM Store, o código `main` nem a OTA do aplicativo durante testes de capas.

## Manutenção
- Auditar R2: `python3 services/ports-covers-worker/tools/warm_covers.py`.
- Testes: `python3 tools/tests/test_catalog_124.py`, `luajit tools/tests/test_cover_redirect.lua`, `luajit tools/tests/test_covers_experimental.lua`.
- Atualizações no código da loja continuam isoladas na branch `experimental`; publicação de versões do aplicativo e `update.json` dependem de aprovação.

Base GPL-3.0 do R36S PORT HUB, por Lag do Lira. Atribuição preservada.
