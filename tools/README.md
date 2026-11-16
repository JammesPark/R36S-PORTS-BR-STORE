# Ferramentas de desenvolvimento — R36SPORTSBR STORE

Scripts recuperados e adaptados do **R36S PORT HUB**, por **Lag do Lira**:
https://github.com/liralflsti-wq/r36s-port-hub (GPL-3.0, ver `LICENSE` e `NOTICE.md`).
A loja e a identidade visual permanecem independentes.

| Script | Para que serve |
| --- | --- |
| `tools/make_update.py` | Gera o manifesto completo de hashes SHA-256, uma baseline e pacotes incrementais de atualização para **r36sportsbrstore/** e **R36SPORTSBR STORE.sh**. Não publica nem instala automaticamente. |
| `tools/make_icons.py` | Gera ícones de linha herdados do projeto-base, para inspeção e eventual aproveitamento na loja. |
| `tools/make_system_icons.py` | Gera artes de sistemas/consoles herdadas, para inspeção e eventual aproveitamento. Usa `make_icons.py`. |
| `tools/build.sh` | Empacota `game/` em `game.love`, monta a árvore `build/ports/`, atualiza manifesto completo e gera ZIP instalável. |

## Comandos

```sh
sh tools/build.sh
python3 tools/make_update.py baseline build/ports build/versao-base.json
# Depois de alterar C.VERSION_NUM em game/config.lua e gerar um novo build:
python3 tools/make_update.py incremental --base build/versao-base.json --ports build/ports --out build/atualizacao.zip --desc "Atualização da STORE"
```

Para os geradores de imagens (Pillow: `python3 -m pip install Pillow`):

```sh
python3 tools/make_icons.py
python3 tools/make_system_icons.py
```

**Segurança:** os geradores escrevem por padrão em `build/generated-assets/`, **não** em `game/assets/`. Use `R36SBR_ICON_OUT` e `R36SBR_SYSTEM_ICON_OUT` para escolher outro diretório, e revise os resultados antes de integrá-los. A criação de pacotes trabalha em `build/`, sem alterar a instalação do console, os catálogos, a logo, temas, SD1/SD2 ou os arquivos de `game/`.

A geração de incrementais não habilita, por si só, atualizações remotas no console: a publicação de releases, URL própria de atualização e integração de download serão configuradas separadamente.

## Ferramentas do projeto original não importadas

- `publicar.sh`: manipula publicação/lançamentos e URLs do projeto original; exige redesenho seguro antes de usar no nosso repositório.
- `mkart.py`: gera arte com identidade antiga e alteraria o conceito visual.
- `mkbiosdb.py`: processa base de BIOS; fora do escopo das ferramentas recuperadas nesta etapa.
- `fdt2.py`, `fdt3.py`, `fdtparse.py`, `mkconsoledb.py`: pipeline de identificação de hardware com fontes externas e caminhos antigos; precisa de uma adaptação própria antes de integrar.
