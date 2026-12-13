# VoidGram

VoidGram is an unofficial Telegram client for jailbroken iOS 6 devices, built
for armv7. It is a fork of [LegacyGram](https://github.com/qwertyu1opz/LegacyGram)
0.0.5, which is a fork of [Twelve / Twelvium](https://github.com/theanazerka/twelve-project),
based on the official Telegram for iOS source code.

This tree reconstructs the source of the distributed `voidgram623` build. The
app bundle is named `Telegram`, the product name is `VoidGram`, the bundle
identifier is `com.example.VoidGram`, the version is `0.0.1` and the build
number is `623`.

## Features

- Telegram chats, groups, channels, secret chats, media, stickers, voice
  messages and calls on iOS 6 and later
- classic iOS 6 interface style and the modern appearance inherited from Twelve
- FuckDPI: a WARP/WireGuard tunnel for networks that filter Telegram, with the
  privileged `FuckDPID` helper
- ShitDownloader: installs `.ipa` and `.deb` files received in a chat, with the
  privileged `PkgInstallD` helper
- poll and forum-topic code and the VoidGram theme module are part of the
  source; see `docs/RECOVERY.md` for how much of it the shipped build wires up

## Requirements

- armv7 device on iOS 6.0 or later
- your own Telegram API id and hash in `config.h` for a working login
- for the Xcode build: Xcode 5.1, the iOS 6.1 SDK and a signing identity
- for the Linux build: clang/theos with the iOS 6.1 SDK, `ldid`, `python3`

## Layout

- `Telegraph/` - application target: controllers, actors, view models, settings
- `legacy/` and `LegacyDatabase/` - MTProto transport, TL schema and the SQLite
  database layer
- `Modules/NekroEngine/` - FuckDPI client, WARP profiles and the `FuckDPID`
  helper sources
- `Modules/ShitDownloader/` - package installer UI and the `PkgInstallD` helper
- `submodules/`, `thirdparty/` - vendored dependencies and codecs
- `tools/build/` - Linux build system used to produce the verified artifacts

## Build on Linux

The checked-in build system compiles the app and the helper tools with the
legacy clang toolchain and packages an unsigned IPA and a DEB:

```sh
make            # libraries, app, helpers, IPA and DEB
make ipa
make libs
make clean
```

Outputs land in `build/`:

```
build/VoidGram-armv7.ipa
build/com.example.voidgram_0.0.1-623_iphoneos-arm.deb
build/build/Telegram
```

Environment overrides: `THEOS`, `VG_SDK` (path to `iPhoneOS6.1.sdk`), `VG_OUT`,
`JOBS`. `VG_SDK` defaults to the SDK inside `$THEOS`.

## Build with Xcode

1. Copy `config.h.example` to `config.h` and fill in your own Telegram API
   credentials.
2. Open `Telegram.xcworkspace` and select the `Telegraph` scheme.
3. Replace the placeholder bundle identifiers and set your signing team.
4. Build. The `FuckDPID` and `PkgInstallD` helpers are compiled by run-script
   phases of the `Telegraph` target; `ldid` on `PATH` is preferred for signing
   them.
5. Theos is not involved in the Xcode build.

The checked-in identifiers are placeholders. The helpers have to be installed to
`/usr/libexec` as setuid root to work; the DEB's `postinst` does that.

## Differences from the shipped build

The distributed IPA was built with the iOS 7.1 SDK; this tree builds with the
iOS 6.1 SDK and additionally includes the reconstructed source files in the
Xcode project. `docs/RECOVERY.md` lists the remaining differences and what was
verified.

## Credits

- Telegram - original Telegram for iOS source code
- Twelve / Twelvium by theanazerka - legacy iOS compatibility and appearance
- LegacyGram by FSRG_TEAM - the fork this build is based on
- everyone who tested legacy clients and reported fixes

## License

GNU General Public License, version 2 or later. See `LICENSE` and `NOTICE`.

reversed by sqmrak :P
