# Reconstructed source notes

This tree is a source reconstruction of the shipped `voidgram623` build
(bundle `com.example.VoidGram`, display name `VoidGram`, version `0.0.1`,
build `623`, armv7, minimum iOS 6.0, built with Xcode 5.1 and the iOS 7.1 SDK).

## Provenance

- Base: LegacyGram 0.0.5 by FSRG_TEAM, a fork of Twelve / Twelvium, which is
  based on the official Telegram for iOS source. The base project and its
  October 2026 state were recovered from the project's source snapshot.
- The VoidGram-only additions are not present in the base project: the VG theme
  classes, the poll module, the forum-topic module, the five TLCodex parsers and
  the in-place integration edits were reconstructed by decompiling the shipped
  executable and comparing it with a rebuild of the unmodified base.
- Rebranding and resources come from the shipped IPA: `Info.plist` metadata,
  launch images, localized strings and the flat app icon set.

## Build

`make` builds with the legacy Linux toolchain (see `README.md`). The Xcode
project contains the same source files and builds with Xcode 5.1 and the iOS 6.1
SDK, which is what the base project documents.

## What was verified

- The rebuilt app bundle contains the same 1,571 files as the shipped bundle.
- The executable is a Mach-O armv7 PIE with minimum iOS 6.0 and no undefined
  symbols; the packaged `Info.plist` carries the shipped identity.
- All reconstructed Objective-C classes are present, and their selectors,
  method type encodings, ivars and property attributes were compared with the
  shipped binary's metadata.
- The build was not run on a device or simulator; runtime behavior of the app,
  the poll/forum UI and the privileged helpers is unverified.

## Known differences

- The shipped build used the iOS 7.1 SDK, this tree the 6.1 SDK. Code behind
  `__IPHONE_OS_VERSION_MAX_ALLOWED` therefore compiles differently
  (`NSURLSession` compatibility classes, remote command center, key commands,
  some TLCodex parsers).
- The shipped build contains later LegacyGram commits than the recovered 0.0.5
  source snapshot; where the two differ in code unrelated to the VoidGram
  additions, this tree keeps the 0.0.5 implementation.
- The VG theme module is present exactly as in the shipped binary, including the
  fact that it is almost entirely unwired there: the base only gained a
  `TGAppDelegate theme` accessor and `_theme` is never assigned. No wiring was
  invented.
- The shipped binary never registers the poll TLCodex parsers (their classes are
  dead code), so the poll UI path stays inert there; the reconstruction
  preserves that.
- `TGChannelConversationCompanion` keeps a number of pinned-message and activity
  helpers that the shipped binary no longer has; they are harmless and were
  kept to avoid changing base behavior.
- The IPA produced on Linux is larger than the shipped one because the Xcode
  pngcrush optimization is not reproduced; resource file names and decoded
  pixels match.
