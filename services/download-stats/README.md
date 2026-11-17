# Contador global de downloads — R36SPORTSBR STORE

Backend opcional em Cloudflare Workers + D1. Este diretorio inclui codigo,
migracao SQL e testes, mas a API **nao foi implantada**.

## Regras

- Cada novo download de jogo concluido pela STORE gera um event_id unico (+1).
- Se o mesmo jogo for baixado novamente, gera novo ID (+1).
- Se o mesmo evento for reenviado, o SQL ignora o ID repetido (nao soma).
- Downloads incompletos/cancelados/com erro, instalacoes locais e utilitarios
  nao geram evento.
- Os catalogos lira e r36sbr possuem chaves separadas.
- O ranking global combina ambas as fontes: Top 5 ordenado por downloads.
- Sem URL ou com a API fora do ar, os eventos ficam no SD e sao
  sincronizados posteriormente, sem afetar download ou instalacao.
- Nenhum dado pessoal nem identificador persistente do console e salvo.
  Os registros contem somente event_id aleatorio, catalog e port_id.

## Implante em sua conta Cloudflare

No diretorio services/download-stats, usando Node.js e uma conta Cloudflare:

1. npx wrangler login
2. npx wrangler d1 create r36sportsbr-download-stats
3. Substitua o database_id em wrangler.toml pelo ID retornado.
4. npx wrangler d1 execute r36sportsbr-download-stats --remote --file=./schema.sql
5. npx wrangler deploy
6. Teste HTTPS: /health (deve retornar ok=true), /v1/top (ranking vazio inicialmente).

A URL base HTTPS (sem barra final) deve ser configurada em
game/config.lua -> C.STATS_API_URL; ou no arquivo stats_url.txt dentro
da pasta r36sportsbrstore/ no cartao (uma linha HTTPS).

Nenhum token de administrador deve ser colocado em um ZIP da STORE.

## API

POST /v1/events:
{"events":[{"event_id":"32-hex","catalog":"r36sbr","port_id":"jogo-id"}]}
Resposta: {"acknowledged":["32-hex"]} mesmo que o ID ja exista.
Ate 10 eventos por requisicao; todas as gravacoes sao transacionais.

GET /v1/top?catalog=all
Lista 5 maiores totais: [{catalog,port_id,downloads},...].
Tambem catalog=lira ou catalog=r36sbr.

GET /v1/count?catalog=r36sbr&port_id=jogo-id
Total por port, inclusive zero.

GET /health
Verifica ligacao com banco.

## Limitacoes e seguranca

A API recebe eventos enviados pelo proprio aplicativo, nao possui provas
externas de que o download ocorreu; um terceiro pode falsificar pedidos.
Antes de chamar as estatisticas de auditadas, configurar limitacao de taxa
e protecoes antiabuso no Cloudflare. Nunca incluir senha de escrita
compartilhada no codigo do cliente, pois seria publica.

Cloudflare Workers e D1 possuem cotas gratuitas. Erros de rede, limites
ou indisponibilidade retornam sem ACK e a fila local e preservada.
Limites sao renovados conforme a conta Cloudflare.

Se o cartao for formatado antes da sincronizacao, eventos ainda pendentes
nele podem ser perdidos. Nao e possivel reconstruir retroativamente
downloads antigos feitos em outros consoles.

Os temas Sith e Jedi seguem na fase de conceito HTML. A integracao da
interface Top 5 sera feita depois que a API estiver ativada.

## Testes

node --test test.mjs
