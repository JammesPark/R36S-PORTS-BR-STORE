<p align="center">
  <img src="docs/images/logo_oficial.webp" alt="R36S PORTS BR STORE — identidade da loja" width="340">
</p>
<p align="center"><strong>Sua central de ports para o R36S</strong><br>Jogos, PortMaster, downloads e ferramentas diretamente no console.</p>
<p align="center">
  <a href="https://github.com/JammesPark/R36S-PORTS-BR-STORE/releases"><img alt="Versão oficial" src="https://img.shields.io/github/v/release/JammesPark/R36S-PORTS-BR-STORE?include_prereleases&style=for-the-badge&color=2563eb&label=Vers%C3%A3o"></a>
  <img alt="Consoles testados: R36S e R36H" src="https://img.shields.io/badge/Consoles-R36S%20%7C%20R36H-0891b2?style=for-the-badge">
  <img alt="Sistemas de referência e em validação" src="https://img.shields.io/badge/Sistemas-dArkOSRE%20%7C%20dArkOS%20%7C%20dArkOSen%20%7C%20ArkOS%20%7C%20ArchR%20%7C%20AmberELEC-ffdc49?style=for-the-badge">
  <img alt="Resolução 640x480" src="https://img.shields.io/badge/Interface-640%C3%97480-ffdc49?style=for-the-badge">
  <a href="LICENSE"><img alt="GPL-3.0" src="https://img.shields.io/badge/Licen%C3%A7a-GPL--3.0-16a34a?style=for-the-badge"></a>
</p>

<p align="center">
  <a href="https://www.lua.org/"><img alt="Lua" src="https://img.shields.io/badge/Lua-000080?style=for-the-badge&logo=lua&logoColor=white"></a>
  <a href="https://love2d.org/"><img alt="LÖVE 11.5" src="https://img.shields.io/badge/L%C3%96VE-11.5-db2777?style=for-the-badge"></a>
  <a href="https://www.python.org/"><img alt="Python" src="https://img.shields.io/badge/Python-3776AB?style=for-the-badge&logo=python&logoColor=white"></a>
  <img alt="Shell Script" src="https://img.shields.io/badge/Shell_Script-4EAA25?style=for-the-badge&logo=gnubash&logoColor=white">
  <img alt="JSON" src="https://img.shields.io/badge/JSON-333333?style=for-the-badge&logo=json&logoColor=white">
  <img alt="HTML5" src="https://img.shields.io/badge/HTML5-E34F26?style=for-the-badge&logo=html5&logoColor=white">
  <img alt="YAML" src="https://img.shields.io/badge/YAML-CB171E?style=for-the-badge&logo=yaml&logoColor=white">
  <a href="https://github.com/features/actions"><img alt="GitHub Actions" src="https://img.shields.io/badge/GitHub_Actions-2088FF?style=for-the-badge&logo=githubactions&logoColor=white"></a>
</p>

<p align="center">
  <a href="README.md"><img alt="Português do Brasil" src="https://img.shields.io/badge/PT--BR-Portugu%C3%AAs-16803c?style=flat-square"></a>
  <a href="docs/README.en.md"><img alt="English" src="https://img.shields.io/badge/EN-English-2563eb?style=flat-square"></a>
  <a href="docs/README.es.md"><img alt="Español" src="https://img.shields.io/badge/ES-Espa%C3%B1ol-eab308?style=flat-square"></a>
  <a href="docs/README.ru.md"><img alt="Русский" src="https://img.shields.io/badge/RU-%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-dc2626?style=flat-square"></a>
</p>

**Status:** versão 0.6.7-beta — versão BETA da branch oficial.

---

## 💡 Sobre o projeto

A **R36S PORTS BR STORE** é um aplicativo independente desenvolvido para os consoles portáteis R36S e R36H. Reúne catálogo de ports, busca, favoritos, downloads, instalação em SD1 ou SD2, gerenciamento de jogos instalados e ferramentas do sistema em uma interface navegável pelos controles físicos do console.

Desenvolvida em Lua e LÖVE 11.5, com resolução lógica de 640×480, oferece temas e quatro idiomas. O projeto tem origem no R36S PORT HUB, de Lag do Lira, e mantém sua própria identidade, catálogo e canal de distribuição.

---

## ⚠️ Aviso importante

⚠️ **Versão BETA.** O aplicativo foi testado em ambiente de desenvolvimento e nos consoles R36S e R36H. Algumas funções e combinações de sistemas operacionais ainda precisam de validação adicional. Relatos de problemas, sugestões e contribuições da comunidade são bem-vindos.

Este é um projeto independente, em fase BETA, feito pela comunidade. Não somos autores, proprietários ou representantes dos jogos, ports, temas e demais conteúdos de terceiros. A licença do aplicativo não autoriza automaticamente seu acesso ou redistribuição. Respeite os direitos autorais e utilize apenas arquivos para os quais tenha autorização.

A compatibilidade varia conforme modelo, firmware e tela. Faça backup dos cartões e da instalação antes de alterações; ferramentas de manutenção podem modificar arquivos mediante confirmação. Relate falhas de funcionamento e não confunda versões experimentais com as oficiais.

---

## ⬇️ Downloads

| Pacote | Download |
|---|---|
| 📄 Instalador automático (.sh) — última versão oficial com OTA | Em preparação |
| 📦 Instalação completa 0.6.6-beta (com OTA) | [Baixar ZIP](https://github.com/JammesPark/R36SPORTSBR-STORE-UPDATES/releases/download/v0.6.6-beta/R36SPORTSBR_STORE_0.6.6-beta.zip) |
| 🔄 Atualização manual 0.6.6-beta | [Baixar UPDATE.zip](https://github.com/JammesPark/R36SPORTSBR-STORE-UPDATES/releases/download/v0.6.6-beta/R36SPORTSBR_STORE_0.6.6-beta_UPDATE.zip) |
| 🗂️ Versões anteriores | [Histórico oficial](https://github.com/JammesPark/R36S-PORTS-BR-STORE-UPDATES/releases) |

O ZIP completo é indicado para novas instalações e migrações. O UPDATE.zip incremental destina-se exclusivamente à base 0.6.5; para outras versões, use o ZIP completo. Faça backup e preserve os dados da instalação.

**Aviso sobre o instalador SH:** o instalador automático independente deverá consultar o canal oficial e baixar o pacote completo com verificação de integridade. Ele ainda não está disponível para download e sua execução física não foi confirmada. Até sua publicação, utilize o ZIP completo.

A versão atualmente publicada no canal OTA é 0.6.6-beta.

---

## 🎨 Temas e interface

| Force Nexus — Light (padrão) | Force Nexus — Dark |
|:---:|:---:|
| Visual azul, painel de novidades e Top 5 Downloads | Visual vermelho, painel de novidades e Top 5 Downloads |

A próxima versão oficial está sendo preparada com os dois temas Force Nexus integrados. A interface permite personalização e instalação de temas opcionais pelo menu **Configurações → Temas → Baixar novos temas**.

| Tema opcional previsto | Identidade visual |
|---|---|
| FRAME Edition | Interface editorial em marfim, grafite e verde-lima. |
| Vertex Edition | Biblioteca com carrossel de capas em perspectiva. |
| Gridline Edition | Navegação por blocos e carrossel de capas. |
| Meadow Edition | Área de trabalho e janelas com visual clássico azul. |
| Sabrina Edition | Interface Aero com área de trabalho e menu Iniciar. |
| Aurora Edition | Interface Aero Glass com gadgets do console. |
| Sunset Edition | Interface GNOME/Yaru com dock e modos claro/escuro. |
| Surge Edition | Interface angular em grafite e verde elétrico. |

Os temas opcionais acima correspondem à preparação da nova versão, não a uma confirmação de disponibilidade na versão atualmente publicada. O Rebel Edition permanece experimental, fora do lançamento oficial. As capturas reais serão adicionadas após validação.

---

## ✨ Funcionalidades

| | Função | Descrição |
|---|---|---|
| 🎮 | **Catálogo de ports** | Navegação por categorias, capas, detalhes e busca. |
| 📦 | **Meus Ports** | Consulta e gerenciamento de ports instalados. |
| ⭐ | **Favoritos** | Organização dos jogos favoritos. |
| 💾 | **SD1/SD2** | Escolha do cartão de destino e identificação de armazenamento. |
| ⬇️ | **Downloads** | Fila, acompanhamento de progresso e instalação. |
| 📊 | **Ranking e novidades** | Telas de descoberta e ranking, conforme dados disponíveis. |
| 👍 | **Avaliações** | Avaliação de ports, com registro local na versão documentada. |
| 🧩 | **PortMaster** | Gerenciamento e consulta de runtimes e componentes. |
| 🎨 | **Temas** | Personalização da interface e seleção de temas. |
| ⚙️ | **Configurações** | Preferências de interface, catálogo, áudio e sistema. |
| 🔄 | **Atualizações OTA** | Consulta ao canal oficial e instalação mediante confirmação. |
| 🌐 | **Quatro idiomas** | 🇧🇷 PT-BR, 🇺🇸 EN, 🇪🇸 ES e 🇷🇺 RU. |

---

## 🛠️ Utilidades e ferramentas

As ferramentas abaixo estão representadas nos módulos e telas do código oficial. Sua disponibilidade depende das permissões e do firmware; parte delas foi herdada ou adaptada do projeto-base.

| Ferramenta | Função |
|---|---|
| **Analisador SD1/SD2** | Consulta espaço, armazenamento e pastas. |
| **Verificador e manutenção SD** | Diagnóstico e operações de manutenção mediante confirmação. |
| **Integridade dos ports** | Verificação de arquivos e dependências. |
| **PortMaster e runtimes** | Consulta e gerenciamento de componentes. |
| **Teste de analógicos e controles** | Diagnóstico dos botões e entradas do console. |
| **Diagnóstico de rede e Wi-Fi** | Consulta e configuração de conexão, quando suportada. |
| **Servidor FTP** | Transferência de arquivos pela rede local. |
| **Gerenciador de arquivos** | Navegação e gerenciamento dos arquivos. |
| **Analisador de console e R36 Control** | Informações e ajustes disponíveis no aparelho. |
| **Bateria, data e hora** | Consulta e configuração conforme suporte do sistema. |
| **Transmissão e gravação** | Transmissão local e gravação da interface. |
| **Backup e recuperação de atualizações** | Histórico e recuperação de instalações compatíveis. |
| **Diagnóstico e suporte** | Registros de problemas e informações úteis ao atendimento. |

---

## 🚀 Instalação no R36S

**Instalador automático:** em preparação. Até a publicação e validação do SH independente, siga a instalação manual abaixo.

**Instalação manual:**

1. Baixe o ZIP completo nos links de Downloads.
2. Faça backup da instalação e extraia o conteúdo para a pasta `ports/` do cartão (normalmente `/roms/ports/`).
3. Confira a estrutura:

   ```text
   ports/
   ├── R36S PORTS BR STORE.sh
   └── r36sportsbrstore/
   ```

4. Reinicie o EmulationStation, se necessário, e execute **R36S PORTS BR STORE** na seção Ports.
5. Conecte o console à internet para sincronizar o catálogo.

**Requisito:** runtime LÖVE 11.5 do PortMaster. A instalação utiliza uma pasta própria e não substitui o projeto-base. Na migração da 0.6.6-beta para a 0.6.7-beta, use o ZIP completo com backup, devido à mudança no nome do launcher.

---

## 🎮 Controles

| Botão | Ação geral |
|---|---|
| Direcional / analógico esquerdo | Navegação e seleção. |
| **A** | Abrir, confirmar ou executar a ação indicada. |
| **B** | Voltar ou cancelar. |
| **X / Y** | Ações contextuais exibidas na interface. |
| **L1 / R1 / L2 / R2** | Funções conforme tela, tema e firmware. |
| **SELECT / START** | Ações contextuais e atalhos, quando disponíveis. |
| **Analógico direito / L3 / R3 / FN** | Consulte os atalhos exibidos e o teste de controles. |

As funções específicas aparecem no rodapé da interface. O mapeamento pode variar conforme o firmware.

---

## 🖥️ Compatibilidade e testes

### Consoles testados fisicamente

| Console | Situação |
|---|---|
| **R36S** | Testado em console físico. |
| **R36H** | Testado em console físico. |
| Clones e outras telas | Compatibilidade em validação. |

### Sistemas operacionais

| Sistema | Situação |
|---|---|
| **ArchR** | Testes de compatibilidade realizados na Experimental; validação física completa pendente, incluindo SD2 e Wi-Fi. |
| **AmberELEC** | Testes de compatibilidade automatizados realizados na Experimental; validação física completa pendente. |
| **dArkOSRE** | Sistema de referência; resultado físico individual ainda não documentado. |
| **dArkOS** | Sistema de referência; resultado físico individual ainda não documentado. |
| **dArkOSen** | Sistema de referência; resultado físico individual ainda não documentado. |
| **ArkOS** | Sistema de referência; resultado físico individual ainda não documentado. |

Requisito de execução: runtime LÖVE 11.5. Os testes físicos dos modelos R36S e R36H não implicam aprovação de todos os firmwares ou de todas as versões. A validação da Experimental não equivale à publicação oficial.

Ao relatar problemas, informe modelo do aparelho, firmware, versão da loja, cartão de destino e logs. Não é garantida compatibilidade integral com todos os sistemas.

---

## 🔄 Atualizações

O aplicativo consulta o canal oficial de distribuição. Os pacotes publicados incluem manifesto de integridade SHA-256; o atualizador exige compatibilidade e confirmação. Faça backup antes de atualizar.

---

## 📖 Documentação

| Documento | Conteúdo |
|---|---|
| [CHANGELOG.md](CHANGELOG.md) | Histórico de versões |
| [CONTRIBUTORS.md](CONTRIBUTORS.md) | Registro de contribuições |
| [NOTICE.md](NOTICE.md) | Autoria e avisos |
| [LICENSE](LICENSE) | Licença GPL-3.0 |

---

## 🗂️ Estrutura do projeto

```text
src/                 Código Lua/LÖVE, temas e recursos
port/r36sportsbrstore/      Arquivos da instalação
tests/                Testes automatizados
tools/                Build e ferramentas auxiliares
docs/                 Documentação e histórico
.github/              GitHub Actions
licenses/             Licenças de terceiros
```

Para gerar o pacote: `sh tools/build.sh`.

Para verificar a consistência do versionamento: `python3 tools/version.py check`.

---

## 💬 Comunidade e suporte

Relatos de bugs e sugestões: [GitHub Issues](https://github.com/JammesPark/R36S-PORTS-BR-STORE/issues).

---

## 🤝 Contributors

- **[JammesPark](https://github.com/JammesPark)** — criador, responsável pelo projeto, direção visual e testes no console.
- **[ChatGPT (OpenAI)](https://chatgpt.com/)** — colaboração no desenvolvimento assistido por IA desde o início do projeto.
- **[Lag do Lira](https://github.com/liralflsti-wq/r36s-port-hub)** — autor do projeto-base, dos temas originais e de ferramentas herdadas do R36S PORT HUB.

Veja o [registro completo das contribuições](CONTRIBUTORS.md).

---

## 🙏 Autoria, licença e uso responsável

Baseado no **R36S PORT HUB, por [Lag do Lira](https://youtube.com/@lagdolira)**. Os temas originais do autor e suas adaptações históricas têm os créditos preservados. Parte das ferramentas e dos utilitários também foi herdada ou adaptada do projeto-base; sua autoria original é de Lag do Lira, respeitados os créditos e as licenças de componentes de terceiros.

Código sob GNU GPL-3.0, conforme [LICENSE](LICENSE), [NOTICE.md](NOTICE.md) e avisos de terceiros. A licença do aplicativo não concede direitos sobre jogos, ports, capas ou outros conteúdos de terceiros. Utilize somente arquivos para os quais tenha direito de acesso, download e distribuição.

<p align="center"><strong>R36S PORTS BR STORE</strong><br>Desenvolvimento colaborativo para a comunidade retrô.</p>
