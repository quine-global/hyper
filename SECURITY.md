# Security

## Reporting a vulnerability

Please do not open a public issue. Use
[GitHub's private vulnerability reporting](https://github.com/diillson/chatty/security/advisories/new)
for this repository. You should hear back within a few days.

For the agent, report to [ChatCLI](https://github.com/diillson/chatcli/security);
for command blocks and the agent panel, to
[chatcli-plugin](https://github.com/diillson/chatcli-plugin/security).

## What Chatty does on its own

- **Updates of the app.** Chatty asks GitHub for its own releases and tells
  you when a newer one exists. It does not download or install anything.
- **The built-in plugin.** The copy inside the app is a pinned npm version
  whose tarball is checked against a recorded SHA-512 hash at build time.
  Installed copies update it from npm within the same major version, like any
  plugin listed in `plugins`; `"autoUpdatePlugins": false` turns that off.
- **Plugins.** A plugin runs with the same rights as Chatty itself. Install
  only plugins you trust.
- **`ssh://` links.** Chatty opens them only when `defaultSSHApp` is on (off
  by default) and refuses URLs that would smuggle options or shell
  metacharacters into the `ssh` command.

## The installers

They are not code-signed yet, so macOS and Windows ask before the first
launch. Each release carries `SHA256SUMS`; compare it with what you
downloaded.
