<p align="center">
  <img src="assets/logo.png" width="160" alt="Chatty">
</p>

<h1 align="center">Chatty</h1>

<p align="center">
  O terminal com o agente <a href="https://github.com/diillson/chatcli">ChatCLI</a> embutido.<br>
  macOS · Linux · Windows
</p>

<p align="center">
  <a href="README.md">English</a> ·
  <a href="https://chatcli.edilsonfreitas.com/pt/terminal/overview">Documentação</a> ·
  <a href="https://github.com/diillson/chatty/releases/latest">Download</a>
</p>

---

O Chatty é um terminal que entende o que acontece nele. Cada comando que você
roda vira um bloco com a saída e o código de saída, e o agente ChatCLI fica em
um painel ao lado do shell, com esse contexto à mão:

- **Blocos de comando.** Cada comando, sua saída e seu código de saída formam
  uma unidade que você copia, pede para explicar, corrigir ou entrega ao agente.
- **Comandos a partir de uma descrição.** Digite `# ache os dez maiores arquivos
  daqui` no prompt e receba o comando, pronto para revisar e rodar.
- **Correção em um clique.** O comando falhou? Peça a correção no próprio bloco.
- **O agente ao lado do shell.** Modos chat, coder e agent, comandos de barra e
  pedido de permissão antes de qualquer execução.
- **Configuração guiada.** Ainda não tem o ChatCLI na máquina? O painel conduz a
  instalação e o login, sem sair do terminal.

## O ecossistema ChatCLI

O Chatty é um de três projetos que trabalham juntos:

```mermaid
flowchart LR
  A["<b>Chatty</b><br>o terminal"] -->|já vem com| B["<b>chatcli-plugin</b><br>blocos, painel, correções"]
  B -->|conversa por ACP com| C["<b>ChatCLI</b><br>o agente"]
  C -->|qualquer provedor| D["LLMs"]
```

| Projeto | O que é | Quando usar |
|---|---|---|
| [ChatCLI](https://github.com/diillson/chatcli) | O agente: uma CLI que fala com os principais provedores de LLM, com ferramentas, memória, skills e plugins | Você quer o agente, em qualquer terminal, editor, navegador ou app de mensagens |
| [chatcli-plugin](https://github.com/diillson/chatcli-plugin) | A integração com o terminal: blocos de comando, painel lateral, correções e descrições | Você já usa um terminal que aceita esse tipo de plugin e quer o ChatCLI nele |
| **Chatty** (este repositório) | Um terminal com o chatcli-plugin já dentro | Você quer tudo funcionando desde a primeira abertura |

Os três estão documentados em
[chatcli.edilsonfreitas.com](https://chatcli.edilsonfreitas.com/pt/terminal/overview).

## Instalação

Baixe o instalador do seu sistema na
[última release](https://github.com/diillson/chatty/releases/latest):

| Sistema | Arquivo |
|---|---|
| macOS (Apple Silicon) | [`Chatty-mac-arm64.dmg`](https://github.com/diillson/chatty/releases/latest/download/Chatty-mac-arm64.dmg) |
| macOS (Intel) | [`Chatty-mac-x64.dmg`](https://github.com/diillson/chatty/releases/latest/download/Chatty-mac-x64.dmg) |
| Windows (x64 e ARM64) | [`Chatty-windows-setup.exe`](https://github.com/diillson/chatty/releases/latest/download/Chatty-windows-setup.exe) |
| Debian, Ubuntu | [`Chatty-linux-x64.deb`](https://github.com/diillson/chatty/releases/latest/download/Chatty-linux-x64.deb) |
| Fedora, RHEL | [`Chatty-linux-x64.rpm`](https://github.com/diillson/chatty/releases/latest/download/Chatty-linux-x64.rpm) |
| Arch | [`Chatty-linux-x64.pacman`](https://github.com/diillson/chatty/releases/latest/download/Chatty-linux-x64.pacman) |
| Qualquer Linux | [`Chatty-linux-x64.AppImage`](https://github.com/diillson/chatty/releases/latest/download/Chatty-linux-x64.AppImage) |

Os instaladores ainda não têm assinatura de código, então o sistema pergunta
antes da primeira abertura:

- **macOS:** abra o app uma vez e depois libere em Ajustes do Sistema →
  Privacidade e Segurança → *Abrir Mesmo Assim*.
- **Windows:** na janela do SmartScreen, escolha *Mais informações* → *Executar
  assim mesmo*.

O `SHA256SUMS` de cada release permite conferir o que você baixou.

### ChatCLI

O Chatty funciona sozinho como terminal. Os recursos do agente precisam do
[ChatCLI](https://github.com/diillson/chatcli) na máquina; se ele não estiver
lá, abra o painel (`Cmd+Shift+L`, ou `Alt+Shift+L` no Linux e no Windows) e
siga o roteiro, que instala e configura sem sair do Chatty.

## Atalhos

| Ação | macOS | Linux e Windows |
|---|---|---|
| Abrir ou fechar o painel do agente | `Cmd+Shift+L` | `Alt+Shift+L` |
| Pedir um comando | `Cmd+Shift+K` | `Alt+Shift+K` |
| Explicar o último comando | `Cmd+Shift+E` | `Alt+Shift+E` |
| Corrigir o último comando | `Cmd+Shift+X` | `Alt+Shift+X` |
| Anexar o último comando à conversa | `Cmd+Shift+A` | `Alt+Shift+A` |

O passo a passo completo, com telas, está no
[tutorial](https://chatcli.edilsonfreitas.com/pt/terminal/tutorial).

## Configuração

O Chatty lê o `chatty.json` (Chatty → Preferences):

| Sistema | Local |
|---|---|
| macOS, Linux | `~/.config/Chatty/chatty.json` |
| Windows | `%APPDATA%\Chatty\chatty.json` |

As opções do agente ficam em `config.chatcli` e estão descritas na
[documentação do plugin](https://chatcli.edilsonfreitas.com/pt/terminal/plugin).
Duas opções são do próprio Chatty:

| Opção | Padrão | O que faz |
|---|---|---|
| `disabledBuiltinPlugins` | `[]` | `["chatcli-plugin"]` abre o Chatty como um terminal comum |
| `disableAutoUpdates` | `false` | `true` desliga a checagem de novas releases |

O Chatty avisa quando sai uma release nova e mostra o link. Ele nunca baixa nem
se substitui sozinho.

### Plugins e temas

O Chatty carrega plugins e temas do npm: acrescente os nomes a `plugins` no
`chatty.json`, ou rode `chatty i <nome>`. Veja o [PLUGINS.md](PLUGINS.md) para
a API de extensão.

## Compilar do código

Node 22 e [pnpm](https://pnpm.io) (via `corepack enable`):

```sh
pnpm install
pnpm run dev      # em um terminal: compila e observa
pnpm run app      # em outro: roda o app
pnpm run dist     # gera os instaladores deste sistema em dist/
```

`pnpm run icons` regenera todos os ícones a partir de `assets/logo.svg`.

## Créditos e licença

O Chatty é construído sobre o terminal de código aberto criado por Guillermo
Rauch na Vercel e mantido pela QUINE Global, e mantém a licença MIT. Veja
[LICENSE](LICENSE) e [NOTICE](NOTICE).
