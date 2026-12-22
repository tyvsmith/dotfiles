# AGENTS.md

This file provides guidance to coding agents (Claude Code, Codex, and others) when working with code in this repository.

## Repository Overview

Cross-platform dotfiles managed with [chezmoi](https://chezmoi.io/), using Fish shell. Targets macOS, Omarchy and Debian/Ubuntu.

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

# Re-run package installs (triggered automatically when the rendered mise config changes)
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
- **`devpod`**: Uber devpod — registers mise Fish as the login shell on every apply
- **`work`**: work machine (system SSH agent, corporate configs)
- **`decrypt`**: enable age decryption of private configs
- **`backup`**: personal machine — install the restic stack and schedule backups (default off; servers/containers/Macs stay off, Macs use Time Machine)

If no profile is specified, auto-detects from distro (macOS → `macos-work`, Arch → `arch-desktop`, etc.).

Only the profile name lands in the chezmoi config (`[data] profile`). Templates read every other property live with `{{ $p := index .profiles .profile }}` (`$p.tags`, `get $p "work"`, ...), so editing `profiles.yaml` takes effect on the next `chezmoi apply`. The exception is `decrypt`, which `chezmoi init` also reads to enable age encryption: flipping it needs a re-init.

**Available profiles:**

| Profile | Tags | Pkg Managers | Work | Decrypt | Backup | Description |
|---|---|---|---|---|---|---|
| `macos-work` | core, core-extra, container, dev, dev-extra, dev-toolchains, experiment, ai, ui, ui-extra | mise (Brew, MAS) | yes | yes | | Work Mac — corporate dev + GUI (Time Machine) |
| `arch-desktop` | core, core-extra, container, dev, dev-extra, dev-toolchains, experiment, ai, hardware, ui, ui-extra, gaming | mise (pacman, AUR, Flatpak) | | yes | yes | Arch Linux desktop |
| `debian-server` | core | mise (apt) | | | | Debian/Ubuntu server — CLI only |
| `devpod` | core, dev, ai | mise | yes | no | | Work devpod with a mise seed and image or project runtimes |
| `devpod-slim` | core, dev, ai | mise | yes | no | | Compatibility alias for devpod |

### Package management

Read [the mise guide](docs/mise-package-proposal.md) before changing packages.
Profile tags gate shell features and desktop runtimes. Native selection lives in
`home/dot_config/mise/conf.d/40-packages.toml.tmpl`. Edit portable tools in
`home/dot_config/mise/conf.d/30-tools.toml.tmpl`. Keep desktop runtimes
in `20-toolchains.toml.tmpl`. Refresh the devpod seed after changing its tools.
Leave personal `config.toml` and existing global locks to mise.

**Local PKGBUILDs (Arch):**
Packages on no Arch repo or AUR live as PKGBUILDs in `pkgbuilds/<name>/` (outside `home/`). `~/.config/paru/paru.conf` registers the repo as paru's `[dotfiles]` PKGBUILD repository (`Url` = this checkout, `Path = pkgbuilds`), so the mise paru task installs it and `paru -Syu` upgrades it like an AUR package. paru reads the **committed** state (refresh with `paru -Sya`); an uncommitted PKGBUILD is invisible to it. To upgrade, bump `pkgver` and `sha256sums`, regenerate `.SRCINFO` (`makepkg --printsrcinfo > .SRCINFO`), and commit.

### Install Scripts

Scripts use category-based numeric prefixes with gaps for future expansion:

```
00-09  Setup & prereqs
20-29  Repository setup and mise provisioning
40-49  Custom binaries (e.g. THPM bootstrap)
50-59  Tool configuration (e.g. hyprpm plugin sync)
60-69  Shell configuration
70-79  Backup & data services (e.g. restic/resticprofile timers)
80+    Future custom
```

| Script | Description |
|---|---|
| `run_before_01-decrypt.sh.tmpl` | Ensures the age key exists (env/1Password/manual) before chezmoi decrypts; restic secrets are self-caching templates (`op-cached-secret` partial) |
| `run_before_02-verify-prereqs.sh.tmpl` | Verifies profile prerequisites before configs apply (e.g. omarchy present when `de: hyprland-omarchy`) |
| `run_before_03-setup-gitconfig.sh` | Creates `~/.gitconfig` with an `[include]` of the XDG git config before any file applies, so system/devpod defaults survive and other tools' `git config --global` writes land there, not in the managed XDG file |
| `run_onchange_20-configure-pacman-repos.sh.tmpl` | Splices `~/.config/pacman/custom-repos-{head,tail}.conf` into `/etc/pacman.conf` via the omarchy `pre-refresh-pacman` hook (one sudo); omarchy-only |
| `run_onchange_25-install-packages.sh.tmpl` | Install native packages and tools through mise |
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
- All modern CLI tools are abbreviated over old commands (`ls→eza`, `cat→bat`, `diff→difft`, `df→duf`, `du→dust`, `ping→gping`, `grep→rg`, `find→fd`, `sed→sd`, `curl→xh`). Since abbreviations expand visibly before running, this forces learning the new syntax.
- Shorthand abbreviations for longer tool names: `lg→lazygit`, `br→broot`
- Shell greeting shows random CLI tips to teach modern tool usage
