# TASCAM US-2x2 / US-4x4 Settings Panel Crash Fix (macOS)

Fixes an immediate crash-on-launch of the TASCAM US-2x2/US-4x4 Settings Panel on modern macOS (tested on macOS 14.3.1 Sonoma, Apple Silicon via Rosetta 2).

This is a community fix and is **not affiliated with TEAC Corporation**. Use at your own risk.

## The problem

The Settings Panel crashes instantly on launch with `EXC_BAD_ACCESS (SIGSEGV)` in a background `QThread`. The crash report shows the app dying inside Qt's SSL setup:

```
QSslCertificate::fromData(QByteArray const&, QSsl::EncodingFormat)
QSslConfiguration::QSslConfiguration()
QNetworkAccessManager::createRequest(...)
QNetworkAccessManager::get(QNetworkRequest const&)
UpdateInformation::downloadInformation()
```

The app is built on Qt 5.4.1 (~2015). On launch it tries to check for updates over HTTPS, which requires OpenSSL. Qt doesn't bundle OpenSSL — it `dlopen`s whatever OpenSSL library it finds on the system at runtime. This build specifically needs the **legacy pre-1.1 OpenSSL API** (`SSLeay`, `SSLv3_client_method`, `CRYPTO_num_locks`, manual locking callbacks, etc.), which was removed from OpenSSL over five years ago.

On a modern Mac there is no compatible library available:
- Apple removed real OpenSSL from the system SDK starting with macOS 10.11 (only a non-functional deprecated stub remains).
- Homebrew's `openssl@3` (or `openssl@1.1`) don't expose the old 1.0.x symbols.

When Qt can't resolve these symbols, instead of failing gracefully it calls through the unresolved (null) function pointers anyway — which is the actual segfault (or `Bus error: 10`, same root cause).

Removing Qt's network bearer plugins (`Contents/PlugIns/bearer`) — a fix that works for some other TASCAM Qt-based utilities — does **not** prevent this crash on the US-2x2/US-4x4 build, since the update check still runs and still reaches the broken SSL code path.

## The fix

Install a genuine, working OpenSSL 1.0.2 build and make it discoverable via `dlopen`. The [rbenv/homebrew-tap](https://github.com/rbenv/homebrew-tap) still maintains a working `openssl@1.0` formula with Apple Silicon/Rosetta support.

```bash
./fix_tascam.sh
```

This script will:
1. Check for Homebrew (installed under Rosetta/x86_64, matching this Intel-only app).
2. Install `rbenv/tap/openssl@1.0` if it isn't already present.
3. Symlink `libssl.1.0.0.dylib` / `libcrypto.1.0.0.dylib` into `/usr/local/lib` so Qt's `dlopen` can find them (the formula is keg-only and won't be linked automatically).
4. Launch the Settings Panel directly from Terminal so you can confirm it opens without the `qt.network.ssl: cannot resolve ...` warnings or a crash.

## Manual steps

If you'd rather run it by hand:

```bash
arch -x86_64 /usr/local/bin/brew install rbenv/tap/openssl@1.0

ln -sf /usr/local/opt/openssl@1.0/lib/libssl.1.0.0.dylib   /usr/local/lib/libssl.1.0.0.dylib
ln -sf /usr/local/opt/openssl@1.0/lib/libcrypto.1.0.0.dylib /usr/local/lib/libcrypto.1.0.0.dylib

/Applications/US-2x2_US-4x4_SettingsPanel.app/Contents/MacOS/US-2x2_US-4x4_SettingsPanel
```

## Requirements

- macOS with Homebrew installed (an x86_64/Rosetta install at `/usr/local`, since the Settings Panel is an Intel-only app)
- `xcode-select --install` (for standard build/link tooling, if Homebrew needs it)

## Notes

- OpenSSL 1.0.2 has been unsupported since 2020. These libraries are symlinked into `/usr/local/lib` purely so this one legacy app can find them via `dlopen`; they are not linked against anything else on your system.
- Write-up with full crash-report analysis: [wyhinton.github.io post](https://wyhinton.github.io/2026/07/03/Tascam-US2x2-US4x4-SettingsPanel-Crash-Fix/)

## License

MIT — see [LICENSE](LICENSE).
