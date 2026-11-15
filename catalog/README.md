# Catálogo R36SPORTSBR STORE & HUB

Este é o **catálogo próprio** do projeto. Não contém nenhum jogo de exemplo ou link inventado.

## Adicionar um port

Inclua um objeto na lista `ports` de `catalog.json` com os dados reais do jogo. Exemplo apenas ilustrativo (não deve ser publicado como jogo real):

```json
{
  "id": "identificador-unico",
  "name": "Nome do port",
  "category": "acao",
  "description": "Descrição do port",
  "version": "1.0",
  "download_url": "https://seu-servidor.example/arquivo.zip",
  "cover": "https://seu-servidor.example/capa.png",
  "size_bytes": 123456,
  "sha256": "hash SHA-256 real do arquivo"
}
```

Os endereços e valores acima são **apenas marcadores ilustrativos**. Não adicionar como item real sem confirmar download, capa, tamanho e integridade.

A versão 0.0.4-beta original já implementa carregamento de catálogo JSON remoto e um catálogo embutido como fallback. Se o repositório continuar **privado**, o endereço `raw.githubusercontent.com` não poderá ser consultado sem autenticação pelo console; a leitura remota funcionará quando a fonte estiver publicamente acessível.

## Créditos e licença

O código da loja permanece GPL-3.0. O catálogo é gerido pela R36SPORTSBR STORE & HUB. Créditos de referência do projeto: **Baseado no R36S PORT HUB, por Lag do Lira** — https://youtube.com/@lagdolira.
