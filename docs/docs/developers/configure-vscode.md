---
permalink: /developers/configure-vscode/
title: Configure VSCode Environment
parent: Developers
nav_order: 8
---
# Developer Guide: Configure VSCode
{: .no_toc }

## Table of contents
{: .no_toc .text-delta }

- TOC
{:toc}

To configure your development environment on VSCode the following steps are required:

## Setup

Install the dev containers [extension](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers) inside VSCode.

### The Shared Configuration

Devcontainer files define the VS Code environment inside a docker container. MarkUs includes one that all developers share: [`.devcontainer/devcontainer.json`](https://github.com/MarkUsProject/Markus/blob/master/.devcontainer/devcontainer.json). You do not need to create or edit any files to use it.

> 🗒️ **Note**: earlier versions of this guide asked you to create this file yourself. If you did, move your copy out of the `.devcontainer` folder before you pull the shared one. See [Personalize Your Setup](#personalize-your-setup) for how to keep your own changes.

Brief explanation of what the file does:

- VSCode runs in the `devcontainer` service in `compose.yaml`. This service uses the same image, files and database as the `rails` service, but is separate from it, so the Rails server keeps running when you open, rebuild or close the dev container. Starting `devcontainer` also starts the rest of MarkUs. A plain `docker compose up` does not start it.
- `runServices` is required: it names the `devcontainer` service, which Docker Compose otherwise skips.
- On startup, VSCode opens the `/app` folder of our application, set by `workspaceFolder`.
- `"shutdownAction": "none"` leaves MarkUs running when you close VSCode. To stop everything, run `docker compose --profile devcontainer down`.
- `remoteEnv` sets the locale to one that the container has. Otherwise, VSCode may choose one that is not installed, which causes `setlocale` warnings in the terminal.
- We are installing these VSCode extensions inside the dev container:
    - `ruby-lsp` provides features such as go-to-definition and code completion, and formats Ruby files when you save. It installs the gems it needs the first time it starts, which may take a few minutes.
    - `vscode-rdbg` is a Ruby debugger.
    - `gitlens` shows git history and blame information in the editor.
    - `prettier-vscode` formats JavaScript, CSS and SCSS files when you save.
    - `vscode-stylelint` shows style problems in CSS and SCSS files.
    - `EditorConfig` applies the settings in `.editorconfig`, such as indentation.

The container also includes git, the [GitHub CLI](https://cli.github.com/) (`gh`), and [prek](https://prek.j178.dev/), which runs the pre-commit hooks when you commit from inside the dev container. To use `gh`, run `gh auth login` once.

Your `gh` login, VSCode Server and the VSCode extensions are stored in Docker volumes, so they are kept when the container is rebuilt. `docker compose down -v` deletes them, along with the database.

### Set Up the Pre-Commit Hooks

The git hook is shared between your computer and the dev container. If you installed it with `pre-commit`, it will not run inside the dev container. To use it in both places, [install prek](https://prek.j178.dev/installation/) on your computer, and then run `prek install -f` in the `Markus` folder to replace the hook.

## Personalize Your Setup

Only change `.devcontainer/devcontainer.json` if the change is useful to all MarkUs developers. Git ignores the personal files described below.

### Override Settings

Put your own settings in `.vscode/settings.json`, in the `Markus` folder. They take priority over the settings in `devcontainer.json`. For example, to stop formatting Ruby files when you save, and to choose your own font size:

```json
{
  "[ruby]": {
    "editor.formatOnSave": false
  },
  "editor.fontSize": 16
}
```

To override a setting for a group of languages, use the same key as `devcontainer.json`, such as `[javascript][javascriptreact][css][scss]`.

Your VSCode *user* settings also apply in the dev container, but they do **not** override `devcontainer.json`. When the same setting is in more than one place, VSCode uses the first one in this order:

1. `.vscode/settings.json`
2. `devcontainer.json`
3. Your user settings

### Add or Turn Off Extensions

To add extensions to every dev container that you use, list them in your user settings (`Preferences: Open User Settings (JSON)` in the command palette), and then rebuild the container:

```json
"dev.containers.defaultExtensions": ["anthropic.claude-code"]
```

To turn off a shared extension, open it in the Extensions panel and choose `Disable (Workspace)`.

### Use Your Own Configuration

Other properties in `devcontainer.json`, such as `remoteEnv` and `dockerComposeFile`, cannot be overridden from another file. To change them, copy the shared file to `.devcontainer/<your-name>/devcontainer.json` and edit the copy. VSCode asks which configuration to use when you open the dev container.

Paths in the copy start from its own folder, so they need an extra `../`. For example, the dev container does not use `compose.override.yaml` by default. To include yours, change `dockerComposeFile` in the copy to:

```json
"dockerComposeFile": ["../../compose.yaml", "../../compose.override.yaml"],
```

The copy does not receive later changes to the shared file, so compare them from time to time.

## Execution

First, follow the [Docker setup guide](set-up-with-docker.md) to build the image and install the dependencies.

To run your code inside the dev container extension open up the command palette, either by pressing down `cmd + Shift + P` (on macOS) or by going to `view > Command Palette` and typing in `Dev Containers: Reopen in Container`
