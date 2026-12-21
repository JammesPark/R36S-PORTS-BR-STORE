-- =============================================================================
--  R36S PORTS STORE - configuracao
--  Para trocar o catalogo NAO e preciso mexer no codigo do app: basta publicar
--  um catalog.json em qualquer endereco (ex.: um arquivo "raw" do GitHub).
--  Veja docs/CATALOGO.md.
-- =============================================================================
local L = require("lib.i18n").L
local C = {}
C.APP_ID = "r36sportsbrstore"
C.CHANNEL = "official"
C.OTA_ENABLED = true
C.BIOS_ENABLED = false
C.APP_UPDATES_ENABLED = true
C.BRAND_ART_APPROVED = true
-- As prévias de temas antigos continuam bloqueadas; a marca é independente.
C.THEME_PREVIEW_ART_APPROVED = false
-- Worker existente da Experimental: consulta global somente leitura, sem POST.
C.STATS_URL = "https://r36sportsbr-experimental-ranking.james-spanico.workers.dev"
C.RANKING_URL = "https://r36sportsbr-experimental-ranking.james-spanico.workers.dev/v1/top"

C.APP_NAME = L("R36S PORTS STORE")
C.VERSION = L("0.7.3")
-- Wire version remains monotonic and compatible with the private Worker.
C.VERSION_NUM = "0.7.3"
-- R36 Hub OS: o hub e a interface principal do sistema (supervisor exporta R36HUBOS=1)
C.OS_MODE = false -- traditional installation only
C.OS_NAME = "R36 Hub OS"
C.OS_VERSION = os.getenv("R36HUBOS_VERSION") or ""

-- Atualizacao do sistema (Configuracoes > Atualizacao do sistema).
-- Link direto do pacote .zip (o hub le o update_manifest.json de dentro dele:
-- versao, mudancas e correcoes), link do repositorio no GitHub (ex.:
-- https://github.com/USUARIO/REPO, usa a ultima Release) ou de um JSON
-- { "version", "url", "sha256", "notes" }.
-- Fonte fixada no Worker privado; update_url.txt só em builds de laboratório sem URL fixa.
C.UPDATE_URL = "https://raw.githubusercontent.com/JammesPark/R36S-PORTS-BR-STORE-UPDATES/main/update.json"

-- Temas opcionais exclusivos da Experimental. Lista e hashes em catalog/store_themes.json.
C.THEMES_CATALOG_URL = "https://r36sportsbr-experimental-themes.james-spanico.workers.dev/exp104/"

-- Loja de Temas do EmulationStation (Utilitarios & Ferramentas > Ferramentas de
-- sistema). Link "raw" do temas.json no GitHub. Vazio = usa a copia que vem no
-- app (catalog/es_themes.json). Tambem pode ir em <pasta do app>/es_themes_url.txt
C.ES_THEMES_URL = ""
C.TAGLINE = L("Ports de jogos e utilitários para o console R36S, criados por fãs e para fãs.")

-- Endereco do catalogo online (JSON) com os ports de jogos e utilitarios.
-- Catalogo oficial no repositorio PUBLICO de catalogo (r36s-port-hub-catalogo);
-- o codigo do hub fica em outro repositorio (r36s-port-hub, publico). Link "raw". O ultimo baixado fica em
-- cache para uso sem internet. Pode ser trocado por <pasta do app>/catalog_url.txt.
C.CATALOG_URL = "https://raw.githubusercontent.com/JammesPark/R36S-PORTS-BR-STORE-UPDATES/main/catalog/catalog.json"

-- Central de Conteudo > BIOS do Sistema: pacote de BIOS (link direto do arquivo).
-- Link oficial do projeto. Pode ser trocado em <pasta do app>/bios_url.txt
-- (uma linha; sobrescreve este). Vazio = a tela avisa que a fonte nao foi configurada.
C.BIOS_URL = ""

-- Ordem de busca do catalogo:
--  1) C.CATALOG_URL (online)  -> salvo em cache para uso offline
--  2) <pasta do app>/catalog_url.txt (uma linha com a URL; sobrescreve a de cima)
--  3) <pasta do app>/catalog.json   (catalogo local, para testes)
--  4) cache do ultimo catalogo online baixado
--  5) catalogo de exemplo embutido no app

-- Pastas (definidas pelo launcher .sh; os valores padrao servem para o R36S)
C.PORTS_DIR = os.getenv("PORTSSTORE_OFFICIAL_PORTS_DIR") or error("Inicie pelo launcher R36S PORTS BR STORE.sh")
C.APP_DIR = os.getenv("PORTSSTORE_OFFICIAL_DIR") or (C.PORTS_DIR .. "/r36sportsbrstore")
-- pasta de ports detectada pelo launcher (antes da escolha manual)
C.PORTS_AUTO = os.getenv("PORTSSTORE_OFFICIAL_PORTS_AUTO") or C.PORTS_DIR
assert(C.PORTS_DIR:sub(1, 1) == "/" and C.PORTS_DIR ~= "/" and not C.PORTS_DIR:find("/%.%./"), "Pasta de ports inválida")
assert(C.APP_DIR:sub(1, 1) == "/" and C.APP_DIR:match("/r36sportsbrstore$"), "Pasta da Store inválida")
C.TMP_DIR = C.APP_DIR .. "/tmp"          -- mesma particao de /roms/ports (mover = instantaneo)
C.FETCH_SH = C.APP_DIR .. "/bin/fetch.sh"

-- Margem de seguranca de espaco livre (bytes) exigida alem do necessario
C.SPACE_MARGIN = 32 * 1024 * 1024

-- Itens da pasta de ports que pertencem ao sistema/outras ferramentas.
-- Se um pacote trouxer algo com esses nomes na raiz, o item e IGNORADO
-- (nunca substitui o original). Comparacao sem diferenciar maiusculas.
C.PROTECTED_NAMES = {
  ["r36sportsbrstore_experimental"] = true, ["r36s ports store experimental.sh"] = true, ["r36sportsbrstore_experimental_manifest.json"] = true,
  ["r36sportsbrstore"] = true, ["r36s ports br store.sh"] = true,
  ["r36s ports store.sh"] = true, ["r36s ports br store experimental.sh"] = true,
  ["r36sporthub"] = true, ["r36s port hub.sh"] = true,
  ["r36s rom store.sh"] = true, ["r36sromstore"] = true,
  ["update_manifest.json"] = true, ["update_manifest.json"] = true,
  ["portmaster"] = true, ["portmaster.sh"] = true, ["gamelist.xml"] = true,
  ["r36sportsbrstore"] = true, ["r36s ports br store.sh"] = true,
}

-- =============================================================================
--  Runtimes do PortMaster (Configuracoes > Atualizar runtimes)
-- =============================================================================
-- Pacote com todos os runtimes aarch64 (versao especifica, definida pelo projeto)
C.RUNTIMES_RELEASE = "2026-11-24_1333"
C.RUNTIMES_ZIP_URL = "https://github.com/PortsMaster/PortMaster-New/releases/download/"
  .. C.RUNTIMES_RELEASE .. "/runtimes.all.aarch64.zip"
-- Indice da MESMA release: traz md5 e tamanho de cada runtime (verificacao)
C.RUNTIMES_INDEX_URL = "https://github.com/PortsMaster/PortMaster-New/releases/download/"
  .. C.RUNTIMES_RELEASE .. "/ports.json"
C.RUNTIMES_ZIP_NAME = "runtimes.all.aarch64.zip"
C.RUNTIMES_ARCH = "aarch64"

-- Futuro: URL dinamica. Com true, o app consulta a API do GitHub e usa a release
-- mais recente que contenha C.RUNTIMES_ZIP_NAME (se falhar, usa a URL fixa acima).
-- Tambem e possivel sobrescrever a URL sem recompilar, criando
-- <pasta do app>/runtimes_url.txt (linha 1: URL do zip; linha 2: URL do ports.json).
C.RUNTIMES_AUTO_LATEST = true
C.RUNTIMES_API_URL = "https://api.github.com/repos/PortsMaster/PortMaster-New/releases?per_page=15"

-- Onde procurar o PortMaster (o launcher tambem informa a pasta encontrada)
C.PORTMASTER_DIRS = {}
for _, d in ipairs({
  os.getenv("PORTSSTORE_OFFICIAL_PM_DIR") or "",
  C.PORTS_DIR .. "/PortMaster",
  "/roms/ports/PortMaster",
  "/roms2/ports/PortMaster",
  "/opt/system/Tools/PortMaster",
  "/opt/tools/PortMaster",
  os.getenv("PORTSSTORE_OFFICIAL_XDG_ORIG") and (os.getenv("PORTSSTORE_OFFICIAL_XDG_ORIG") .. "/PortMaster") or "",
}) do
  if d ~= "" then C.PORTMASTER_DIRS[#C.PORTMASTER_DIRS + 1] = d end
end

-- Capas: quantas ficam carregadas na memoria ao mesmo tempo
C.COVER_CACHE_MAX = 14
C.COVER_CACHE_BYTES = 24 * 1024 * 1024 -- soft RGBA8 estimate, visible covers pinned

-- Quadros por segundo maximos (baixo consumo de CPU/bateria)
C.MAX_FPS = 30
C.ECO_FPS = 20   -- modo economico

return C
