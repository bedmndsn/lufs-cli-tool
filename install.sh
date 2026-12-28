#!/usr/bin/env bash
#
# install.sh — install the LUFS CLI Tool without Homebrew.
#
# Downloads the prebuilt tarball matching this platform from the latest GitHub
# Release, verifies its SHA-256, and installs the `lufs` binary into an install
# directory (default: ~/.local/bin). It then adds that directory to PATH in the
# correct profile for the user's login shell ($SHELL), so `lufs <file>` works
# in every new terminal window. A piped installer cannot change the PATH of
# the window that launched it, so it finishes by printing the one command
# (source the profile, or open a new window) that makes `lufs` available in
# the current window too. No sudo is ever required.
#
# Environment overrides (used for local testing; the committed defaults are the
# public release URL and ~/.local/bin):
#   LUFS_RELEASE_BASE  base URL of the download directory
#   LUFS_INSTALL_DIR   directory to install into
#   LUFS_SKIP_PROFILE  set to 1 to skip editing the shell profile
#
set -euo pipefail

REPO="bedmndsn/lufs-cli-tool"
LUFS_RELEASE_BASE="${LUFS_RELEASE_BASE:-https://github.com/${REPO}/releases/latest/download}"
INSTALL_DIR="${LUFS_INSTALL_DIR:-$HOME/.local/bin}"

OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
case "$OS" in
  # uname -s returns "Darwin" on macOS; the release workflow names its
  # artifacts with the conventional "macos" prefix (lufs-macos-<arch>.tar.gz).
  darwin) OS="macos" ;;
esac
ARCH="$(uname -m)"
case "$ARCH" in
  arm64|aarch64) ARCH="arm64" ;;
  x86_64|amd64)  ARCH="x86_64" ;;
  *) echo "ERROR: unsupported architecture: $ARCH" >&2; exit 1 ;;
esac
TARBALL="lufs-${OS}-${ARCH}.tar.gz"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cd "$TMP"

echo "==> Downloading ${TARBALL} from ${LUFS_RELEASE_BASE}"
if command -v curl >/dev/null 2>&1; then
  curl -fsSL -o "$TARBALL"            "${LUFS_RELEASE_BASE}/${TARBALL}"
  curl -fsSL -o "${TARBALL}.sha256"  "${LUFS_RELEASE_BASE}/${TARBALL}.sha256"
elif command -v wget >/dev/null 2>&1; then
  wget -O "$TARBALL"            "${LUFS_RELEASE_BASE}/${TARBALL}"
  wget -O "${TARBALL}.sha256"  "${LUFS_RELEASE_BASE}/${TARBALL}.sha256"
else
  echo "ERROR: need curl or wget to download" >&2
  exit 1
fi

echo "==> Verifying SHA-256"
EXPECTED="$(awk '{print $1}' "${TARBALL}.sha256")"
if command -v shasum >/dev/null 2>&1; then
  ACTUAL="$(shasum -a 256 "$TARBALL" | awk '{print $1}')"
else
  ACTUAL="$(sha256sum "$TARBALL" | awk '{print $1}')"
fi
if [ "$EXPECTED" != "$ACTUAL" ]; then
  echo "ERROR: checksum mismatch for ${TARBALL}" >&2
  echo "  expected: ${EXPECTED}" >&2
  echo "  actual:   ${ACTUAL}" >&2
  exit 1
fi
echo "==> Checksum OK"

echo "==> Extracting and installing into ${INSTALL_DIR}"
mkdir -p "$INSTALL_DIR"
tar -xzf "$TARBALL" -C "$TMP"
if [ ! -f "$TMP/lufs" ]; then
  echo "ERROR: archive did not contain an executable 'lufs' binary" >&2
  exit 1
fi
install -m 0755 "$TMP/lufs" "$INSTALL_DIR/lufs"
echo "==> Installed lufs to ${INSTALL_DIR}/lufs"

# Make `lufs` runnable by name. Add the install dir to PATH in the profile
# the user's login shell actually reads. $SHELL is that shell even though this
# script itself runs under bash (curl | bash). On macOS, Terminal opens a
# login shell, so bash reads ~/.bash_profile, not ~/.bashrc.
PROFILE=""
PROFILE_LINE=""
SOURCE_HINT=""
case "$(basename "${SHELL:-}")" in
  zsh)
    PROFILE="$HOME/.zshrc"
    PROFILE_LINE="export PATH=\"${INSTALL_DIR}:\$PATH\""
    SOURCE_HINT="source ~/.zshrc"
    ;;
  bash)
    if [ "$OS" = "macos" ]; then
      PROFILE="$HOME/.bash_profile"
      SOURCE_HINT="source ~/.bash_profile"
    else
      PROFILE="$HOME/.bashrc"
      SOURCE_HINT="source ~/.bashrc"
    fi
    PROFILE_LINE="export PATH=\"${INSTALL_DIR}:\$PATH\""
    ;;
  fish)
    PROFILE="$HOME/.config/fish/config.fish"
    PROFILE_LINE="fish_add_path \"${INSTALL_DIR}\""
    SOURCE_HINT="source ~/.config/fish/config.fish"
    ;;
esac

ON_PATH=0
case ":$PATH:" in
  *":$INSTALL_DIR:"*) ON_PATH=1 ;;
esac

if [ "${LUFS_SKIP_PROFILE:-0}" = "1" ]; then
  echo "==> Skipping shell profile setup (LUFS_SKIP_PROFILE=1)"
elif [ -n "$PROFILE" ]; then
  mkdir -p "$(dirname "$PROFILE")"
  touch "$PROFILE"
  if grep -Fq "$INSTALL_DIR" "$PROFILE" || { [ "$INSTALL_DIR" = "$HOME/.local/bin" ] && grep -Fq '.local/bin' "$PROFILE"; }; then
    echo "==> ${INSTALL_DIR} is already in ${PROFILE}"
  else
    printf '\n# Added by the LUFS CLI Tool installer\n%s\n' "$PROFILE_LINE" >> "$PROFILE"
    echo "==> Added ${INSTALL_DIR} to PATH in ${PROFILE}"
  fi
else
  echo ""
  echo "NOTE: could not detect your shell from \$SHELL, so no profile was edited."
  echo "Add ${INSTALL_DIR} to your PATH, e.g.:"
  echo "  export PATH=\"${INSTALL_DIR}:\$PATH\""
fi

echo ""
if [ "$ON_PATH" = "1" ]; then
  echo "Done. Analyze a file with:"
else
  echo "Done. This window does not have the new PATH yet, so run this once"
  echo "(or just open a new Terminal window):"
  echo ""
  if [ -n "$SOURCE_HINT" ]; then
    echo "  ${SOURCE_HINT}"
  else
    echo "  export PATH=\"${INSTALL_DIR}:\$PATH\""
  fi
  echo ""
  echo "Then analyze a file with:"
fi
echo ""
echo "  lufs ~/path/to/file.wav"
echo ""
echo "Tip: type 'lufs ' (with a space), drag an audio file into the"
echo "Terminal window, and press Enter."
