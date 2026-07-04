#!/bin/bash
#
# TASCAM US-2x2 / US-4x4 Settings Panel Crash Fix
#
# Fixes an immediate crash-on-launch caused by the Settings Panel (Qt 5.4.1)
# needing legacy pre-1.1 OpenSSL symbols that no longer exist anywhere on
# modern macOS. See README.md for the full explanation.
#
set -e

APP_PATH="/Applications/US-2x2_US-4x4_SettingsPanel.app"
APP_BIN="$APP_PATH/Contents/MacOS/US-2x2_US-4x4_SettingsPanel"
BREW="/usr/local/bin/brew"

echo "TASCAM US-2x2/US-4x4 Settings Panel Fix"
echo "========================================"
echo

# 1. Sanity checks
echo "[1/5] Checking prerequisites..."

if [ ! -d "$APP_PATH" ]; then
    echo "  ERROR: Could not find $APP_PATH"
    echo "  Is the TASCAM Settings Panel installed?"
    exit 1
fi
echo "  Found app at: $APP_PATH"

if [ ! -x "$BREW" ]; then
    echo "  ERROR: Could not find Homebrew at $BREW"
    echo "  This fix expects an Intel (x86_64) Homebrew install at /usr/local,"
    echo "  matching the Intel-only Settings Panel running under Rosetta."
    echo "  Install one with:"
    echo '    arch -x86_64 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
    exit 1
fi
echo "  Found Homebrew at: $BREW"
echo

# 2. Install legacy OpenSSL 1.0.2 if needed
echo "[2/5] Checking for legacy OpenSSL 1.0.2 (rbenv/tap/openssl@1.0)..."

if arch -x86_64 "$BREW" list rbenv/tap/openssl@1.0 &>/dev/null; then
    echo "  Already installed, skipping."
else
    echo "  Not found. Installing rbenv/tap/openssl@1.0 (this may take a few minutes)..."
    arch -x86_64 "$BREW" install rbenv/tap/openssl@1.0
    echo "  Install complete."
fi
echo

# 3. Locate the installed dylibs
echo "[3/5] Locating installed OpenSSL 1.0 libraries..."

OPENSSL_PREFIX="$(arch -x86_64 "$BREW" --prefix rbenv/tap/openssl@1.0 2>/dev/null || true)"
if [ -z "$OPENSSL_PREFIX" ] || [ ! -d "$OPENSSL_PREFIX/lib" ]; then
    echo "  ERROR: Could not locate the openssl@1.0 install prefix."
    echo "  Try running: arch -x86_64 $BREW --prefix rbenv/tap/openssl@1.0"
    exit 1
fi
echo "  Found at: $OPENSSL_PREFIX"

LIBSSL_SRC="$OPENSSL_PREFIX/lib/libssl.1.0.0.dylib"
LIBCRYPTO_SRC="$OPENSSL_PREFIX/lib/libcrypto.1.0.0.dylib"

if [ ! -f "$LIBSSL_SRC" ] || [ ! -f "$LIBCRYPTO_SRC" ]; then
    echo "  ERROR: Expected dylibs not found:"
    echo "    $LIBSSL_SRC"
    echo "    $LIBCRYPTO_SRC"
    exit 1
fi
echo "  libssl.1.0.0.dylib and libcrypto.1.0.0.dylib present."
echo

# 4. Symlink into /usr/local/lib so Qt's dlopen can find them
echo "[4/5] Symlinking into /usr/local/lib (openssl@1.0 is keg-only, so this"
echo "      won't happen automatically)..."

ln -sf "$LIBSSL_SRC" /usr/local/lib/libssl.1.0.0.dylib
ln -sf "$LIBCRYPTO_SRC" /usr/local/lib/libcrypto.1.0.0.dylib

echo "  Linked:"
echo "    /usr/local/lib/libssl.1.0.0.dylib   -> $LIBSSL_SRC"
echo "    /usr/local/lib/libcrypto.1.0.0.dylib -> $LIBCRYPTO_SRC"
echo

# 5. Launch and verify
echo "[5/5] Launching the Settings Panel from Terminal to verify the fix..."
echo "      (Watch for 'cannot resolve' warnings below — there should be none.)"
echo "      Press Ctrl+C once you've confirmed the panel opened and stayed open."
echo

"$APP_BIN" || {
    echo
    echo "  The app exited/crashed. Please open a GitHub issue with the output above."
    exit 1
}

echo
echo "Done. If the Settings Panel window opened and stayed open, the fix worked."
echo "You can now launch it normally from Finder/Launchpad going forward."
