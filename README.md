# per-DE-dconf

Separate dconf user databases per desktop environment, so switching between
GNOME, KDE Plasma, Tessel, etc. on one account doesn't let one desktop
overwrite another's settings.

## The problem

Every desktop that uses GSettings/dconf (GNOME, and GTK apps and portals under
KDE and others) reads and writes the same `~/.config/dconf/user` database.
Logging into a second desktop can change shared keys (themes, fonts, keyboard
and input sources, extensions, scaling) and those changes are still there when
you go back to the first.

## How it works

`~/.config/dconf` becomes a symlink to `~/.config/dconf.<desktop>`, where
`<desktop>` is `$XDG_SESSION_DESKTOP` for the session you log into (e.g.
`gnome`, `plasma`). A systemd user service, `copy-dconf-user.service`, runs
`copy-dconf-user.sh` at every login, before `graphical-session-pre.target`
and `graphical-session.target`. The script:

1. stops a `dconf.service` left running from an earlier session (it caches
   the old db and would write it into the new one; D-Bus restarts it on
   first use),
2. creates `~/.config/dconf.<desktop>` if it doesn't exist (a desktop's first
   login starts from its defaults),
3. swaps the symlink atomically.

It refuses to touch `~/.config/dconf` if it is a real directory rather than a
symlink; `install.sh` handles that conversion once.

## Requirements

- systemd user session (`systemctl --user`) and a desktop that starts
  `graphical-session-pre.target` or `graphical-session.target`
- `XDG_SESSION_DESKTOP` set by the display manager (GDM, SDDM and others do)
- bash, GNU coreutils

## Install

From the desktop whose current settings you want to keep:

```sh
git clone https://github.com/calebadavis/per-DE-dconf.git
cd per-DE-dconf
./install.sh
```

Then log out and back in. This installs:

- `~/.local/bin/copy-dconf-user.sh` (change with `--bindir DIR`)
- `~/.config/systemd/user/copy-dconf-user.service`, enabled

and moves your existing `~/.config/dconf` to
`~/.config/dconf.$XDG_SESSION_DESKTOP`, leaving a symlink in its place. If you
run it outside a desktop session (e.g. over SSH), name the desktop the current
settings belong to with `--desktop NAME`, using the value
`XDG_SESSION_DESKTOP` has in that desktop (`echo $XDG_SESSION_DESKTOP`).

No root is needed. Running `install.sh` again is safe: an existing symlink is
left alone.

To start another desktop from a copy of your settings instead of its
defaults, copy the directory before that desktop's first login, e.g.
`cp -a ~/.config/dconf.gnome ~/.config/dconf.plasma`.

## Uninstall

From the desktop whose settings you want to keep:

```sh
./install.sh --uninstall
```

This disables and removes the service and script, and turns `~/.config/dconf`
back into a real directory holding the current desktop's db. The other
`~/.config/dconf.*` directories are listed and left in place.

## Notes

- Variants of one desktop that report the same `XDG_SESSION_DESKTOP` (e.g.
  GNOME on Wayland and on Xorg) share a db.
- Only the user db is split. System dconf databases (`/etc/dconf`) and
  settings stored elsewhere (`~/.config/*rc` for KDE, app config files) are
  not affected.
- Check what ran at login with
  `journalctl --user -b -u copy-dconf-user.service`.

## Credits

Written by Caleb Davis with Claude (Anthropic's AI assistant) via Claude Code.
