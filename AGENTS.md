# Regras permanentes de lançamento oficial — R36S PORTS BR STORE

- Sempre que lançar uma versão oficial, atualizar os três links da tabela Downloads do README principal: ZIP de instalação completa, UPDATE manual e instalador SH. Os três devem apontar para os arquivos da mesma Release oficial, usando a tag exata da versão.
- A tabela deve conter somente esses três downloads e o link de histórico de versões. Não duplicar o SH, não anunciar ZIP OTA separado nem o kit de fontes Aria2 na tabela. O kit de fontes e checksums continuam disponíveis na Release.
- Usar `python3 tools/version.py bump` ao incrementar a versão; o comando sincroniza a tabela automaticamente. `python3 tools/version.py check` deve passar antes da publicação (já exigido pelo build oficial).
- Antes de ativar OTA e promover a página principal, confirmar que a Release aprovada contém os três arquivos públicos com nomes, versão e integridade corretos. Não divulgar links que ainda não existem. Conferir novamente a página principal, a Release e o feed após publicar.
- A partir da próxima versão oficial, não gerar `_OTA.zip` redundante: o feed `url` e `full_url` devem apontar para o mesmo ZIP completo, com o mesmo tamanho e SHA-256, e a versão interna do manifesto deve ser exatamente a anunciada pelo feed. Preservar segurança, backup, dados locais e compatibilidade. Manter o UPDATE manual e o kit de fontes Aria2.
- Não alterar ROM STORE nem publicar versões Experimental no canal oficial. Preservar o crédito "Baseado no R36S PORT HUB, por Lag do Lira" e GPL-3.0.

- A `main` pública não inclui a suíte de testes histórica. Antes de preparar uma nova branch de release, recuperar a suíte compatível do arquivo privado ou de uma branch de release anterior, atualizar os testes para o código da entrega e conferir todos os caminhos exigidos pelos workflows. Não dispensar testes nem modificar branches de releases já publicadas.
