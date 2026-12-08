#!/bin/bash
# Point ~/.config/dconf at ~/.config/dconf.$XDG_SESSION_DESKTOP at login.
# Run at login by copy-dconf-user.service (installed by install.sh as
# ~/.local/bin/copy-dconf-user.sh by default), before the desktop's own
# services start, so the desktop only ever sees its own db.
set -euo pipefail

desk="${XDG_SESSION_DESKTOP:-}"
if [ -z "$desk" ]; then
  echo "XDG_SESSION_DESKTOP unset; leaving ~/.config/dconf alone"
  exit 0
fi

target="$HOME/.config/dconf.$desk"
link="$HOME/.config/dconf"

if [ -e "$link" ] && [ ! -L "$link" ]; then
  echo "ERROR: $link is a real directory/file, not a symlink; not touching it" >&2
  exit 1
fi

# A dconf-service left over from an earlier session (user manager still alive)
# caches the old db and would write its keys into the new target: stop it.
# It is D-Bus activated again on first use.
if systemctl --user -q is-active dconf.service; then
  echo "stopping running dconf.service"
  systemctl --user stop dconf.service
fi

mkdir -p -m 700 "$target"   # private, like the dir dconf creates itself

# Atomic swap: new symlink under a temp name, then rename over the old one.
tmp="$(mktemp -u "$HOME/.config/.dconf.XXXXXX")"
ln -s "$target" "$tmp"
mv -T "$tmp" "$link"

echo "dconf now points to $target"
