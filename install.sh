#!/bin/bash
# Install (or remove) the per-desktop dconf user db swap for the current user.
#
# Installs:
#   $BINDIR/copy-dconf-user.sh                          (default BINDIR: ~/.local/bin)
#   ~/.config/systemd/user/copy-dconf-user.service      (enabled)
# and, if ~/.config/dconf is still a real directory, moves it to
# ~/.config/dconf.<desktop> (the desktop you are logged into now, or --desktop)
# and replaces it with a symlink. Other desktops start with an empty db
# (their defaults) at their first login.
#
# Usage: ./install.sh [--desktop NAME] [--bindir DIR]
#        ./install.sh --uninstall [--bindir DIR]
#
# No root needed. Log out and back in afterwards.
set -euo pipefail

unit=copy-dconf-user.service
script=copy-dconf-user.sh
srcdir="$(dirname "$(readlink -f "$0")")/src"
unitdir="$HOME/.config/systemd/user"
link="$HOME/.config/dconf"

bindir="$HOME/.local/bin"
desk="${XDG_SESSION_DESKTOP:-}"
mode=install

usage() { sed -n 's/^# \{0,1\}//; 2,/^set -/p' "$0" | sed '$d'; exit "${1:-0}"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --desktop)   desk="${2:?--desktop needs a name}"; shift 2 ;;
    --bindir)    bindir="${2:?--bindir needs a directory}"; shift 2 ;;
    --uninstall) mode=uninstall; shift ;;
    -h|--help)   usage 0 ;;
    *)           echo "unknown argument: $1" >&2; usage 1 >&2 ;;
  esac
done

bindir="$(realpath -m "$bindir")"

# A running dconf-service holds the db in memory: stop it before moving the
# directory. It is D-Bus activated again on first use.
stop_dconf() {
  if systemctl --user -q is-active dconf.service; then
    echo "stopping dconf.service"
    systemctl --user stop dconf.service
  fi
}

do_install() {
  [ -r "$srcdir/$script" ] && [ -r "$srcdir/$unit" ] \
    || { echo "ERROR: $srcdir/{$script,$unit} not found" >&2; exit 1; }

  # Check the migration can work before installing anything.
  if [ -d "$link" ] && [ ! -L "$link" ]; then
    if [ -z "$desk" ]; then
      echo "ERROR: $link must be moved to $link.<desktop>, but XDG_SESSION_DESKTOP" \
           "is unset. Run this from your desktop session, or pass --desktop NAME" \
           "(the value XDG_SESSION_DESKTOP has there, e.g. gnome, plasma)." >&2
      exit 1
    fi
    if [ -e "$link.$desk" ]; then
      echo "ERROR: both $link and $link.$desk exist; merge or remove one first" >&2
      exit 1
    fi
  elif [ -e "$link" ] && [ ! -L "$link" ]; then
    echo "ERROR: $link exists but is not a directory or symlink" >&2
    exit 1
  fi

  install -D -m 0755 "$srcdir/$script" "$bindir/$script"
  echo "installed $bindir/$script"

  # Point ExecStart at the chosen bindir (%h form when under $HOME).
  case "$bindir/" in
    "$HOME"/*) exec_path="%h${bindir#"$HOME"}/$script" ;;
    *)         exec_path="$bindir/$script" ;;
  esac
  mkdir -p "$unitdir"
  sed "s|^ExecStart=.*|ExecStart=$exec_path|" "$srcdir/$unit" > "$unitdir/$unit"
  chmod 0644 "$unitdir/$unit"
  echo "installed $unitdir/$unit (ExecStart=$exec_path)"

  if [ -d "$link" ] && [ ! -L "$link" ]; then
    stop_dconf
    mv -T "$link" "$link.$desk"
    ln -s "$link.$desk" "$link"
    echo "moved $link to $link.$desk and linked it back"
  elif [ -L "$link" ]; then
    echo "$link is already a symlink ($(readlink "$link")); left as is"
  else
    echo "$link does not exist yet; it is created at the next login"
  fi

  systemctl --user daemon-reload
  systemctl --user enable "$unit"
  echo "done: log out and back in (each desktop gets its own db from its first login)"
}

do_uninstall() {
  if [ -e "$unitdir/$unit" ]; then
    systemctl --user disable "$unit" || true
    rm -f "$unitdir/$unit"
    systemctl --user daemon-reload
    echo "removed $unitdir/$unit"
  fi
  if [ -e "$bindir/$script" ]; then
    rm -f "$bindir/$script"
    echo "removed $bindir/$script"
  fi

  # Turn the symlink back into a real directory: keep the db it points at now.
  if [ -L "$link" ]; then
    target="$(readlink -f "$link")"
    if [ -d "$target" ]; then
      stop_dconf
      rm "$link"
      mv -T "$target" "$link"
      echo "moved $target back to $link"
    else
      rm "$link"
      echo "removed dangling symlink $link"
    fi
  fi

  shopt -s nullglob
  left=("$link".*)
  if [ ${#left[@]} -gt 0 ]; then
    echo "other desktops' dbs left in place (remove them if unwanted): ${left[*]}"
  fi
}

"do_$mode"
