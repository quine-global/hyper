# Contributing to Chatty

Thank you for helping. Chatty is one of three projects that work together:
[ChatCLI](https://github.com/diillson/chatcli) (the agent),
[chatcli-plugin](https://github.com/diillson/chatcli-plugin) (command blocks
and the agent panel) and Chatty (the terminal, this repository). A change to
what the panel or the blocks do belongs in chatcli-plugin; this repository
holds the terminal itself, its packaging and its updates.

## Setting up

Node 22 and pnpm (`corepack enable` gives you the pinned version):

```sh
pnpm install          # also fetches the built-in plugins and builds native modules
pnpm run dev          # terminal 1: compiles and watches
pnpm run app          # terminal 2: runs the app
```

In a checkout, a `chatty.json` at the repository root is used instead of your
own config, so you can try things without touching your daily setup.

## Checks

```sh
pnpm run lint:ci      # eslint and prettier
pnpm run test         # unit tests (ava)
pnpm run dist         # installers for your system, in dist/
```

CI runs the first two and the production build on every pull request. The
installers for the three systems are built on a release, and on demand with
the *Installers (test build)* workflow.

A change in behavior comes with a test; a bug fix comes with the test that
would have caught it.

## Pull requests

- Branch from `main`. Pull requests are squash-merged.
- The title is a [Conventional Commit](https://www.conventionalcommits.org)
  with one type (`feat`, `fix`, `docs`, `refactor`, `perf`, `test`, `build`,
  `ci`, `chore`); a check enforces it, because the title becomes the entry in
  the changelog.
- User-facing behavior is documented in the same pull request: `README.md`
  and `README_PT.md` here, and the pages under *Terminal* on the
  [docs site](https://github.com/diillson/chatcli.ai), in English and
  Portuguese.

## Releases

Nobody tags by hand. On every push to `main`,
[release-please](https://github.com/googleapis/release-please) keeps a
*release pull request* open with the next version and the changelog. Merging
it creates the tag and the GitHub release, and the Release workflow builds
and attaches the installers for Linux, macOS and Windows, with `SHA256SUMS`.

The history before Chatty's first commit belongs to the project it was forked
from; `bootstrap-sha` in `release-please-config.json` keeps it out of the
changelog.

If a build fails after the release exists, run the Release workflow by hand
with the tag: it rebuilds and re-attaches the installers.

## The built-in plugin

`builtin-plugins.json` pins the version of chatcli-plugin that goes inside
the app, with the integrity hash of its npm tarball; `pnpm run
builtin-plugins` fetches it and refuses a tarball that does not match. To
ship a newer one, change the version and the hash (`npm view
chatcli-plugin@<version> dist.integrity`).

Installed copies of Chatty also update the plugin on their own, within the
same major version, so a new minor or patch of the plugin reaches users
without a new Chatty.

## Merging from upstream

Chatty is a fork (see [NOTICE](NOTICE)); the `canary` branch mirrors the
upstream one. To bring upstream changes in, merge `upstream/canary` into a
branch and open a pull request. Names that plugins rely on (`decorateHyper`,
CSS classes such as `hyper_main`) are part of the plugin API and stay as
they are.

## The logo

`assets/logo.svg` is the source. `pnpm run icons` renders every icon the app
and the installers use from it.
