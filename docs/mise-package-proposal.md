# Package management with mise

Chezmoi renders the selected profile. [One hook](../home/run_onchange_25-install-packages.sh.tmpl) runs mise after the Arch repository hook and before Fish setup. Changes to rendered packages, tools or toolchains trigger a new install. An unchanged apply skips the hook, including the mise check. The hook uses an existing compatible mise or installs v2026.12.11 in `~/.local/bin`.

## Where to edit

- [Native packages](../home/dot_config/mise/conf.d/40-packages.toml.tmpl) use [mise bootstrap packages](https://mise.jdx.dev/bootstrap/packages/). Add a quoted name to a group. `$cli` selects pacman or Brew, and `$apps` selects pacman or Brew casks. Keep different names in the Arch and Mac sections. Use an explicit `aur:` key for AUR packages because mise chooses a manager before checking repository contents.
- [Tools](../home/dot_config/mise/conf.d/30-tools.toml.tmpl) appear in both provisioning and normal shells. Use `npm:` for persistent Node CLIs and `pipx:` for Python CLIs. Keep project dependencies in their own projects.
- [Toolchains](../home/dot_config/mise/conf.d/20-toolchains.toml.tmpl) follow the `dev-toolchains` tag. Settings and tasks have their own files.

Mise [loads global conf.d files automatically](https://mise.jdx.dev/configuration.html#split-config-with-conf-d). Keep personal overrides in `~/.config/mise/config.toml`. The hook runs from `/` to avoid project settings. Personal global tools and native packages can participate in the install, so a broken personal declaration can stop an apply.

For a personal override of a managed tool, name the file explicitly. `mise use -g` can edit the managed fragment or refuse an ambiguous target. Chezmoi can overwrite edits to managed files.

```sh
mise use --path ~/.config/mise/config.toml node@24
```

| Profile | Installation | Trade-off |
|---|---|---|
| Arch | pacman and AUR through mise, then a mise task for two Omarchy packages and the local Selkies PKGBUILD | Requires Omarchy and paru. The built-in AUR manager can select yay when both helpers exist. Review package sources when moving between repositories. |
| Mac | Brew formulas, then casks, then App Store IDs | Sign in to the App Store first. Tap names stay qualified. Brew owns linking and vendor files. |
| Debian/Ubuntu | apt installs Fish, git, socat, tree and wget. mise installs 26 portable tools | Avoids optional apt packages that differ by release. Requires upstream downloads and a supported Linux architecture. |
| Devpod | 33 tools seeded on first install including Fish. `devpod-slim` selects the same config | The image supplies git, wget and tree. Project runtimes remain local. |

Arch and Mac install the five desktop runtimes at `latest`. Existing system mise installations remain under their original manager.

## Optional Linux apps

Choose one source per app. Neither example is enabled.

### Flatpak

Install Flatpak and enable Flathub in the desired scope first. In [40-packages](../home/dot_config/mise/conf.d/40-packages.toml.tmpl), add this inside the Arch branch above `[tasks.paru]`, while `[bootstrap.packages]` is active.

```gotemplate
{{ includeTemplate "mise-packages" (list "flatpak" "org.keepassxc.KeePassXC") }}
```

Use [`flatpak` for system installs or `flatpak-user` for per-user installs](https://mise.jdx.dev/bootstrap/packages/). Check the remote with `flatpak remotes`. The existing install hook handles both scopes. Use `flatpak update` for upgrades.

### AppImage

For a single executable published on GitHub, use the [GitHub backend](https://mise.jdx.dev/dev-tools/backends/github.html). Append this example to [30-tools](../home/dot_config/mise/conf.d/30-tools.toml.tmpl) outside the Debian and devpod block.

```gotemplate
{{ if and (eq .profile "arch-desktop") (eq .chezmoi.arch "amd64") -}}
[tools]
"github:keepassxreboot/keepassxc" = { version = "2.8.0", asset_pattern = "KeePassXC-2.8.0-1-x86_64.AppImage", format = "raw", bin = "keepassxc" }
{{ end -}}
```

This pins one [release asset](https://github.com/keepassxreboot/keepassxc/releases/tag/2.8.0). Update the version and filename together. Use a wildcard only when it matches one asset for the target architecture. Mise exposes `keepassxc` on the activated PATH. Check FUSE requirements and add a desktop entry and icon separately if needed.

## Inspect and update

Preview the merged global configuration after applying the files.

```sh
mise -C / config ls
mise -C / bootstrap packages apply --dry-run
mise -C / install --dry-run
```

## Devpod seed

Chezmoi [creates](https://www.chezmoi.io/reference/source-state-attributes/) `~/.config/mise/mise.lock` from [the seed](../home/dot_config/mise/create_mise.lock) only when a devpod has no lock. Ordinary installs use matching pins and resolve missing tools, including personal additions. CI uses `--locked` to require download URLs for the candidate.

Seed updates leave existing pods alone. Use `mise -C / upgrade` for local updates. Debian servers resolve versions independently on fresh installs, so two servers can differ. An unchanged apply skips installation on every profile.

[Devpod CI](../.github/workflows/devpod.yml) runs weekly or manually on main. It [refreshes](https://mise.jdx.dev/dev-tools/mise-lock.html) both Linux architectures, installs the candidate on Debian 12 x64 and checks shared libraries and Fish before opening a draft PR. Review the URLs and checksums. Arm64 binaries are not executed.

When changing the tool list, refresh the seed in the same PR from a clean devpod with the new declarations and no personal tools. Run from the checkout.

```sh
mise -C / lock --global --bump --platform linux-x64 --platform linux-arm64
cp ~/.config/mise/mise.lock home/dot_config/mise/create_mise.lock
```

Keep the musl builds and version ranges for Debian 12. The bat 0.27 binary requests glibc 2.39, so allow patch releases within 0.26.

## Migration checklist

- [x] Remove the YAML catalog, manager cascade, separate installers, custom lock merger, preview and Linuxbrew snapshots
- [x] Compare desktop inventories, dry-run Arch and install the Debian and devpod tool sets in Debian 12
- [ ] Verify a fresh Omarchy machine, a signed-in Mac and a real work pod after restart. On persistent pods tracking main, run `chezmoi update` after merge. Restart alone can reuse the previous checkout
- [ ] [Investigate recoverable alternatives to rm](https://github.com/tyvsmith/dotfiles/issues/84). Native `rm` bypasses the trash in Fish and Bash

Keep existing Brew prefixes and release assets through migration. Reverting the PR restores the previous installer on the next apply. It cannot undo package transactions or restore deleted files.
