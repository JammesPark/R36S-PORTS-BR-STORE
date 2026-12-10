# Temas da R36S PORTS BR STORE

## Distribuição planejada para o lançamento oficial

Os nomes e descrições abaixo refletem os arquivos de tema e o registro de identidade da Experimental. A publicação oficial depende da validação e distribuição do aplicativo correspondente. O canal OTA público atualmente indica 0.6.6-beta; instalações antigas podem apresentar nomes e opções anteriores.

### Temas integrados

| Tema | Identidade | ID interno |
|---|---|---|
| Force Nexus — Light | Azul; tema padrão, novidades e Top 5. | forcejedi |
| Force Nexus — Dark | Vermelho; alternativa integrada. | forcesith |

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
| Surge Edition | 1.0.1 | Grafite e verde elétrico (#61FF28), menu angular e ports recentes. | voltage |

As sete primeiras opções são previstas no mecanismo de pacotes opcionais da Experimental; dependem da geração do índice de integridade e da versão distribuída. Surge possui catálogo e ZIP separados para clientes com renderizadores compatíveis. A presença do pacote remoto não confirma que a versão instalada já suporte o tema.

### Temas fora do lançamento

Rebel Edition permanece na Experimental para ajustes. Os temas retirados e os temas originais de Lag do Lira ficam preservados no histórico e nos arquivos existentes, sem integrar a lista planejada de novos downloads. Não apagar instalações pessoais.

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
