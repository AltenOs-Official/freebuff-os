# Architecture

Selected stack. Every choice is recorded in `docs/decisions/README.md`.

## Foundation

- **Base:** Debian 13 "trixie", amd64. Kernel 6.12 LTS, systemd 257, support to 2030 (LTS).
- **Boot:** GRUB on BIOS and UEFI; identity carried by Plymouth, not by a themed GRUB menu.
- **Filesystem:** btrfs with subvolumes `@`, `@home`, `@snapshots`, `@var-log`, zstd compression.
- **Updates:** mutable root; snapper pre/post snapshots around package operations;
  rollback by restoring a snapshot from the boot menu or the rescue environment.
- **Security updates:** delivered by Freebuff OS, reversible. Users are never required
  to run package updates to stay secure.

## Desktop

- **Compositor and window manager:** KWin 6.3 (Wayland), from Debian.
- **Shell:** ours, in Qt 6.8 / QML - panel, launcher, dashboard, widgets, notifications,
  settings, lock and login screens. The shell is a session component on the compositor,
  never a full-screen application.
- **Session:** a systemd user session starting `kwin_wayland`, the shell, and the
  XDG desktop portals (`xdg-desktop-portal-kde`).

## Services

- **Audio:** PipeWire with WirePlumber; Bluetooth audio profiles through BlueZ.
- **Network:** NetworkManager and BlueZ, exposed through our control centre.
- **Power:** systemd-logind plus our own profiles; brightness through the kernel backlight class.
- **Display:** KWin's output management; only hardware-supported modes are shown.

## Users and isolation

- One main user (UID 1000) with administrative rights through polkit.
- Guest account created at login and destroyed at logout: temporary home, no sudo,
  no access to the main home, no saved Wi-Fi or VPN secrets, no Cloud, processes
  killed at session end.

## Applications

- **Image tier:** kernel, drivers, shell, settings, store front-end, file manager,
  terminal, Chromium - APT packages built and signed by us.
- **Store tier:** Flatpak only, curated subset of Flathub plus our own remote,
  permissions displayed, delta updates.
- **Manual tier:** `.flatpak` directly; `.deb` and AppImage through a gated advanced
  flow with a warning, a snapshot, and no rollback promise for the application.
- **APT:** available as an advanced capability, never in a guest session.

## Freebuff integration

- **Authentication:** local PAM login always; Freebuff OIDC session linked afterwards
  through a device-authorisation flow. Tokens in the system keyring, never passwords.
- **Theme sync:** signed token manifest, schema-validated, applied atomically with
  rollback and contrast checks. No code, CSS or arbitrary fetches.
- **Cloud files:** not promised; no verified file-sync API. Standard remotes
  (SMB, SFTP, WebDAV, Nextcloud) through gvfs instead.
- **Assistant:** deterministic, unprivileged, fixed tool set through a brokered
  service, explicit confirmation for sensitive actions, full audit log.

## Delivery

- **Installer:** Calamares 3.3 with our branding; btrfs subvolumes via `mount.conf`.
- **Live media:** hybrid BIOS/UEFI ISO built with live-build, target under 2.5 GB,
  no persistence by default.
- **Recovery:** bootable rescue entry with snapshot restore, fsck, bootloader repair,
  log export and factory reset.

## Deliberately excluded

COSMIC/Rust fork - wlroots compositor - restyled Plasma (Decision 2 forbids a renamed
theme) - Snap at launch - image-based A/B updates (`systemd-sysupdate` is experimental) -
language-model assistant in v1 (paid API credits).
