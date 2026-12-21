# Temas da R36S PORTS STORE

## Distribuição oficial 0.7.2

A [Release 0.7.2](https://github.com/JammesPark/R36S-PORTS-BR-STORE/releases/tag/v0.7.2) é a versão oficial. A lista abaixo reflete os temas integrados no código oficial e o padrão definido em `src/core/themes.lua`.

### Temas integrados

| Tema | Identidade | ID interno |
|---|---|---|
| Rebel Edition | Vermelho, preto e branco; padrão. | rebel |
| Surge Edition | Grafite e verde elétrico. | voltage |
| Force Nexus — Light | Azul. | forcejedi |
| Force Nexus — Dark | Vermelho e preto. | forcesith |

### Temas opcionais

Acesse **Configurações → Temas → Baixar novos temas** em uma versão compatível.

| Tema | Versão identificada | Descrição | ID interno |
|---|---|---|---|
| FRAME Edition | 2.0.1 | Interface editorial com marfim, grafite e verde-lima. | frame |
| Vertex Edition | 3.0.3 | Biblioteca com carrossel de capas em perspectiva. | aurora |
| Gridline Edition | 1.0.3 | Biblioteca com carrossel de capas em perspectiva. | metro360 |
| Meadow Edition | 1.0.1 | Área de trabalho, menu Iniciar e janelas com visual clássico azul. | windowsxp |
| Sabrina Edition | 1.0.3 | Interface Aero, área de trabalho, menu Iniciar, Explorer e Painel de Controle. | windows7 |
| Aurora Edition | 1.0.1 | Aero Glass, menu Iniciar, Explorer, Painel de Controle e gadgets do console. | windowsvista |
| Sunset Edition | 1.0.1 | Interface GNOME/Yaru, dock, atividades, arquivos e modo claro/escuro. | ubuntu |

Os temas acima são referências de pacotes opcionais. O catálogo remoto e a compatibilidade do cliente determinam a disponibilidade; não é garantido que todos estejam publicados ou acessíveis na Oficial. Os temas herdados de Lag do Lira mantêm seus créditos. Não apagar instalações pessoais.

## Como usar

1. Abra Configurações → Temas.
2. Selecione um tema instalado ou abra Baixar novos temas.
3. Escolha um pacote compatível e confirme a instalação.
4. Retorne à lista de temas e aplique a opção desejada com A.

Os temas opcionais não devem ser ativados automaticamente. A escolha é salva em `theme.txt`; os temas do usuário ficam em `user_themes/<id>/`. Os controles e a disponibilidade de funções dependem da versão e do firmware.

## Arquivos e segurança

- Temas integrados: `src/themes/<id>/`.
- Pacotes opcionais locais da Experimental: `src/optional_themes/<id>/`.
- Pacotes online: ZIP contendo `theme.json` e, quando disponíveis, imagens PNG permitidas.
- O identificador interno deve corresponder à pasta; as 16 cores obrigatórias são validadas.
- Pacotes são verificados por SHA-256; renderizadores Lua pertencem ao aplicativo, nunca são executados a partir de um ZIP de tema baixado.
- Os temas podem ter renderizadores específicos; uma versão antiga não deve receber um pacote que dependa de código inexistente.
- A interface utiliza resolução lógica 640×480. Prévias ilustrativas não substituem capturas reais em LÖVE nem testes físicos.

## Créditos

Baseado no **R36S PORT HUB, por [Lag do Lira](https://youtube.com/@lagdolira)**. A autoria e as licenças dos temas e ferramentas herdados permanecem preservadas. Surge Edition é uma adaptação do Voltage Edition da R36S ROM STORE.

## Histórico

A documentação anterior foi preservada no [histórico do arquivo](https://github.com/JammesPark/R36S-PORTS-BR-STORE/blob/47eb8e06149886556eb1a09a7801bdb14845b2c4/docs/TEMAS.md). Ela descreve versões e nomes antigos e não deve ser interpretada como a lista atual.
