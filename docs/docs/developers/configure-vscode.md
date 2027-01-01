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

This guide explains how to run VSCode in a dev container, so that its terminal and extensions use the same tools as MarkUs. Before you start, follow the [Docker setup guide](set-up-with-docker.md) to clone the repository, build the image and install the dependencies. If you plan to [use git in the container](#using-git-in-the-container-recommended), you can skip its section on pre-commit hooks.

## Install Extension

Install the [Dev Containers extension](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers) in VSCode.

MarkUs includes a dev container configuration that all developers share, in [`.devcontainer/devcontainer.json`](https://github.com/MarkUsProject/Markus/blob/master/.devcontainer/devcontainer.json). You do not need to edit this file. It installs these VSCode extensions inside the dev container:

- [EditorConfig](https://marketplace.visualstudio.com/items?itemName=EditorConfig.EditorConfig) applies the settings in `.editorconfig`, such as indentation.
- [GitLens](https://marketplace.visualstudio.com/items?itemName=eamodio.gitlens) shows git history and blame information in the editor.
- [Prettier](https://marketplace.visualstudio.com/items?itemName=esbenp.prettier-vscode) formats JavaScript, CSS and SCSS files when you save.
- [Ruby LSP](https://marketplace.visualstudio.com/items?itemName=Shopify.ruby-lsp) provides features such as go-to-definition and code completion, and formats Ruby files when you save. It installs the gems it needs the first time it starts, which may take a few minutes.
- [Stylelint](https://marketplace.visualstudio.com/items?itemName=stylelint.vscode-stylelint) shows style problems in CSS and SCSS files.
- [VSCode rdbg Ruby Debugger](https://marketplace.visualstudio.com/items?itemName=koichisasada.vscode-rdbg) is a Ruby debugger.

> 🗒️ **Note**: earlier versions of this guide asked you to create this file yourself. If you did, move your copy out of the `.devcontainer` folder before you pull the shared one. See [Personalize Your Setup](#personalize-your-setup) for how to keep your own changes.

## Open Repository Folder in Dev Container

1. In VSCode, choose `File > Open Folder` and open your clone of the `Markus` repository. Open this folder by itself, not as part of a workspace with several folders. If your clone is in WSL, open it from its WSL path, such as `\\wsl.localhost\Ubuntu\home\<your-username>\Markus`.
2. Open the command palette, by pressing `Ctrl + Shift + P` (`Cmd + Shift + P` on macOS) or choosing `View > Command Palette`.
3. Run `Dev Containers: Reopen in Container`.

The first time may take several minutes, while VSCode installs its server and the extensions.

This also starts MarkUs, at the same address as usual. MarkUs keeps running when you close VSCode. To stop everything, run `docker compose --profile devcontainer down` in a terminal on your computer.

To update dependencies, run `scripts/deps-updater.sh` in the dev container. This does the same as running `docker compose run --rm deps-updater` on your computer.

## Using Git in the Container (recommended)

You can run git commands either inside the dev container or on your computer. Both use the same clone, so commits and branches appear in both places. You only need to follow this section if you want to use git inside the container, which includes the VSCode terminal and the Source Control panel.

We recommend using git in the container because it already includes the [GitHub CLI](https://cli.github.com/) (`gh`) and [prek](https://prek.j178.dev/), which runs the MarkUs pre-commit hooks. VSCode also copies your git name and email into the container.

Run these commands once, in a VSCode terminal inside the dev container:

1. Log in to GitHub, and follow the prompts:

    ```bash
    gh auth login
    ```

    When asked for your preferred protocol, choose the one that your remotes use (run `git remote -v` to check). If you choose SSH, you do not need to generate a new SSH key. Your login is kept when the container is rebuilt.

2. Install the pre-commit hooks:

    ```bash
    prek install
    ```

    The hooks now run each time you commit from inside the dev container. If you had already installed them with `pre-commit`, this replaces them.

The hooks are stored in your clone, so they also run when you commit from outside the dev container. To do that, you need to [install prek](https://prek.j178.dev/installation/) on your computer as well. Otherwise, those commits fail with `prek: not found`.

> 🗒️ **Note**: If your remotes use SSH (`git@github.com:...`), then `git push`, `git pull` and `git fetch` need your SSH key. VSCode shares it with the container through an SSH agent, which must be running on your computer. Your key is not copied into the container.
>
> 1. On your computer (in WSL, if your clone is there), run `ssh-add -l`. If this lists your key, skip to step 4.
> 2. If it says that it could not connect to an agent, add these lines to the end of `~/.bashrc`, and then open a new terminal. They start one agent that all your terminals share:
>
>     ```bash
>     export SSH_AUTH_SOCK="$HOME/.ssh/agent.sock"
>     ssh-add -l >/dev/null 2>&1
>     if [ $? -eq 2 ]; then
>       rm -f "$SSH_AUTH_SOCK"
>       ssh-agent -a "$SSH_AUTH_SOCK" >/dev/null
>     fi
>     ```
>
> 3. Run `ssh-add` to add your key. You need to do this again each time you restart your computer or WSL.
> 4. Quit VSCode completely, and then reopen the dev container. To check that it worked, run `ssh-add -l` in the dev container. It should list the same key.
>
> For other setups, such as SSH agents on Windows or remotes that use HTTPS, see [Sharing Git credentials with your container](https://code.visualstudio.com/remote/advancedcontainers/sharing-git-credentials).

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
