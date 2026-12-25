#!/usr/bin/env bash
#
# install.sh — install the LUFS CLI Tool without Homebrew.
#
# Downloads the prebuilt tarball matching this platform from the latest GitHub
# Release, verifies its SHA-256, and installs the `lufs` binary into an install
# directory (default: ~/.local/bin), printing a PATH hint when that directory is
# not already on PATH.
#
# Environment overrides (used for local testing; the committed defaults are the
# public release URL and ~/.local/bin):
#   LUFS_RELEASE_BASE  base URL of the download directory
#   LUFS_INSTALL_DIR   directory to install into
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

# PATH hint: only when the install dir is not already on PATH.
case ":$PATH:" in
  *":$INSTALL_DIR:"*) : ;;
  *)
    echo ""
    echo "NOTE: ${INSTALL_DIR} is not on your PATH. To run the 'lufs' command, add it to your shell profile, e.g.:"
    echo "  echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.zshrc   # zsh"
    echo "  echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.bashrc  # bash"
    ;;
esac
