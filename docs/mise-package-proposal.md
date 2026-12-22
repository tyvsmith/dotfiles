# Keep native installers and use mise for tools

## Devpod decision

The prototype now uses the pinned mise toolset on creation and restart. A restart runs `chezmoi init --apply`, which can reuse a stale checkout. After merge, run `chezmoi update` on persisted pods tracking main to fetch and apply the migration. Keep the existing release asset until the last Brew pod migrates. `devpod-slim` remains an alias. Both names render the same 33 tools. The branch removes snapshot restoration, release publication and Brew cleanup. It leaves installed Brew trees and remote release assets alone.

Git, wget and tree depend on the image. Check those commands on a fresh pod. Both shells expand `rm` to `trash-put`. The pinned mise build cannot lock the source-only trash-cli release. The installer uses mise-managed uv to build trash-cli 0.26.9.29 outside the 33-tool lock unless a user or system copy already exists. This requires PyPI access and leaves transitive Python dependencies unpinned. Verify the Fish login path and work repository runtimes on an upgraded pod. Roll back to `de204bf` to restore the Brew path.

The installer links Fish before installing the remaining tools. The link follows mise’s `latest` directory. Each apply repairs a missing or broken link. If uv cannot install trash-cli, setup warns and continues. The `rm` shortcut will fail until `trash-put` is available.

- [x] Verify the Debian 12 install with a stale Brew Fish present, run the workflow’s tool checks and confirm that Fish loads the work profile
- [x] Upgrade Fish from 4.9.3 to 4.10.0, prune the old version and verify login. Break the link and confirm a repeat apply repairs it
- [ ] Run hosted CI and check a real work pod after migration and restart. The local container had the login shell preconfigured

## Original comparison at de204bf

The findings below describe the earlier five-profile experiment. The new devpod intentionally differs from that baseline.

Keep the [catalog](../home/.chezmoidata/packages.yaml) and [profile gates](../home/.chezmoitemplates/cascade-filter). Keep paru, Brew Bundle and the apt availability check. Keep Flatpak support. Use mise for desktop runtimes, slim binaries and any persistent language CLI we choose to move.

A single mise command would still need repository setup, a separate paru path, apt filtering and a bootstrap binary. It would also change who installs Mac apps and populates the Linuxbrew cache. The [preview](../scripts/mise-package-preview) measures that tradeoff without switching live installers.

## Scope and parity

The prototype accepts five profiles. It drops Silverblue, rpm-ostree and AppImage provisioning. Existing chezmoi installs still follow main, including its retired paths. Remove those paths separately at cutover. Keep generic Debian distinct from both work devpods.

Compared against [2dab1a5](https://github.com/tyvsmith/dotfiles/commit/2dab1a55cb3a08ea839406a46bb7612c31ced7af) on December 22, 2026. All 276 sorted rows matched on profile, original provider, key, installed name, tap, version constraint and backend options. I also parsed the generated TOML and checked the routed names, exceptions and slim specs against the base resolver.

| Profile | Base selection | Prototype and observed preview |
|---|---|---|
| arch-desktop | 86 paru | 79 pacman and 4 AUR reported installed, 3 explicit paru targets |
| macos-work | 62 formulas, 23 casks, 2 MAS | Darwin render with 4 qualified taps and both IDs. Extra bootstrap formula `mas` as on main. Linux skipped the Mac config |
| devpod | 38 formulas | Linux dry run planned 38 requested bottles and 45 dependencies, plus privileged prefix creation and ownership changes |
| devpod-slim | 33 release tools | Pinned mise planned all 33 with the copied lock |
| debian-server | 32 apt candidates | Arch skipped apt. An offline Ubuntu 22.04 container planned an update and all 32 installs |

The resolver still enforces tags, OS, desktop, work, decrypt and backup. For example, Hindsight stays personal and resticprofile requires backups. The prototype adds five Arch routing hints to the shared catalog. Recheck them against sync databases when package sources move. No retained profile selects a Flatpak or AppImage today.

## What runs

[Bootstrap packages](https://mise.jdx.dev/bootstrap/packages/) share host state. `mise install` manages versioned tools separately. A manager can skip every entry and exit successfully. Explicit manager keys keep Linuxbrew separate from apt on Debian. Manager preference alone cannot implement repository fallback or the profile gates.

- [pacman](https://mise.jdx.dev/bootstrap/packages/pacman.html) invokes pacman. Both qualified desktop names reported missing and both bare names reported installed. The dry run retained the qualifiers. Cached sync data showed CachyOS Claude Desktop 19.39161.1-1 and Omarchy 19.39161.4-1. The installed version matched CachyOS. A version match alone cannot establish origin. Keep both `omarchy/` names in the generated paru task. Check source and version after installation, since `--needed` can keep an equal version.
- [AUR](https://mise.jdx.dev/bootstrap/packages/aur.html) checks foreign packages. All four routed names appeared in the AUR RPC and local foreign list. A missing probe selected `yay -S --aur --noconfirm` with both helpers present. This bypasses paru review preferences. Neither Arch manager can install arbitrary pinned versions.
- [Selkies](../pkgbuilds/selkies-bin/PKGBUILD) also passed AUR status because it was foreign. Fresh installs need [paru's committed file repository](../home/dot_config/paru/paru.conf.tmpl). The explicit task is custom glue. Bootstrap apply alone omits it. Keep the current single paru transaction in production.
- [apt](https://mise.jdx.dev/bootstrap/packages/apt.html) uses dpkg-query and apt-get. It supports exact distro versions. Its dry run never proved candidates exist. One unavailable name can fail the batch. Retain [apt-cache probing](../home/run_onchange_13-install-packages-apt.sh.tmpl) after refreshing indexes.
- [Flatpak](https://mise.jdx.dev/bootstrap/packages/flatpak.html) invokes flatpak. A separate Firefox probe planned system scope. Keep system Flathub setup and verify remote choice first. User scope uses `flatpak-user`. Leave manually installed apps, launchers and backup inventory alone.
- AppImage produced an unknown-manager warning and an empty plan. A [package plugin](https://mise.jdx.dev/bootstrap/packages/plugins.html) would add another installer. A [GitHub backend](https://mise.jdx.dev/dev-tools/backends/github.html) can fetch a matching asset. It lacks the [desktop entry and icon work](../home/run_onchange_31-install-packages-appimage.sh.tmpl). The catalog's [Beeper release endpoint](https://api.github.com/repos/nickvdp/beeper/releases/latest) returned 404, also reproduced with mise's versions host disabled. Arch keeps beeper-bin.

## Homebrew ownership

- [Formulae](https://mise.jdx.dev/bootstrap/packages/brew.html) use mise's bottle installer and source builder. It writes the standard prefix without invoking brew. It supports Apple Silicon and Linux x64/arm64, skipping Intel Mac formulas. Third-party taps need compatible metadata or Ruby definitions. A successful plan can omit unsupported formulas with warnings.
- [Casks](https://mise.jdx.dev/bootstrap/packages/brew-cask.html) use mise's downloader and artifact handlers. Existing Homebrew ownership affects upgrades and removal. Qualifying borders, omniwm, skhd-zig and voxtype preserves tap identity but leaves actual artifact handling unverified.
- [MAS](https://mise.jdx.dev/bootstrap/packages/mas.html) invokes mas. Install the helper first, expose it on PATH, sign into the App Store and recheck IDs 937984704 and 1607635845. A first pass can skip MAS.
- Keep Brew Bundle for Mac and Linuxbrew to preserve tap handling, prefix layout, cache stamps and vendor files. The prototype omits forced cleanup and blanket relinking. Switching would change devpod cleanup behavior. Decide explicitly whether to keep unmanaged formulas before replacing that contract.

## Tools and versions

Tested Linux x64 [2026.12.11](https://github.com/jdx/mise/releases/tag/v2026.12.11) and the checksum-verified [slim pin 2026.10.17](https://github.com/jdx/mise/releases/tag/v2026.10.17). Both accepted bootstrap status and apply previews for apt, AUR, pacman, Flatpak and MAS declarations, plus npm and pypi tool previews. Use the tested December build for the full experiment. The October pin suffices for slim. Earlier versions and Mac binaries remain unverified.

- Keep [runtime settings](../home/dot_config/mise/conf.d/10-dotfiles.toml.tmpl), desktop Bun, Node, Rust, Go and Java, system Python and project overrides. Devpods inherit image or project runtimes. Keep local config and tasks writable outside generated declarations.
- Keep [slim installation](../home/run_onchange_16-install-packages-mise.sh.tmpl), managed-only lock merging, Fish link and libc checks. The copied v2 lock resolved tree-sitter 0.25.10 and preserved musl selectors for Atuin and Yazi. Dry runs cannot check Debian 12 execution or arm64 assets.
- Inspected mise Node prefixes contained npm alone. uv owned evernote-backup 1.15.0. pipx owned copr-cli and packitos. Leave those personal choices in place, including Fedora publishing clients. Dropping an OS profile need not uninstall tools.
- Disposable `[tools]` probes resolved `"npm:prettier" = "latest"` and `"pypi:evernote-backup" = "1.15.0"` on both builds. [npm](https://mise.jdx.dev/dev-tools/backends/npm.html) defaults to an embedded installer and usually needs Node at runtime. [pypi](https://mise.jdx.dev/dev-tools/backends/pypi.html) uses isolated environments through uv or pipx. Add approved persistent CLIs once under their profile gate, separately from the slim lock. Keep project dependencies local. Check PATH across Node switches and Omarchy dispatchers before removing any old owner.

## Reproduce

To reproduce the 276-row comparison, use revision `de204bf`. Run from the checkout with Python 3.11+, chezmoi and mise. Use a fresh temporary parent outside other mise projects. The preview uses a separate HOME, reads host package state and may fetch metadata. It never invokes a real install. Mac entries require a Mac for a useful status. Put the pinned binary first on PATH for slim.

```bash
set -eu
scratch=$(mktemp -d)
base=2dab1a55cb3a08ea839406a46bb7612c31ced7af
mkdir -p "$scratch/base/scripts"
git archive "$base" .chezmoiroot home/.chezmoidata home/.chezmoitemplates \
  home/dot_config/mise/conf.d | tar -x -C "$scratch/base"
cp scripts/mise-package-preview "$scratch/base/scripts/"
for profile in arch-desktop macos-work devpod devpod-slim debian-server; do
  "$scratch/base/scripts/mise-package-preview" "$profile" "$scratch/base/$profile"
  scripts/mise-package-preview "$profile" "$scratch/$profile" --preview
  cmp "$scratch/base/$profile/selection.json" "$scratch/$profile/selection.json"
done
```

The baseline copy serves only to compare selections. It predates the routing hints. To repeat the apt probe on Linux with a local Ubuntu image and standalone mise binary, run the following.

```bash
podman run --rm --pull=never --network=none \
  -v "$(command -v mise):/usr/local/bin/mise:ro" \
  -v "$scratch/debian-server/mise.toml:/tmp/mise.toml:ro" \
  -w /tmp -e MISE_TRUSTED_CONFIG_PATHS=/tmp ubuntu:22.04 \
  sh -c 'mise bootstrap packages status --json && mise bootstrap packages apply --dry-run'
```

## Migration and rollback

1. Retire Fedora detection, profiles, rpm-ostree, AppImage provisioning and related fixtures together. Reject retired profile names before resolving gates. Keep Debian auto-detection and explicit work profiles.
2. Prefer the existing installers. For a single entry point, mise tasks can call them, at the cost of maintaining wrappers. Full bootstrap adoption accepts the installer and ownership changes above.
3. Before cutover, provision mise independently of the catalog that installs it. Keep one final owner. Prepare custom repos, sync metadata, paru config and Flathub before resolving packages. Main currently schedules custom repo setup after Arch packages. Check fresh Arch, Mac, Debian and both devpods, then repeat with an unmanaged tool and a local pin. Verify cache restore, missing packages, app launch, PATH and lock preservation.
4. Switch one owner per package. Save the previous manifests, lock, installed versions and prefix snapshot. Roll back by restoring the prior declarations and installer, then reconciling changed artifacts with their original manager. Reverting Git alone cannot undo prefix writes. Avoid prune and forced cleanup. The preview leaves only disposable output and needs no host rollback.
