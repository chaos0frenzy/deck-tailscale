#!/usr/bin/env bash
# One-command SteamOS setup (Justin's fork of tailscale-dev/deck-tailscale)
# Works on Steam Deck (x86_64) and Steam Frame (ARM64): the installer
# in this fork auto-detects the CPU architecture, and this script uses
# whatever user runs it instead of assuming the name 'deck'.
#
# Run on the Deck in Desktop Mode > Konsole:
#   bash <(curl -fsSL https://raw.githubusercontent.com/chaos0frenzy/deck-tailscale/main/setup.sh)
#
# What it does, in order:
#   1. Sets a password for the current user if none is set (SteamOS ships
#      without one; sudo and SSH both need it). Interactive prompt.
#   2. Enables the standard SSH server (sshd) now and on boot.
#   3. Clones (or updates) this fork to ~/deck-tailscale.
#   4. Runs the upstream deck-tailscale installer as root, which installs
#      Tailscale in a way that survives SteamOS updates.
#   5. Brings the Deck onto the tailnet (`tailscale up --qr`), showing a QR
#      code to scan and sign in with. Interactive.
#   6. Prints the Deck's Tailscale IPv4 address at the end.
#
# Safe to re-run: every step is idempotent.

set -euo pipefail

REPO_URL="https://github.com/chaos0frenzy/deck-tailscale.git"
DIR="$HOME/deck-tailscale"

echo "==> SteamOS one-command setup"

# 1. Password for the deck user, if unset.
if passwd -S "$USER" 2>/dev/null | grep -qE "^$USER NP "; then
  echo "==> No password set for '$USER' yet - choose one now."
  echo "    (You'll need it for sudo and for SSH logins. Typing is hidden.)"
  passwd
fi

# Cache sudo credentials once, up front.
sudo -v

# 2. SSH server on.
echo "==> Enabling sshd"
sudo systemctl enable --now sshd

# 3. This fork, cloned or updated.
if [ -d "$DIR/.git" ]; then
  echo "==> Updating existing clone in $DIR"
  git -C "$DIR" pull --ff-only
else
  echo "==> Cloning $REPO_URL"
  git clone "$REPO_URL" "$DIR"
fi

# 4. Upstream Tailscale installer, as root, exactly as its README prescribes.
echo "==> Installing Tailscale (upstream deck-tailscale script)"
sudo -i bash -c "cd $HOME/deck-tailscale && bash tailscale.sh"

# Put tailscale on PATH for this shell.
# shellcheck disable=SC1091
source /etc/profile.d/tailscale.sh

# 5. Join the tailnet. QR code + sign-in happen here.
#    Run via sudo with the full path: on a fresh install the deck user is
#    not yet the tailscale operator, so a plain `tailscale up` fails with
#    "Access denied: checkprefs access denied". sudo's PATH also lacks
#    /opt/tailscale, hence the absolute path.
echo "==> Joining your Tailscale network - scan the QR code and sign in"
sudo /opt/tailscale/tailscale up --qr --operator="$USER" --ssh

# 6. Report the address Valor needs.
echo
echo "==> Done. This device's Tailscale IPv4 address is:"
tailscale ip -4
echo "Send that address to Valor - that's how she reaches this device."
