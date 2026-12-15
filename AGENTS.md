# AGENTS.md

This file provides guidance to coding agents (Claude Code, Codex, and others) when working with code in this repository.

## Repository Overview

Cross-platform dotfiles managed with [chezmoi](https://chezmoi.io/), using Fish shell. Targets macOS and Linux (including immutable distros like Bazzite/Fedora Silverblue).

## Common Commands

```bash
# Apply dotfile changes
chezmoi apply

# Preview changes before applying
chezmoi diff

# Add a new file to management
chezmoi add ~/.config/some/file

# Go to chezmoi source directory
chezmoi cd

# Update from remote and apply
chezmoi update

# Re-run package installs (triggered automatically when packages.yaml changes)
chezmoi apply
```

## Architecture

Chezmoi source state lives in `home/`, selected by the root `.chezmoiroot`.
Keep worktrees and repository tooling outside `home/`. Template includes are
relative to `home/`; shared shell libraries remain in `scripts/lib/`.

### Chezmoi Naming Conventions
- `dot_` prefix → becomes `.` (e.g., `dot_config` → `.config`)
- `private_` prefix → file permissions set to 0600
- `.tmpl` suffix → Go template, rendered with machine-specific data
- `run_before_` / `run_after_` prefix → script runs before/after files are applied, on every `chezmoi apply`
- `run_onchange_` prefix → script runs when its rendered contents change (embed a `sha256sum` of a data file to re-trigger on data edits)

### Profile-Driven Configuration

Machine setup is driven by a single **profile** selected via environment variable or `install.sh`:
```bash
DOTFILES_PROFILE=arch-desktop chezmoi init
./install.sh --profile macos-work
```

Each profile (defined in `home/.chezmoidata/profiles.yaml`) fully specifies:
- **`tags`**: list of category tags (`core`, `core-extra`, `container`, `dev`, `dev-extra`, `dev-toolchains`, `ai`, `experiment`, `hardware`, `ui`, `ui-extra`, `gaming`)
- **Package managers**: `mise`, `brew`, `pacman`, `apt`, `rpm_ostree`, `flatpak`, `appimage`
- **`devpod`**: Uber devpod — runs the devpod bootstrap and login-shell scripts
- **`work`**: work machine (system SSH agent, corporate configs)
- **`decrypt`**: enable age decryption of private configs
- **`backup`**: personal machine — install the restic stack and schedule backups (default off; servers/containers/Macs stay off, Macs use Time Machine)

If no profile is specified, auto-detects from distro (macOS → `macos-work`, Arch → `arch-desktop`, etc.).

Only the profile name lands in the chezmoi config (`[data] profile`). Templates read every other property live with `{{ $p := index .profiles .profile }}` (`$p.tags`, `get $p "work"`, ...), so editing `profiles.yaml` takes effect on the next `chezmoi apply`. The exception is `decrypt`, which `chezmoi init` also reads to enable age encryption: flipping it needs a re-init.

**Available profiles:**

| Profile | Tags | Pkg Managers | Work | Decrypt | Backup | Description |
|---|---|---|---|---|---|---|
| `macos-work` | core, core-extra, container, dev, dev-extra, dev-toolchains, experiment, ai, ui, ui-extra | brew | yes | yes | | Work Mac — corporate dev + GUI (Time Machine) |
| `arch-desktop` | core, core-extra, container, dev, dev-extra, dev-toolchains, experiment, ai, hardware, ui, ui-extra, gaming | pacman, flatpak, appimage | | yes | yes | Arch Linux desktop |
| `debian-server` | core | apt | | | | Debian/Ubuntu server — CLI only |
| `devpod` | core, dev, ai | brew | yes | no | | Work devpod — lean; toolchains from image/repo |
| `devpod-slim` | core, dev, ai | mise | yes | no | | Work devpod — same tools as pinned mise binaries, no Linuxbrew |
| `silverblue` | core, core-extra, container, dev, dev-extra, dev-toolchains, experiment, ai, hardware, ui, ui-extra, gaming | brew, rpm_ostree, flatpak, appimage | | yes | | Silverblue/Bazzite immutable |

**Package categories:**
- **core** (all machines): Shell (fish, atuin, zoxide), modern CLI tools (eza, bat, fd, ripgrep, yazi, trash-cli, etc.), git, neovim, tmux, essential utils
- **core-extra** (machines you sit at): fastfetch, imagemagick, 7zip
- **container**: docker, docker-compose, podman, distrobox, lazydocker
- **dev**: mise, uv, difftastic, shellcheck, tree-sitter-cli, usage
- **dev-extra**: broot, doggo, gping, choose, grex, gum, hyperfine, pv, tokei
- **dev-toolchains**: global mise runtimes at `latest` (bun, node, rust, go, java); without it the mise drop-in carries settings only
- **ai**: herdr (agent CLIs themselves are installed outside packages.yaml)
- **hardware**: bluetui and other hardware interaction tools
- **ui**: Fonts, VS Code, ghostty, browser, 1Password, obsidian
- **ui-extra**: JetBrains, Discord, media apps, macOS extras
- **gaming**: Steam

### OS Detection in Templates
Templates use `{{ if eq .chezmoi.os "darwin" }}` for macOS-specific and `{{ else }}` for Linux paths (e.g., Homebrew paths, SSH agent sockets).

### Package Management

Packages are defined once in `home/.chezmoidata/packages.yaml` and installed via platform-specific package managers:
- **macOS**: Homebrew formulas + casks
- **Arch Linux**: paru (handles both official repos and AUR)
- **Debian/Ubuntu**: apt (native repos only)
- **Immutable Fedora (Silverblue/Bazzite)**: rpm-ostree (for OS-integrated packages only)
- **Linux GUI**: Flatpak (Flathub) or AppImage (GitHub releases)

The YAML key is the default package name for all package managers. Native manager fields (`brew`, `pacman`, `apt`) are **tri-state**:
- absent → available, use YAML key as package name
- string → available, use string as package name (e.g., `pacman: python-llm`)
- `false` → excluded from this manager (e.g., `brew: false`)

Brew modifier fields:
- `brew_cask: true` — marks as Homebrew cask (macOS-only); name from `brew:` or YAML key; cascades to next manager on Linux
- `brew_tap:` — Homebrew tap required before install

Opt-in manager fields are present when available:
- `mise:` — mise backend spec (`aqua:owner/repo` preferred, `github:owner/repo` when aqua lacks it); installs a prebuilt release binary
- `rpm_ostree:` — rpm-ostree package (`true` = use YAML key, string = override name; for immutable Fedora)
- `flatpak:` — Flatpak app ID
- `appimage:` — GitHub repo (`owner/name`) for AppImage download

Cascade order: `mise → brew → brew_cask → mas → pacman → apt → rpm_ostree → flatpak → appimage`. Each package goes to the first enabled manager that can handle it. `home/.chezmoitemplates/cascade-filter` owns that rule: called as `includeTemplate "cascade-filter" (dict "root" $ "manager" "pacman") | fromJson`, it returns the packages that land on one manager as `[{name, key, display, pkg}]`, and every install script is one `range` over that list. Homebrew taps come from the formulas and casks that actually land on brew. Each manager has its own `run_onchange_*` script with a profile guard that renders to `exit 0` when the manager is not enabled.

**mise packages (`devpod-slim`):**
Profiles with `mise: true` install every package that declares a `mise:` backend as a prebuilt release binary, with no Linuxbrew. `home/dot_config/mise/conf.d/20-packages.toml.tmpl` renders them at `"latest"`; `home/.chezmoitemplates/mise-packages.lock` (committed, generated) pins each to an exact version, URL, and sha256 per platform. chezmoi merges those pins into the machine's own `~/.config/mise/mise.lock` (`home/dot_config/mise/modify_mise.lock`): it adds missing tools and takes newer repo pins, keeps versions upgraded locally, and never touches or removes entries it does not manage (toolchains, `mise use -g`). The install script runs `mise install --locked` on the managed tools. Packages without a `mise:` field (git, wget, tree, socat) come from the devpod image.

- Add or remove a package: edit `packages.yaml`, run `scripts/mise-lock`, commit both files.
- Upgrade: `scripts/mise-lock --bump`, review the lockfile diff, commit. Machines update on the next apply.
- Local mise use is safe: `mise use -g`, toolchains, and `mise upgrade` write the same lockfile, and the merge keeps their entries.
- Devpods run Debian 12 (glibc 2.36). Some upstream gnu builds need newer glibc: pick a static build with `mise_opts: { matching: "musl" }` or hold a version line with `mise_version`. The install script warns about any managed binary `ldd` cannot resolve.
- Reset a machine's lockfile to exactly the repo's (drops stale entries, including local-only pins): `scripts/mise-lock --force-overwrite` on that machine.

**Local PKGBUILDs (Arch):**
Packages on no Arch repo or AUR live as PKGBUILDs in `pkgbuilds/<name>/` (outside `home/`). `~/.config/paru/paru.conf` registers the repo as paru's `[dotfiles]` PKGBUILD repository (`Url` = this checkout, `Path = pkgbuilds`), so `pacman: <name>` in `packages.yaml` installs it and `paru -Syu` upgrades it like an AUR package. paru reads the **committed** state (refresh with `paru -Sya`); an uncommitted PKGBUILD is invisible to it. To upgrade, bump `pkgver` and `sha256sums`, regenerate `.SRCINFO` (`makepkg --printsrcinfo > .SRCINFO`), and commit.

**Debian/Ubuntu apt availability:**
The apt install script uses runtime `apt-cache` checks to determine package availability, so it works correctly across different Debian/Ubuntu versions without static exclusion lists. Packages available in Ubuntu 24.04 but missing in Debian Bookworm (e.g., eza, sd, git-delta, gping, yq, hyperfine) will be installed where available and skipped with warnings where not.

### Key Files
- `home/.chezmoidata/packages.yaml` - Single source of truth for all package definitions across platforms
- `home/.chezmoidata/profiles.yaml` - Machine profile definitions (tags, pkg managers, work, decrypt)
- `home/.chezmoitemplates/cascade-filter` - Package manager selection: returns one manager's package list as JSON
- `home/dot_config/fish/fish_plugins.tmpl` - Fisher plugin manifest (OS-specific)
- `home/dot_config/git/config.tmpl` - Git config with delta pager, useful aliases

### Install Scripts

Scripts use category-based numeric prefixes with gaps for future expansion:

```
00-09  Setup & prereqs
10-19  Native package managers
20-29  (reserved)
30-39  Containerized/sandboxed package managers
40-49  Custom binaries (e.g. THPM bootstrap)
50-59  Tool configuration (e.g. hyprpm plugin sync)
60-69  Shell configuration
70-79  Backup & data services (e.g. restic/resticprofile timers)
80+    Future custom
```

| Script | Description |
|---|---|
| `run_before_00-devpod-bootstrap.sh.tmpl` | Devpod-only: sets up the Linuxbrew directory layout (brew devpods) and restores the `~/.linuxbrew` snapshot before package installs |
| `run_before_01-decrypt.sh.tmpl` | Ensures the age key exists (env/1Password/manual) before chezmoi decrypts; restic secrets are self-caching templates (`op-cached-secret` partial) |
| `run_before_02-verify-prereqs.sh.tmpl` | Verifies profile prerequisites before configs apply (e.g. omarchy present when `de: hyprland-omarchy`) |
| `run_before_03-setup-gitconfig.sh` | Creates `~/.gitconfig` with an `[include]` of the XDG git config before any file applies, so system/devpod defaults survive and other tools' `git config --global` writes land there, not in the managed XDG file |
| `run_onchange_10-install-packages-homebrew.sh.tmpl` | Homebrew formulas (+ Homebrew install on Linux) |
| `run_onchange_11-install-packages-cask.sh.tmpl` | Homebrew casks (macOS only) |
| `run_onchange_12-install-packages-pacman.sh.tmpl` | Arch Linux packages via paru |
| `run_onchange_13-install-packages-apt.sh.tmpl` | Debian/Ubuntu packages via apt |
| `run_onchange_15-install-packages-rpm-ostree.sh.tmpl` | Immutable Fedora packages via rpm-ostree |
| `run_onchange_16-install-packages-mise.sh.tmpl` | mise packages at lockfile-pinned versions; installs a pinned mise via mise.run; links `~/.local/bin/fish` |
| `run_onchange_20-configure-pacman-repos.sh.tmpl` | Splices `~/.config/pacman/custom-repos-{head,tail}.conf` into `/etc/pacman.conf` via the omarchy `pre-refresh-pacman` hook (one sudo); omarchy-only |
| `run_onchange_30-install-packages-flatpak.sh.tmpl` | Flatpak GUI apps (Linux, tier 4+) |
| `run_onchange_31-install-packages-appimage.sh.tmpl` | AppImage downloads (Linux, last resort) |
| `run_onchange_40-install-thpm.sh.tmpl` | Installs THPM (Theme Hook Plugin Manager) from a pinned source commit and enables the listed integrations; omarchy-only |
| `run_onchange_50-configure-hyprpm.sh.tmpl` | Adds hyprpm repos and enables declared plugins; omarchy-only |
| `run_onchange_55-enable-desktop-to-launcher.sh.tmpl` | Enables `desktop-to-launcher.path`, which moves `~/Desktop/*.desktop` (e.g. Steam's "Add desktop shortcut") into the app menu and points non-Steam shortcuts at their Steam custom-art icon; omarchy-only |
| `run_onchange_59-configure-fish-shell.sh.tmpl` | Registers fish in `/etc/shells` and sets it as the login shell once package managers have installed it (`configure_fish_login_shell` in `scripts/lib/common.sh`) |
| `run_onchange_60-install-fisher.sh.tmpl` | Installs Fisher and Fish plugins |
| `run_onchange_70-configure-restic.sh.tmpl` | Registers resticprofile systemd timers (user `default` + root `system`/etc); `backup` profiles only |
| `run_after_90-devpod-shell.sh.tmpl` | Devpod-only: re-runs `configure_fish_login_shell` on every apply, since devpods reset `/etc/shells` and the login shell on restart |

### Backups (restic + resticprofile)

`backup: true` profiles run [resticprofile](https://creativeprojects.github.io/resticprofile/) against a REST server on the homelab NAS (`--append-only`, per-host repo `ty/<host>`). Config: `home/dot_config/resticprofile/private_profiles.yaml.tmpl`.

- **Two profiles**: `default` (user `$HOME` + a staged manifest of system state → user-scoped `user_logged_on` timers) and `system` (`/etc` as root → a root timer; needs one sudo escalation, see below).
- **Secrets** (never committed): repo encryption key + REST transport key, fetched from `op://dev-keys/restic-<host>/*` once via the `op-cached-secret` partial, then served from on-disk cache (`~/.config/resticprofile/{password,rest-pass}`).
- **Manifest**: `default` stages package/toolchain lists (pacman, AUR, flatpak, AppImage, brew, cargo, npm, pipx, uv, mise, go) and enabled systemd units into `~/.local/state/restic-system/`, captured by the `$HOME` backup — a record of system state without a root timer.
- **Excludes** keep the repo lean (verified ~39 GiB of a 4.9 TB home): caches, container/VM images, toolchain registries, build outputs, Steam installs (saves kept), local `~/Backups`. No `retention` block — pruning is server-side (clients can't forget against `--append-only`).
- **Root `system` timer**: a non-root `chezmoi apply` cannot create system timers. `run_onchange_70` registers it via `sudo -n` if passwordless sudo is available, otherwise it prints the one `sudo … --name system schedule` command to run by hand. The user `default` timers always register without sudo.

## Tests

Regression suite for `voxtype-cleanup` — runs the live LLM script against known inputs and checks outputs with M-of-N pass logic to handle non-determinism.

```bash
./tests/voxtype/run.sh
```

Skips cleanly when `~/.config/voxtype/secrets.env` is missing or any required env var is absent. To test the skip path: `VOXTYPE_LLM_API_KEY="" ./tests/voxtype/run.sh`. Tuning: `VOXTYPE_TEST_RUNS=5 VOXTYPE_TEST_THRESHOLD=3 ./tests/voxtype/run.sh`.

### Philosophy
- All modern CLI tools are abbreviated over old commands (`ls→eza`, `cat→bat`, `rm→trash-put`, `diff→difft`, `df→duf`, `du→dust`, `ping→gping`, `grep→rg`, `find→fd`, `sed→sd`, `curl→xh`). Since abbreviations expand visibly before running, this forces learning the new syntax.
- Shorthand abbreviations for longer tool names: `lg→lazygit`, `br→broot`
- Shell greeting shows random CLI tips to teach modern tool usage
