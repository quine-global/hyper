<p align="center">
  <img src="assets/logo.png" width="160" alt="Chatty">
</p>

<h1 align="center">Chatty</h1>

<p align="center">
  The terminal with the <a href="https://github.com/diillson/chatcli">ChatCLI</a> agent built in.<br>
  macOS · Linux · Windows
</p>

<p align="center">
  <a href="README_PT.md">Português</a> ·
  <a href="https://chatcli.edilsonfreitas.com/terminal/overview">Documentation</a> ·
  <a href="https://github.com/diillson/chatty/releases/latest">Download</a>
</p>

---

Chatty is a terminal that understands what happens in it. Every command you
run becomes a block with its output and exit code, and the ChatCLI agent sits
in a panel beside your shell, with that context at hand:

- **Command blocks.** Each command, its output and its exit code are one unit
  you can copy, explain, fix or hand to the agent.
- **Commands from a description.** Type `# find the ten largest files here` at
  the prompt and get the command, ready to review and run.
- **One-click fixes.** A command failed? Ask for the fix on the block itself.
- **The agent beside your shell.** Chat, code and agent modes, slash commands,
  permission prompts before anything runs.
- **Guided setup.** No ChatCLI on the machine yet? The panel walks you through
  installing and signing in, without leaving the terminal.

## The ChatCLI ecosystem

Chatty is one of three projects that work together:

```mermaid
flowchart LR
  A["<b>Chatty</b><br>the terminal"] -->|ships with| B["<b>chatcli-plugin</b><br>blocks, panel, fixes"]
  B -->|talks to, over ACP| C["<b>ChatCLI</b><br>the agent"]
  C -->|any provider| D["LLMs"]
```

| Project | What it is | Use it when |
|---|---|---|
| [ChatCLI](https://github.com/diillson/chatcli) | The agent: a CLI that talks to every major LLM provider, with tools, memory, skills and plugins | You want the agent, in any terminal, editor, browser or chat app |
| [chatcli-plugin](https://github.com/diillson/chatcli-plugin) | The terminal integration: command blocks, the side panel, fixes and descriptions | You already have a terminal that takes this kind of plugin and want ChatCLI in it |
| **Chatty** (this repository) | A terminal with chatcli-plugin already inside | You want everything working from the first launch |

All three are documented at
[chatcli.edilsonfreitas.com](https://chatcli.edilsonfreitas.com/terminal/overview).

## Install

Download the installer for your system from the
[latest release](https://github.com/diillson/chatty/releases/latest):

| System | File |
|---|---|
| macOS (Apple Silicon) | [`Chatty-mac-arm64.dmg`](https://github.com/diillson/chatty/releases/latest/download/Chatty-mac-arm64.dmg) |
| macOS (Intel) | [`Chatty-mac-x64.dmg`](https://github.com/diillson/chatty/releases/latest/download/Chatty-mac-x64.dmg) |
| Windows (x64 and ARM64) | [`Chatty-windows-setup.exe`](https://github.com/diillson/chatty/releases/latest/download/Chatty-windows-setup.exe) |
| Debian, Ubuntu | [`Chatty-linux-x64.deb`](https://github.com/diillson/chatty/releases/latest/download/Chatty-linux-x64.deb) |
| Fedora, RHEL | [`Chatty-linux-x64.rpm`](https://github.com/diillson/chatty/releases/latest/download/Chatty-linux-x64.rpm) |
| Arch | [`Chatty-linux-x64.pacman`](https://github.com/diillson/chatty/releases/latest/download/Chatty-linux-x64.pacman) |
| Any Linux | [`Chatty-linux-x64.AppImage`](https://github.com/diillson/chatty/releases/latest/download/Chatty-linux-x64.AppImage) |

The installers are not code-signed yet, so the system asks before the first
launch:

- **macOS:** open the app once, then allow it in System Settings → Privacy &
  Security → *Open Anyway*.
- **Windows:** in the SmartScreen dialog, choose *More info* → *Run anyway*.

`SHA256SUMS` in each release lets you check what you downloaded.

### ChatCLI

Chatty works as a terminal on its own. The agent features need
[ChatCLI](https://github.com/diillson/chatcli) on the machine; if it is not
there, open the panel (`Cmd+Shift+L`, or `Alt+Shift+L` on Linux and Windows)
and follow the guide, which installs and configures it from inside Chatty.

## Keys

| Action | macOS | Linux and Windows |
|---|---|---|
| Open or close the agent panel | `Cmd+Shift+L` | `Alt+Shift+L` |
| Ask for a command | `Cmd+Shift+K` | `Alt+Shift+K` |
| Explain the last command | `Cmd+Shift+E` | `Alt+Shift+E` |
| Fix the last command | `Cmd+Shift+X` | `Alt+Shift+X` |
| Attach the last command to the chat | `Cmd+Shift+A` | `Alt+Shift+A` |

The full walk-through, with screenshots, is in the
[tutorial](https://chatcli.edilsonfreitas.com/terminal/tutorial).

## Configuration

Chatty reads `chatty.json` (Chatty → Preferences):

| System | Location |
|---|---|
| macOS, Linux | `~/.config/Chatty/chatty.json` |
| Windows | `%APPDATA%\Chatty\chatty.json` |

The agent's settings live under `config.chatcli` and are described in the
[plugin's documentation](https://chatcli.edilsonfreitas.com/terminal/plugin).
Two settings are Chatty's own:

| Setting | Default | What it does |
|---|---|---|
| `disabledBuiltinPlugins` | `[]` | `["chatcli-plugin"]` starts Chatty as a plain terminal |
| `disableAutoUpdates` | `false` | `true` stops the check for new releases |

Chatty tells you when a new release is out and links to it. It never downloads
or replaces itself.

### Plugins and themes

Chatty loads plugins and themes from npm: add their names to `plugins` in
`chatty.json`, or run `chatty i <name>`. See [PLUGINS.md](PLUGINS.md) for the
extension API.

## Build from source

Node 22 and [pnpm](https://pnpm.io) (through `corepack enable`):

```sh
pnpm install
pnpm run dev      # in one terminal: compiles and watches
pnpm run app      # in another: runs the app
pnpm run dist     # builds the installers for this system into dist/
```

`pnpm run icons` regenerates every icon from `assets/logo.svg`.

## Credits and license

Chatty is built on the open-source terminal created by Guillermo Rauch at
Vercel and maintained by QUINE Global, and keeps its MIT license. See
[LICENSE](LICENSE) and [NOTICE](NOTICE).
