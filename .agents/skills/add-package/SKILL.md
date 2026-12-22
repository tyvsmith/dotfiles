---
name: add-package
description: Add a persistent native package or CLI to the dotfiles mise configuration.
---

# Add a package

- Verify the package name with the target manager. Check the upstream release for mise tools.
- Edit `home/dot_config/mise/dotfiles/config.toml.tmpl` for native packages. Use the shared desktop section for identical Brew and pacman names. Keep qualified taps and put local PKGBUILDs in the paru task.
- Edit `home/dot_config/mise/conf.d/20-packages.toml.tmpl` for versioned tools. Prefer mise backends such as `npm:` or `pipx:` for persistent language CLIs.
- For pinned Linux tools follow [the lock procedure](../../../docs/mise-package-proposal.md). Keep the Debian and devpod shared subset compatible with Debian 12.
- Run `python3 tests/chezmoi/test_source_root.py` and dry-run the affected profile in a temporary home. Leave live installation to the requested apply.
