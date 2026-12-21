# Publicação de atualizações — R36S PORTS STORE

## Canal oficial vigente (0.7.2)

- [Release oficial 0.7.2](https://github.com/JammesPark/R36S-PORTS-BR-STORE/releases/tag/v0.7.2): ZIP completo, UPDATE manual e instalador SH.
- [Manifesto oficial OTA](https://github.com/JammesPark/R36S-PORTS-BR-STORE-UPDATES/blob/main/update.json): canal `official`, ativo, versão `0.7.2`.
- O feed aponta para o ZIP completo com 24.263.112 bytes e SHA-256 `c00efd5f4955a976809400a1b7167937e35f1a981b3d0b001fcf3e04dc9dab9f`; não há ZIP OTA separado.
- Migração das betas: backup e instalação manual do ZIP completo. A recuperação de registros antigos e a OTA ponta a ponta ainda requerem teste físico.
- Para publicações futuras, siga [AGENTS.md](../AGENTS.md), confira os arquivos públicos e execute `python3 tools/version.py check` antes da promoção.

---

## Registro histórico — fluxo inicial (não aplicar à versão atual)

**Repositório de desenvolvimento (privado):** `JammesPark/R36SPORTSBR-STORE-HUB`  
**Repositório de distribuição (público):** https://github.com/JammesPark/R36SPORTSBR-STORE-UPDATES  
**Feed de atualizações:** https://raw.githubusercontent.com/JammesPark/R36SPORTSBR-STORE-UPDATES/main/update.json

## Situação

Esta etapa prepara **o canal de distribuição**, sem trocar a versão instalada no console nem ativar publicação automática. A versão funcional 0.0.7-beta e os dois catálogos permanecem intactos. Até publicar a primeira Release e atualizar o feed, o `update.json` indica que não existe download ativo.

## Configuração necessária — feita pelo proprietário do GitHub

1. No GitHub, crie um **fine-grained personal access token** com acesso **apenas** ao repositório `JammesPark/R36SPORTSBR-STORE-UPDATES`. Permita `Contents: Read and write` e mantenha o restante no mínimo necessário para criar Releases. Não publique nem compartilhe o token em conversas ou arquivos.
2. No repositório **privado** `R36SPORTSBR-STORE-HUB`, entre em **Settings → Secrets and variables → Actions → New repository secret**.
3. Salve o token como `STORE_UPDATES_TOKEN`.
4. Execute e aguarde os testes de **Validar e empacotar R36SPORTSBR STORE** na branch `main`.
5. Abra a execução aprovada de build, copie o **ID da execução** mostrado no endereço `/actions/runs/NUMERO`.
6. No repositório privado, execute manualmente **Actions → Publicar atualizacao na STORE (repositorio publico) → Run workflow**. Informe o `build_run_id` correspondente **ao commit atual da main**.

O workflow exige que a build seja da `main`, tenha passado nos testes e corresponda exatamente ao commit revisado. Ele recupera os três ZIPs da mesma build, confere nomes, versões, manifesto, tamanhos e SHA-256, publica **os três** na Release e **somente depois** atualiza `update.json`. Se a Release já existir, ele não a sobrescreve.

## O que será publicado

```text
R36SPORTSBR-STORE-UPDATES/
  README.md
  update.json
  Releases:
    v0.0.7-beta/
      R36SPORTSBR_STORE_0.0.7-beta.zip
      R36SPORTSBR_STORE_0.0.7-beta_UPDATE.zip
      R36SPORTSBR_STORE_0.0.7-beta_CODIGO_FONTE.zip
```

Uma Release `0.0.7-beta` é **somente um ponto de partida público** (a versão já testada no console), não uma atualização nova para quem está na 0.0.7-beta. Posteriormente, a versão 0.0.8-beta poderá ser publicada pelo mesmo fluxo.

O ZIP completo é para instalar manualmente. O ZIP _UPDATE.zip contém só o manifesto e arquivos instaláveis, e é o download apontado por `update.json` para o gerenciador da STORE. Nesta primeira versão ele é **atualização completa**, não incremental, para não depender de um pacote-base. Seu manifesto possui `version` numérica e `version_label` com `-beta`, compatíveis com o gerenciador legado. O ZIP de código-fonte integral acompanha a mesma versão.

O código-fonte correspondente, os créditos de **Lag do Lira** e os termos GPL-3.0 acompanham as versões públicas. O repositório privado de desenvolvimento **não é alterado nem tornado público** pela publicação. **Atenção:** o ZIP de código-fonte da versão distribuída torna o conteúdo correspondente acessível ao público.

## Testes no console depois da primeira publicação

A STORE atual já permite uma URL externa em:

```text
/roms/ports/r36sportsbrstore/update_url.txt
```

Conteúdo de **uma linha**, caso se queira testar manualmente a consulta ao novo canal:

```text
https://raw.githubusercontent.com/JammesPark/R36SPORTSBR-STORE-UPDATES/main/update.json
```

Ainda **não configure** esse arquivo enquanto o feed estiver sem publicação; a resposta inicial não contém uma versão válida. Após a primeira Release, uma 0.0.7-beta instalada deverá indicar que está atualizada. Depois de publicar a 0.0.8-beta, poderá detectar a nova versão. O app pede confirmação antes do download e antes da instalação; suas rotinas já verificam hashes e mantêm backup/recuperação.

A URL será configurada como padrão em `game/config.lua` ao preparar a próxima versão para distribuição, evitando exigir edição manual nas instalações futuras. O primeiro teste real deve ser feito em console, preservando um backup completo do SD.

## Critérios de segurança

- Não sobrescrever o catálogo R36S BR nem o catálogo Lag do Lira.
- Não publicar os arquivos internos do repositório privado fora do pacote de código-fonte correspondente à versão GPL distribuída.
- Não ativar publicação automática sem testar previamente a publicação manual.
- Nunca liberar a URL de versão nova antes de verificar os dois ZIPs.
- Não alterar a 0.0.7-beta aprovada apenas para configurar infraestrutura de publicação.
