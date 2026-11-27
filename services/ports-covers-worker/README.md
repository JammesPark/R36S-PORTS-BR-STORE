# Repositório de capas — R36SPORTSBR STORE (Experimental)

**Estado em 27/11/2026:** bucket R2 criado, Worker ativo e **134 de 138 capas confirmadas**. Nenhuma OTA publicada.

## Infraestrutura
- R2 **privado**, separado da ROM Store: `r36s-ports-br-store-covers`.
- Worker (GET/HEAD somente): `https://r36s-ports-br-covers.james-spanico.workers.dev`.
- `/health`: status do serviço e número de capas cadastradas.
- Caminhos permitidos: apenas os 138 `covers/<id>_<hash>.<ext>` enumerados em `src/index.js`.
- `catalogo_capas.json`: nome, URL original do Archive e objeto correspondente do R2.
- O Worker valida assinatura real de JPEG, PNG e WebP, independentemente da extensão, e guarda o MIME correto em R2. Tamanho máximo: 2 MiB.
- O bucket não usa `r2.dev` público: o acesso passa exclusivamente pelo Worker, sem endpoint de gravação.

## Uso pela loja
- `game/core/cover_urls.lua`: mapa **somente das 134 imagens efetivamente validadas**.
- `game/core/catalog.lua`: reescreve URLs apenas do catálogo próprio (`r36sbr`); mantém `cover_archive` como fallback.
- `game/core/covers.lua`: tenta Archive.org uma vez se o Worker não responder; cache local e retomada na reconexão.
- Arquivos `.7z` e catálogo de Lag do Lira continuam totalmente independentes.
- O catálogo próprio contém **138 ports** na `experimental`; a branch `main` e o catálogo público também receberam os 20 jogos inicialmente aprovados, enquanto os 14 adicionais aguardam a última validação e usa a cópia embutida em `game/catalog/catalog.json` (flag `EXPERIMENTAL_CATALOG_LOCAL`), pois o repositório de código é privado e a OTA pública ainda mantém a versão aprovada. A flag deve ser revertida antes de promover mudanças à `main`.

## 4 pendências de origem
As URLs abaixo retornaram **HTTP 403** e os metadados do item não listaram as capas. A loja mantém suas URLs originais até serem corrigidas:
1. `https://archive.org/download/aestheta/Aestheta.png`
2. `https://archive.org/download/descent-1795118297/Descent.png`
3. `https://archive.org/download/descent-1795118971/Descent.png`
4. `https://archive.org/download/farming-simulator-14/Farming%20Simulator%2014.webp`

O quarto arquivo é WebP: antes de ativar na loja, converter para PNG/JPEG e atualizar o link no Archive e no catálogo. O cliente do R36S valida apenas PNG/JPEG.

## Testes / manutenção
- Validar código: `luajit tools/tests/test_covers_experimental.lua` e `luajit tools/tests/test_cover_redirect.lua`.
- Aquecer/validar R2: `python3 services/ports-covers-worker/tools/warm_covers.py` (sem autenticação; apenas GET).
- O workflow `covers-r2-warm.yml` documenta as quatro origens pendentes e não possui token, acesso de escrita no GitHub ou publicação de release.
- Ao adicionar port/capa, incluir entrada no manifesto, atualizar o mapa fixo do Worker, aquecer/verificar o novo objeto e **só então** adicionar seu link em `game/core/cover_urls.lua`. Não redirecionar novas capas sem testar.
- Não adicionar chaves Cloudflare ao repositório. Publicação do Worker por Wrangler/Cloudflare após revisão.
- **Não alterar `main` nem `R36SPORTSBR-STORE-UPDATES` sem aprovação.**

Base do projeto: R36S PORT HUB, por Lag do Lira. Créditos e licença GPL-3.0 preservados.
