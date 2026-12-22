# Package management with mise

Chezmoi renders the selected profile. [One hook](../home/run_onchange_25-install-packages.sh.tmpl) runs mise after the Arch repository hook and before Fish setup. Changes to the rendered config or Linux lock trigger a new install. An unchanged apply skips the hook, including the mise check. The hook uses an existing compatible mise or installs v2026.12.11 in `~/.local/bin`.

## Where to edit

- [Native packages](../home/dot_config/mise/dotfiles/config.toml.tmpl) use [mise bootstrap packages](https://mise.jdx.dev/bootstrap/packages/). Add a quoted name to a group. `$cli` selects pacman or Brew, and `$apps` selects pacman or Brew casks. Keep different names in the Arch and Mac sections. Use an explicit `aur:` key for AUR packages because mise chooses a manager before checking repository contents.
- [Tools](../home/dot_config/mise/conf.d/20-packages.toml.tmpl) appear in both provisioning and normal shells. Use `npm:` for persistent Node CLIs and `pipx:` for Python CLIs. Keep project dependencies in their own projects.
- The hook sets `MISE_CONFIG_DIR` only while installing. Personal global config, the user's lockfile and project runtimes stay separate. No merge, automatic pruning or uninstall runs.

| Profile | Installation | Trade-off |
|---|---|---|
| Arch | pacman and AUR through mise, then a mise task for two Omarchy packages and the local Selkies PKGBUILD | Requires Omarchy and paru. The built-in AUR manager can select yay when both helpers exist. Review package sources when moving between repositories. |
| Mac | Brew formulas, then casks, then App Store IDs | Sign in to the App Store first. Tap names stay qualified. Brew owns linking and vendor files. |
| Debian/Ubuntu | apt installs Fish, git, socat, tree and wget. mise installs 26 portable tools | Avoids optional apt packages that differ by release. Requires upstream downloads and a supported Linux architecture. |
| Devpod | 33 locked tools including Fish. `devpod-slim` selects the same config | The image supplies git, wget and tree. Project runtimes remain local. |

Arch and Mac install the five desktop runtimes at `latest`. Existing system mise installations remain under their original manager. For Flatpak, enable system Flathub and add a `flatpak:` entry under Arch. No current package requires Flatpak. AppImage downloads and immutable Fedora provisioning are retired.

## Inspect and update

Run after rendering. Keep the config override scoped to the command.

```sh
MISE_CONFIG_DIR="$HOME/.config/mise/dotfiles" mise -C / bootstrap packages apply --dry-run
MISE_CONFIG_DIR="$HOME/.config/mise/dotfiles" mise -C / install --dry-run
```

For Linux pins, edit the exact tool version, then render **devpod** because it includes the Debian subset. From the repository root, use a temporary directory to refresh the [native lock](https://mise.jdx.dev/dev-tools/mise-lock.html).

```bash
set -e
scratch=$(mktemp -d)
lock=home/dot_config/mise/dotfiles/mise.lock
chezmoi -S "$PWD" --override-data '{"profile":"devpod"}' execute-template \
  < home/dot_config/mise/conf.d/20-packages.toml.tmpl > "$scratch/mise.toml"
cp "$lock" "$scratch/mise.lock"
(
  cd "$scratch"
  export MISE_TRUSTED_CONFIG_PATHS="$scratch" MISE_CONFIG_DIR="$scratch/config"
  mise lock --platform linux-x64 --platform linux-arm64
  mise install --locked --dry-run
)
cp "$scratch/mise.lock" "$lock"
git diff -- "$lock"
```

Check both architectures, URLs and checksums before committing. Keep musl builds where newer glibc requirements break Debian 12. Exact pins override a newer local version for these tools. Change the declaration to upgrade.

## Migration checklist

- [x] Remove the YAML catalog, manager cascade, separate installers, custom lock merger, preview and Linuxbrew snapshots
- [x] Compare desktop inventories, dry-run Arch and install the Debian and devpod tool sets in Debian 12
- [ ] Verify a fresh Omarchy machine, a signed-in Mac and a real work pod after restart. On persistent pods tracking main, run `chezmoi update` after merge. Restart alone can reuse the previous checkout
- [ ] [Investigate recoverable alternatives to rm](https://github.com/tyvsmith/dotfiles/issues/84). Native `rm` bypasses the trash in Fish and Bash

Keep existing Brew prefixes and release assets through migration. Reverting the PR restores the previous installer on the next apply. It cannot undo package transactions or restore deleted files.
