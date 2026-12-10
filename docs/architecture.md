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
- **Shell:** ours, in Qt 6.8 / QML — panel, launcher, dashboard, widgets, notifications,
  settings, lock and login screens. The shell is a session component on the compositor,
  never a full-screen application. v0.1 ships the first slice only: a QML surface
  hosted by PyQt6 with a top panel (product name, clock, date, Apps), a welcome card
  and a launcher with Terminal and About (Decision 54). The rest does not exist.
  The shell runs on Xwayland, so KWin gives it no title bar (Decision 55).
- **Session (target):** a systemd user session starting `kwin_wayland`, the shell,
  and the XDG desktop portals (`xdg-desktop-portal-kde`). v0.1 uses a POSIX `sh`
  script, `freebuff-session`, instead: it starts KWin, waits for the shell's ready
  file and starts `foot`. The image contains no portal package yet.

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

Decision 32 is Option C: the store, compatible files, APT and Flatpak. The project
owner chose it on 9 December 2026. Options A and B cannot install firmware,
drivers, repair tools or command-line packages, and the Debian base already uses
APT.

Three tiers:

- **Image tier:** kernel, drivers, shell, settings, store front-end, file manager,
  terminal, Chromium — APT packages built and signed by us.
- **Store tier:** Flatpak only, curated subset of Flathub plus our own remote,
  permissions displayed, delta updates.
- **Manual tier:** `.flatpak` directly; `.deb` and AppImage through a gated advanced
  flow with a warning, a snapshot, and no rollback promise for the application.
- **APT:** available as an advanced capability, never in a guest session.

No other package format is included at launch. Snap is excluded.

Five rules for the build keep the tiers from contradicting each other:

1. **One owner per package.** The image owns the base system and the core
   applications. Freebuff OS updates them; a user install must never replace an
   image-owned package with a different version, and the gated flow must refuse an
   install that would.
2. **The store is the default path.** Graphical applications come from the curated
   Flatpak remote. Each application must show its permissions before install.
3. **APT is advanced and explicit.** It stays available for packages that need
   system integration. It must run behind a warning and take a snapshot first. No
   third-party repository is added without the user's explicit consent. Image
   packages are never `dist-upgrade`d (Decision 38).
4. **Manual files are gated, not blocked.** A `.deb` or AppImage install must warn,
   take a snapshot, and does not promise later updates or rollback of that
   application. A `.flatpak` file installs without the gate.
5. **Guests install nothing.** No tier may be reached from the guest session.
   Security updates arrive through the Freebuff OS update path, not from a user
   install.

Status: the image tier is the only one in v0.1, and the boot test exercises it
(run #29). APT is present because Debian ships it. The store, Flatpak, our own
packages and the gated manual flow do not exist yet, so the store and manual
tiers are untested.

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

COSMIC/Rust fork · wlroots compositor · restyled Plasma (Decision 2 forbids a renamed
theme) · Snap at launch · image-based A/B updates (`systemd-sysupdate` is experimental) ·
language-model assistant in v1 (paid API credits).
