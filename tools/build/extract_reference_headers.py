#!/usr/bin/env python3
"""Recover the Xcode header maps from the historic LegacyGram 0.0.3 build.

The original app was compiled on macOS, where header lookup was
case-insensitive and Xcode's own header maps decided which of the duplicate
legacy/TL and legacy/TL/TL headers each translation unit saw. Both facts
matter for reproducing the build on Linux.

This script reads the .hmap files left by that build, rewrites the absolute
build-machine paths to source-relative paths, keeps entries that still exist
in the current tree, and writes reference_headers.json next to this script.

Run once; build.py only needs the generated JSON:

    VG_REFERENCE_SOURCES=/home/sqmrak/dev/Sources/Sources \
        python3 extract_reference_headers.py
"""

import json
import os
import struct
import sys
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
DEFAULT_REFERENCE = Path(os.environ.get(
    "VG_REFERENCE_SOURCES", str(SCRIPT_DIR.parents[3] / "Sources/Sources")))
# Every stored path starts with this build-machine prefix.
BUILD_MACHINE_PREFIX = "/Users/qwertyu1opz/Projects/LegacyGram_0.0.3/Sources/"

TARGET_MAPS = {
    "Telegraph": "Telegram.hmap",
    "LegacyComponents": "LegacyComponents.hmap",
    "MtProtoKit": "MtProtoKit.hmap",
    "libtgvoip": "libtgvoip.hmap",
    "LottieLibraryIOS": "Lottie.hmap",
    "SSignalKit": "SSignalKit.hmap",
    "LegacyDatabase": "LegacyDatabase.hmap",
}


def read_hmap(path):
    data = path.read_bytes()
    if data[:4] != b"pamh":
        raise ValueError("not a header map: " + str(path))
    _version, _reserved, _capacity, _count, bucket_count, _max = \
        struct.unpack_from("<HHIIII", data, 4)
    strings_start = 24 + bucket_count * 12

    def get_string(offset):
        if not offset:
            return ""
        end = data.index(b"\0", strings_start + offset)
        return data[strings_start + offset:end].decode("utf-8", errors="replace")

    mappings = {}
    for index in range(bucket_count):
        key_offset, prefix_offset, value_offset = struct.unpack_from(
            "<III", data, 24 + index * 12)
        if not key_offset:
            continue
        mappings[get_string(key_offset)] = get_string(prefix_offset) + \
            get_string(value_offset)
    return mappings


def main():
    reference = Path(os.environ.get(
        "VG_REFERENCE_SOURCES", str(DEFAULT_REFERENCE))).resolve()
    root = Path(os.environ.get(
        "VG_ROOT", str(SCRIPT_DIR.parents[2]))).resolve()
    result = {}
    for target, filename in TARGET_MAPS.items():
        candidates = list(reference.rglob(filename))
        if not candidates:
            print("warning: %s not found under %s" % (filename, reference),
                  file=sys.stderr)
            continue
        mappings = read_hmap(sorted(candidates)[0])
        kept = {}
        for key, path in mappings.items():
            if not path.startswith(BUILD_MACHINE_PREFIX):
                continue
            relative = path[len(BUILD_MACHINE_PREFIX):]
            if (root / relative).is_file():
                kept[key] = relative
        result[target] = kept
        print("%s: %d entries (%d kept)" % (target, len(mappings), len(kept)))
    output = SCRIPT_DIR / "reference_headers.json"
    output.write_text(json.dumps(result, indent=0, sort_keys=True) + "\n")
    print("wrote %s" % output)


if __name__ == "__main__":
    main()
