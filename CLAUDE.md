# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

A devcontainer for nRF Connect SDK (NCS) / Zephyr development. The repo itself is not an application — it's the scaffolding that produces a reproducible toolchain environment in which a Zephyr app (e.g. `example_app/`) can be built with `west`.

Key pieces:
- `.devcontainer/Dockerfile` — builds a Debian image with `nrfutil`, J-Link, and Nordic's toolchain installed via `nrfutil toolchain-manager install` to `/opt/ncs`. Writes `/opt/ncs/toolchain-env.sh` and sources it from `~/.bashrc` so every shell has the toolchain on PATH (including `ZEPHYR_BASE`, `west`, arm-zephyr-eabi GCC, etc.).
- `.devcontainer/devcontainer.json` — bind-mounts the repo into `/home/user/west_workspace/<repo-basename>` (not the default `/workspaces/...`) so it sits as the manifest repo of a west workspace at `/home/user/west_workspace`. A second mount at `/home/user/extra` is sourced from `NRF_DEVCONTAINER_EXTRA_MOUNT_SRC`, defaulting to `/dev/null` when unset.
- `.devcontainer/post_create.sh` — runs `west init -l .` then `west update` from the parent dir, materializing sdk-nrf and all its imports as siblings of this repo.
- `west.yml` — the west manifest. Pins `sdk-nrf` revision (currently `v3.3.0`) and uses `import: true` to pull Zephyr + all NCS modules transitively. Bumping NCS means changing both this revision and the `NCS_VERSION` arg in the Dockerfile so the installed toolchain matches the SDK.

## Using the container without VSCode (agents, CI, headless)

The `.devcontainer/` config is consumable by Microsoft's `devcontainer` CLI (`npm i -g @devcontainers/cli`), which reads the same `devcontainer.json` that VSCode does — so `runArgs`, `mounts`, and `postCreateCommand` all apply.

```bash
devcontainer up --workspace-folder .
devcontainer exec --workspace-folder . bash -c 'west build -b nrf54l15dk/nrf54l15/cpuapp example_app'
devcontainer exec --workspace-folder . bash -c 'west flash'
```

Two gotchas for agent use:
- **Use `bash -c`, not `sh -c`.** Debian's `/bin/sh` is dash, which ignores `BASH_ENV`, so the toolchain won't be on PATH. For POSIX-sh contexts, explicitly `. /opt/ncs/toolchain-env.sh` first.
- **USB passthrough is Linux-host-only.** `--device=/dev/bus/usb` and `/run/udev` don't translate to macOS/Windows Docker Desktop; flashing hardware requires running on a Linux host with the DK attached.

A raw `docker build` + `docker run` is possible but has to mirror `runArgs`/`mounts` by hand — prefer the CLI to avoid drift.

## Working inside the container

The toolchain env is wired three ways so `west` works everywhere: `BASH_ENV` (non-interactive bash, i.e. `docker exec bash -c '...'`), `/etc/profile.d/ncs.sh` symlink (login shells, VS Code terminals), and `~/.bashrc` source (interactive non-login). Raw `sh -c '...'` under dash still won't pick it up — explicitly `. /opt/ncs/toolchain-env.sh` in POSIX-sh agent scripts.

Build the example app:
```
west build -b nrf54l15dk/nrf54l15/cpuapp example_app
```

Re-sync manifest dependencies after editing `west.yml`:
```
west update
```

The west workspace topdir is the parent of this repo (`/home/user/west_workspace`), not this repo itself. `sdk-nrf`, `zephyr`, and other modules live as siblings alongside the repo directory.

## Gotchas baked into the Dockerfile

- J-Link install runs a `udevadm` stub because no udev is present in the build; the stub is removed afterward.
- `nrfutil` tarball is SHA256-pinned — update both `NRFUTIL_VERSION` and `NRFUTIL_SHA256` together.
- Nordic's bundled nrfutil writes logs under `$NRFUTIL_HOME/logs` inside the install dir; that dir is `chmod o+w`'d at build time so the non-root devcontainer user can write to it. If UID mapping changes, this is the usual culprit for permission errors on first build.
- `post_create.sh` chowns the parent directory because the workspace mount point starts off owned by root.

## When modifying

- Changing the NCS revision: update `west.yml` `revision:` and the `NCS_VERSION` build arg in `.devcontainer/Dockerfile` in the same change; rebuild the container.
- Adding a new app: create a sibling directory with `CMakeLists.txt`, `prj.conf`, `Kconfig`, `src/`, then `west build -b <board> <app_dir>`. No changes needed to `west.yml` for apps that live in this repo.
- Adding external modules: add a project entry to `west.yml` and re-run `west update`.
