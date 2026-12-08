#!/bin/bash
# Point ~/.config/dconf at ~/.config/dconf.$XDG_SESSION_DESKTOP at login.
# Source copy: ~/claude/yoda-retire/deep/copy-dconf-user.sh (installed as ~/bin/copy-dconf-user.sh).
# Run by copy-dconf-user.service, Before=graphical-session-pre.target.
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

mkdir -p "$target"

# Atomic swap: new symlink under a temp name, then rename over the old one.
tmp="$(mktemp -u "$HOME/.config/.dconf.XXXXXX")"
ln -s "$target" "$tmp"
mv -T "$tmp" "$link"

echo "dconf now points to $target"
