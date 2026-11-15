# R36SPORTSBR STORE & HUB

**Versão:** 0.0.4-beta · **Status:** estrutura inicial, não é uma loja completa

Aplicação em Lua/LÖVE para consoles portáteis Linux, com interface de referência **640 × 480**. Repositório novo, criado sem copiar o conteúdo de repositórios anteriores.

## Funcionalidades presentes nesta base

- Tela inicial, navegação por teclado e comandos genéricos de gamepad.
- **Meus Ports:** leitura das entradas presentes em `/roms/ports` e `/roms2/ports`, identificando SD1 e SD2, quando montados em dispositivos diferentes.
- **Analisador de SD:** capacidade, uso e espaço disponível de cada cartão, com seleção por L1/R1 ou setas.
- Tela de configurações informativas e tela Sobre com autoria e licença.
- Catálogo vazio e estrutura preparada para trabalho posterior.
- GitHub Actions para validar sintaxe Lua e produzir arquivo `.love` e ZIP de teste.

**Ainda não implementado nesta nova base:** download online, instalação/extração, remoção de ports, sincronização de catálogo e atualizações automáticas. Essas operações não são simuladas nem anunciadas como concluídas.

## Execução

Requer **LÖVE 11.x** no ambiente de execução.

No PC Linux com LÖVE instalado:

```sh
love .
```

No console, o pacote produzido pelo GitHub Actions exige um runtime LÖVE 11.x compatível com o sistema, além de configuração de joystick e bibliotecas do console. O ZIP de teste não inclui runtime e não foi validado em hardware real.

## Controles

- Setas ou D-pad: navegação
- Enter ou A: selecionar
- Escape ou B: voltar
- L1/R1 (ou esquerda/direita): trocar cartão no Analisador de SD
- R: atualizar dados de cartões e ports

A leitura dos cartões é **somente leitura**. O aplicativo não exclui, sobrescreve nem instala arquivos nesta etapa.

## Organização

- `main.lua`, `conf.lua`: aplicação LÖVE
- `src/platform.lua`: descoberta de cartões, portas e armazenamento
- `catalog/ports.lua`: catálogo inicial vazio
- `scripts/launch.sh`: inicialização quando o LÖVE estiver disponível
- `.github/workflows/build.yml`: validação e empacotamento

## Créditos

**Baseado no R36S PORT HUB, por Lag do Lira**  
https://youtube.com/@lagdolira

O crédito reconhece o projeto de referência e não implica que os projetos sejam o mesmo produto. Nome e logo da referência não são usados como identidade deste aplicativo.

## Licença

Este código está disponível sob a **GNU GPL-3.0-only**. Consulte [LICENSE](LICENSE) e [NOTICE.md](NOTICE.md). Componentes de terceiros adicionados no futuro devem manter seus respectivos avisos e condições de redistribuição.
