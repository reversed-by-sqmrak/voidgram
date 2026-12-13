#!/usr/bin/env python3
"""Build the Twelve/VoidGram iOS 6 application on Linux for armv7.

The script compiles the static library targets declared in the Xcode projects,
builds the missing TgVoipWebrtcIOS6 core archive, compiles the Telegraph
application target, links it with the Theos clang toolchain, and packages a
signed Telegram.app plus an IPA.

Only build inputs are read from the source tree. Every generated file goes to
--out (default: build/). The source tree is never modified.

Environment overrides:
  VG_ROOT   source tree (default: two directories above this script)
  VG_OUT    output directory (default: VG_ROOT/build)
  VG_SDK    iOS 6.1 SDK path (default: $THEOS/sdks/iPhoneOS6.1.sdk)
  THEOS     Theos root (default: /home/sqmrak/dev/tools/theos)
"""

import argparse
import fnmatch
import json
import os
import re
import shlex
import shutil
import struct
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
DEFAULT_ROOT = Path(os.environ.get("VG_ROOT", str(SCRIPT_DIR.parent.parent)))
DEFAULT_THEOS = Path(os.environ.get("THEOS", str(SCRIPT_DIR.parents[3] / "tools/theos")))
DEFAULT_OUT = Path(os.environ.get("VG_OUT", str(DEFAULT_ROOT / "build")))
DEFAULT_SDK = Path(os.environ.get("VG_SDK", str(DEFAULT_THEOS / "sdks/iPhoneOS6.1.sdk")))

ARCH = "armv7"
DEPLOYMENT = "6.0"
TARGET_TRIPLE = ["-target", "armv7-apple-ios6.0"]

# Xcode target name -> static archive produced by the target.
LIBRARY_TARGETS = {
    "SSignalKit": "libSSignalKit.a",
    "MtProtoKit": "libMtProtoKit.a",
    "LegacyComponents": "libLegacyComponents.a",
    "LottieLibraryIOS": "libLottie.a",
    "libtgvoip": "liblibtgvoip.a",
}
# Extra static library that is not linked by the application but is part of the
# source tree (prepared for the database refactor). Built on request.
EXTRA_LIBRARY_TARGETS = {"LegacyDatabase": "libLegacyDatabase.a"}

# Privileged helpers built by their own Theos makefiles and installed by the
# package's postinst under /usr/libexec.
HELPER_TARGETS = {
    "FuckDPID": "Modules/NekroEngine/NekroCore",
    "PkgInstallD": "Modules/ShitDownloader",
}

# Frameworks the original binary weak-links. Weak linking keeps the armv7 app
# launchable on iOS 6 even if a framework only exists on later systems.
WEAK_FRAMEWORKS = {
    "PassKit", "CoreMotion", "VideoToolbox", "AssetsLibrary", "MapKit",
    "MessageUI", "CoreTelephony", "CoreLocation", "CFNetwork", "AVFoundation",
    "CoreVideo", "CoreMedia", "AudioToolbox", "ImageIO",
    "SystemConfiguration", "Security", "QuartzCore", "AddressBookUI",
    "AddressBook", "CoreText", "CoreGraphics",
}

CXX_EXTENSIONS = {".mm", ".cc", ".cpp", ".cxx", ".c++"}
C_EXTENSIONS = {".c", ".m"}
ASM_EXTENSIONS = {".s", ".S"}

# The public 0.0.5 project file omits the helper-integration sources from the
# Telegraph Sources phase even though the app links against them. The classes
# are present in the original binary, so they are compiled from these
# directories in addition to the project's own source list.
EXTRA_APP_SOURCES = ("Modules/NekroEngine/FuckDPI", "Modules/ShitDownloader/TGPackageInstaller.m")

# Minimal compatibility flags for vendored sources that newer clang rejects.
# STPAPIClient.m creates an empty STPToken as a deserializer placeholder, which
# Xcode 5.1 accepted despite the header marking +new unavailable.
EXTRA_SOURCE_FLAGS = {
    "thirdparty/Stripe/STPAPIClient.m": ["-Dunavailable(...)="],
}


def log(message):
    print(message, flush=True)


class BuildError(RuntimeError):
    pass


def run_command(command, cwd=None):
    result = subprocess.run(command, cwd=cwd, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True)
    return result.returncode, result.stdout


def expand_variables(value, settings, allow_missing=False):
    if not value:
        return value
    for _ in range(30):
        def replace(match):
            name = match.group(1)
            if name in settings:
                return settings[name]
            if allow_missing:
                return ""
            return match.group(0)
        updated = re.sub(r"\$[({]([A-Za-z_][A-Za-z0-9_]*)[)}]", replace, value)
        if updated == value:
            return value
        value = updated
    return value


def actual_path(path):
    """Resolve a path allowing case differences, like the macOS HFS+ tree the
    Xcode project was authored on."""
    path = Path(path)
    if path.exists():
        return path
    parts = path.parts
    if not parts:
        return path
    current = Path(parts[0])
    for name in parts[1:]:
        candidate = current / name
        if candidate.exists():
            current = candidate
            continue
        if not current.is_dir():
            return path
        matches = [entry for entry in current.iterdir()
                   if entry.name.casefold() == name.casefold()]
        if len(matches) != 1:
            return path
        current = matches[0]
    return current


def parse_xcode_graph(root):
    """Return the target graph produced by info/xcode_graph.py."""
    import importlib.util
    module_path = SCRIPT_DIR / "xcode_graph.py"
    spec = importlib.util.spec_from_file_location("vg_xcode_graph", module_path)
    module = importlib.util.module_from_spec(spec)
    os.environ["VG_ROOT"] = str(root)
    spec.loader.exec_module(module)
    return module.graph("Release Hockeyapp"), module


def write_header_map(path, mappings):
    """Write a clang header map (pamh). Xcode's default header maps hide the
    case-insensitive filesystem of the original build machine."""
    bucket_count = 1 << (max(1, len(mappings) * 3) - 1).bit_length()
    buckets = [(0, 0, 0)] * bucket_count
    strings = bytearray(b"\0")
    offsets = {b"": 0}
    keys = {}
    max_value_length = 0

    def intern(value):
        if b"\0" in value:
            raise ValueError("NUL byte in header map string")
        if value not in offsets:
            offsets[value] = len(strings)
            strings.extend(value)
            strings.append(0)
        return offsets[value]

    for key, value in sorted(mappings.items()):
        value = str(value)
        encoded_key = key.encode("utf-8")
        encoded_value = value.encode("utf-8")
        folded_key = encoded_key.lower()
        if not encoded_key:
            continue
        if folded_key in keys:
            if keys[folded_key] == encoded_value:
                continue
            # First mapping wins; compile errors reveal remaining ambiguity.
            continue
        keys[folded_key] = encoded_value
        index = sum(byte * 13 for byte in folded_key) & (bucket_count - 1)
        while buckets[index][0]:
            index = (index + 1) & (bucket_count - 1)
        buckets[index] = (intern(encoded_key), 0, intern(encoded_value))
        max_value_length = max(max_value_length, len(encoded_value))

    contents = b"pamh" + struct.pack("<HHIIII", 1, 0, 24 + bucket_count * 12,
                                     len(keys), bucket_count, max_value_length)
    contents += b"".join(struct.pack("<III", *bucket) for bucket in buckets)
    contents += strings
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(contents)


class Builder:
    def __init__(self, root, out, sdk, theos, jobs, force=False, link_sdk=None):
        self.root = Path(root).resolve()
        self.out = Path(out).resolve()
        self.sdk = Path(sdk).resolve()
        self._link_sdk = Path(link_sdk).resolve() if link_sdk else None
        self.theos = Path(theos)
        self.toolchain = self.theos / "toolchain/linux/iphone"
        self.clang = self.toolchain / "bin/clang"
        self.clangxx = self.toolchain / "bin/clang++"
        self.ar = self.toolchain / "bin/llvm-ar"
        self.ldid = self.toolchain / "bin/ldid"
        self.jobs = max(1, jobs)
        self.force = force
        self.products = self.out / "products"
        self.obj = self.out / "obj"
        self.app_path = self.out / "Payload/Telegram.app"
        self.graph, self.graph_module = parse_xcode_graph(self.root)
        self.targets = {target["name"]: target for target in self.graph["targets"]}
        self.failures = []

    # ------------------------------------------------------------------ setup
    def link_sdk(self):
        """The 2013 iPhoneOS6.1.sdk stores fat dylibs at 4 KiB page offsets.

        The Theos Linux linker hardcodes 4 KiB page alignment, so on a host
        with 16 KiB pages remapping a slice fails with EINVAL. A copy of the
        SDK with every dylib thinned to armv7 removes the offset and links
        exactly like the original build.
        """
        if self._link_sdk is not None:
            return self._link_sdk
        if os.sysconf("SC_PAGE_SIZE") <= 4096:
            self._link_sdk = self.sdk
            return self._link_sdk
        target = self.out / "link-sdk"
        if (target / "usr/lib/libSystem.B.dylib").is_file():
            self._link_sdk = target
            return target
        log("preparing thinned link SDK (host page size %d)" %
            os.sysconf("SC_PAGE_SIZE"))
        if target.exists():
            shutil.rmtree(target)
        shutil.copytree(self.sdk, target, symlinks=True)
        lipo = str(self.toolchain / "bin/lipo")
        thinned = 0
        for path in target.rglob("*"):
            if not path.is_file() or path.is_symlink():
                continue
            try:
                with open(path, "rb") as handle:
                    magic = handle.read(4)
            except OSError:
                continue
            if magic not in (b"\xca\xfe\xba\xbe", b"\xca\xfe\xba\xbf"):
                continue
            temporary = path.with_name(path.name + ".thin")
            code, _output = run_command([lipo, "-thin", ARCH, str(path),
                                         "-output", str(temporary)])
            if code == 0 and temporary.is_file():
                os.replace(temporary, path)
                thinned += 1
        log("link SDK ready: %d armv7 dylibs (%s)" % (thinned, target))
        self._link_sdk = target
        return target

    def check_inputs(self):
        if not self.clang.is_file():
            raise BuildError("Theos clang not found at %s; set THEOS" % self.clang)
        if not (self.sdk / "usr/lib/libSystem.B.dylib").is_file():
            raise BuildError(
                "iOS 6.1 SDK not found at %s. Install iPhoneOS6.1.sdk into "
                "$THEOS/sdks or set VG_SDK." % self.sdk)
        for directory in (self.products, self.obj, self.out / "headers"):
            directory.mkdir(parents=True, exist_ok=True)

    def target_dir(self, name):
        return self.root / Path(self.targets[name]["project"]).parent.parent

    def xcconfig_identity(self):
        """Read the app name, version and bundle id from the project's
        xcconfig files, which is where the build identity is maintained."""
        identity = {"TELEGRAM_APP_NAME": "LegacyGram",
                    "TELEGRAM_APP_VERSION": "0.0.5",
                    "TELEGRAM_APPSTORE_ID": "@686449807",
                    "TELEGRAPH_BUNDLE_ID": "com.example.LegacyGram"}
        for filename in ("AppStore.xcconfig", "Config.xcconfig", "Common.xcconfig"):
            path = self.root / filename
            if not path.is_file():
                continue
            for line in path.read_text().splitlines():
                line = line.strip()
                if not line or line.startswith(("#", "//")) or "=" not in line:
                    continue
                key, value = line.split("=", 1)
                key = key.strip()
                if key in identity:
                    identity[key] = value.strip()
        return identity

    def target_settings(self, name):
        target = self.targets[name]
        project_dir = self.target_dir(name)
        settings = dict(target["settings"])
        settings.update({
            "SRCROOT": str(project_dir),
            "PROJECT_DIR": str(project_dir),
            "BUILT_PRODUCTS_DIR": str(self.products),
            "CONFIGURATION_BUILD_DIR": str(self.products),
            "TARGET_BUILD_DIR": str(self.products),
            "BUILD_ROOT": str(self.out / "build"),
            "CONFIGURATION": self.graph["configuration"],
            "PRODUCT_NAME": expand_variables(settings.get("PRODUCT_NAME", name), settings),
            "EXECUTABLE_NAME": "Telegram",
            **self.xcconfig_identity(),
            "SDKROOT": str(self.sdk),
            "DT_TOOLCHAIN_DIR": str(self.toolchain),
            "DEVELOPER_FRAMEWORKS_DIR": str(self.sdk / "Developer/Library/Frameworks"),
            "USER_LIBRARY_DIR": str(Path.home() / "Library"),
        })
        # Apply the settings the Xcode project's base xcconfig would expand.
        for key in ("PRODUCT_NAME", "EXECUTABLE_NAME",
                    "INFOPLIST_FILE", "GCC_PREFIX_HEADER",
                    "HEADER_SEARCH_PATHS", "USER_HEADER_SEARCH_PATHS",
                    "FRAMEWORK_SEARCH_PATHS", "LIBRARY_SEARCH_PATHS",
                    "OTHER_CFLAGS", "OTHER_LDFLAGS", "GCC_PREPROCESSOR_DEFINITIONS"):
            if key in settings:
                settings[key] = expand_variables(str(settings[key]), settings)
        return settings

    def tokens(self, settings, key):
        value = settings.get(key, "")
        if not value:
            return []
        try:
            return shlex.split(value)
        except ValueError:
            return value.split()

    def resolve_paths(self, settings, key, flags):
        """Resolve an Xcode path-list setting into absolute, existing flags."""
        project_dir = Path(settings["SRCROOT"])
        paths = []
        for token in self.tokens(settings, key):
            if token.startswith("$(inherited)"):
                continue
            if token.startswith("@") or "$(" in token:
                continue
            recursive = token.endswith("/**")
            base = token[:-3] if recursive else token
            candidate = Path(base)
            if not candidate.is_absolute():
                candidate = project_dir / base
            candidate = actual_path(candidate)
            if not candidate.exists():
                continue
            if recursive:
                paths.append(str(candidate))
                paths.extend(str(child) for child in sorted(candidate.rglob("*"))
                             if child.is_dir())
            else:
                paths.append(str(candidate))
        for prefix in flags:
            for path in paths:
                yield prefix + path if prefix else path

    # -------------------------------------------------------------- header map
    def build_header_maps(self):
        """Write one clang header map per Xcode target.

        The original macOS build relied on Xcode header maps plus a
        case-insensitive filesystem, which is what selected between the
        duplicate legacy/TL and legacy/TL/TL headers. reference_headers.json
        holds those maps recovered from the historic build; the generated
        mappings below only fill in headers that did not exist back then.
        """
        reference = {}
        reference_path = SCRIPT_DIR / "reference_headers.json"
        if reference_path.is_file():
            reference = json.loads(reference_path.read_text())
        excluded = ("analysis", "dist", ".git", "Modules", "build", ".theos")
        headers = []
        for path in self.root.rglob("*"):
            if not path.is_file():
                continue
            rel = path.relative_to(self.root)
            if rel.parts and rel.parts[0] in excluded:
                continue
            if path.suffix.lower() in (".h", ".hpp", ".hh"):
                headers.append(path)
        headers.sort(key=lambda p: (len(p.parts), str(p)))
        # Bare names that the SDK provides must keep resolving to the SDK;
        # a header map entry for e.g. time.h would shadow the system header.
        sdk_names = set()
        for header in (self.sdk / "usr/include").rglob("*"):
            if header.is_file() and header.suffix.lower() in (".h", ".hpp"):
                sdk_names.add(header.name.casefold())
        for framework in (self.sdk / "System/Library/Frameworks").glob("*.framework"):
            headers_dir = framework / "Headers"
            if headers_dir.is_dir():
                for header in headers_dir.rglob("*"):
                    if header.suffix.lower() in (".h", ".hpp"):
                        sdk_names.add(header.name.casefold())
        mappings = {}
        for path in headers:
            if path.name.casefold() in sdk_names:
                continue
            mappings.setdefault(path.name, str(path))
        # Framework-style imports (<MtProtoKit/MTTransport.h>) are resolved by
        # Xcode's per-target header map under the target namespace. The macOS
        # filesystem also made the namespace case-insensitive.
        for name in list(LIBRARY_TARGETS) + list(EXTRA_LIBRARY_TARGETS):
            project_dir = self.target_dir(name)
            if not project_dir.is_dir():
                continue
            namespaces = {name, project_dir.name}
            for path in headers:
                if project_dir not in path.parents:
                    continue
                for namespace in namespaces:
                    key = namespace + "/" + path.name
                    if key not in mappings:
                        mappings[key] = str(path)
        # Framework-style imports of bundled frameworks (<WebP/decode.h>).
        for path in headers:
            parts = path.parts
            for index, part in enumerate(parts[:-1]):
                if not part.endswith(".framework"):
                    continue
                stem = part[:-len(".framework")]
                relative = Path(*parts[index + 1:])
                if relative.parts and relative.parts[0] == "Headers":
                    relative = Path(*relative.parts[1:])
                mappings.setdefault(stem + "/" + str(relative), str(path))
        # Third-party style imports (<openssl/aes.h>, <ogg/ogg.h>,
        # <Stripe/STPAPIClient.h>) use the ancestor directory as namespace on
        # the original case-insensitive filesystem.
        for path in headers:
            relative_parts = path.relative_to(self.root).parts[:-1]
            for part in relative_parts:
                if len(part) < 2 or part in ("include", "Headers"):
                    continue
                mappings.setdefault(part + "/" + path.name, str(path))
        # Includes whose spelling differs only in case from the real path.
        for source in self.source_files_for_scan():
            for spelling in re.findall(
                    r'^\s*#\s*(?:import|include)\s*["<]([^">]+)[">]',
                    source.read_text(errors="replace"), re.M):
                if spelling.startswith(("/", "<")):
                    continue
                candidate = actual_path(source.parent / spelling)
                if candidate.is_file() and candidate.name != spelling and spelling not in mappings:
                    mappings[spelling] = str(candidate)
        # Source files under Modules/ are not part of the Xcode targets, but the
        # app embeds TGPackageInstaller.h from Modules/ShitDownloader. Add those
        # headers by bare name only so their bundled OpenSSL headers cannot
        # shadow the ones the app uses.
        for path in sorted((self.root / "Modules").rglob("*.h")):
            if path.is_file() and path.name.casefold() not in sdk_names:
                mappings.setdefault(path.name, str(path))
        mappings["endian.h"] = str(SCRIPT_DIR / "compat/endian.h")
        # Case-insensitive framework imports like <UIkit/UIKit.h>. The macOS
        # build machine resolved those against the SDK; the header map keeps the
        # same lookup working on a case-sensitive filesystem.
        for framework in (self.sdk / "System/Library/Frameworks").glob("*.framework"):
            headers_dir = framework / "Headers"
            if not headers_dir.is_dir():
                continue
            for header in headers_dir.rglob("*"):
                if header.suffix not in (".h", ".hpp"):
                    continue
                relative = header.relative_to(headers_dir)
                mappings.setdefault(framework.stem + "/" + str(relative), str(header))
                mappings.setdefault(framework.stem + "/" + header.name, str(header))
        self.header_maps = {}
        for name in list(LIBRARY_TARGETS) + list(EXTRA_LIBRARY_TARGETS) + ["Telegraph"]:
            target_mappings = dict(mappings)
            for key, relative in reference.get(name, {}).items():
                target_mappings[key] = str(self.root / relative)
            # The 0.0.5 tree keeps the current TL scheme under legacy/TL/TL
            # while legacy/TL holds the old generated copy. The app sources use
            # the current classes, so bare name lookup must prefer the newer
            # directory even where the 0.0.3 header map pointed at the old one.
            newer_tl = self.root / "legacy/TL/TL"
            if newer_tl.is_dir():
                # The current scheme keeps every generated header under
                # legacy/TL/TL. Any mapping that still points into the old
                # legacy/TL copy is redirected when the newer file exists.
                for key, value in list(target_mappings.items()):
                    try:
                        relative = Path(value).relative_to(self.root)
                    except ValueError:
                        continue
                    parts = relative.parts
                    if len(parts) < 3 or parts[0] != "legacy" or parts[1] != "TL":
                        continue
                    if parts[2] == "TL":
                        continue
                    candidate = newer_tl.joinpath(*parts[2:])
                    if candidate.is_file():
                        target_mappings[key] = str(candidate)
            path = self.out / "headers" / (name + ".hmap")
            write_header_map(path, target_mappings)
            self.header_maps[name] = path
        log("header maps: %d reference targets, %d fallback entries"
            % (len(reference), len(mappings)))

    def source_files_for_scan(self):
        excluded = ("analysis", "dist", "Watch", "Share", "Widget", "SiriIntents", ".git")
        for path in self.root.rglob("*"):
            if not path.is_file() or path.suffix.lower() not in (
                    ".h", ".m", ".mm", ".c", ".cc", ".cpp"):
                continue
            rel = path.relative_to(self.root)
            if rel.parts and rel.parts[0] in excluded:
                continue
            yield path

    # --------------------------------------------------------------- sources
    def sources(self, name):
        target = self.targets[name]
        entries = [entry for phase in target["phases"]
                   if phase["type"] == "PBXSourcesBuildPhase"
                   for entry in phase["entries"]]
        result = []
        missing = []
        for entry in entries:
            path = entry.get("path")
            if not path:
                continue
            real = actual_path(self.root / path)
            if not real.is_file():
                missing.append(path)
                continue
            result.append((path, real, entry.get("settings") or {}))
        return result, missing

    def app_sources(self):
        sources, missing = self.sources("Telegraph")
        selected = list(sources)
        known = {str(real.resolve()) for _path, real, _settings in selected}
        candidates = []
        for entry in EXTRA_APP_SOURCES:
            base = self.root / entry
            if base.is_dir():
                candidates.extend(sorted(base.rglob("*")))
            elif base.is_file():
                candidates.append(base)
        for path in candidates:
            if not path.is_file() or path.suffix not in (".m", ".mm", ".c"):
                continue
            if str(path.resolve()) in known:
                continue
            relative = str(path.relative_to(self.root))
            selected.append((relative, path, {}))
            known.add(str(path.resolve()))
        return selected, missing

    # ---------------------------------------------------------------- compile
    def base_flags(self, name):
        settings = self.target_settings(name)
        flags = list(TARGET_TRIPLE) + ["-miphoneos-version-min=" + DEPLOYMENT,
                 "-isysroot", str(self.sdk), "-fblocks", "-g0",
                 # clang 11 turns TARGET_OS_* use into a hard error; the iOS
                 # 6.1 TargetConditionals.h predates those macros and the
                 # original Xcode 5.1 build treated them as 0.
                 "-Wno-error=undef-prefix",
                 "-I", str(self.header_maps[name])]
        optimization = settings.get("GCC_OPTIMIZATION_LEVEL", "s")
        flags.append("-O" + optimization)
        if settings.get("GCC_THUMB_SUPPORT", "YES") == "NO":
            flags.append("-marm")
        if settings.get("GCC_SYMBOLS_PRIVATE_EXTERN") == "YES":
            flags.append("-fvisibility=hidden")
        if settings.get("GCC_NO_COMMON_BLOCKS") == "YES":
            flags.append("-fno-common")
        # Xcode's GCC_PREPROCESSOR_DEFINITIONS and OTHER_CFLAGS both carry -D.
        flags += self.tokens(settings, "OTHER_CFLAGS")
        for definition in self.tokens(settings, "GCC_PREPROCESSOR_DEFINITIONS"):
            flags.append("-D" + definition)
        flags += list(self.resolve_paths(settings, "HEADER_SEARCH_PATHS", ["-I"]))
        flags += list(self.resolve_paths(settings, "USER_HEADER_SEARCH_PATHS", ["-iquote"]))
        flags += self.tokens(settings, "WARNING_CFLAGS")
        prefix = settings.get("GCC_PREFIX_HEADER")
        if prefix:
            prefix_path = Path(prefix)
            if not prefix_path.is_absolute():
                prefix_path = Path(settings["SRCROOT"]) / prefix_path
            prefix_path = actual_path(prefix_path)
            if prefix_path.is_file():
                flags += ["-include", str(prefix_path)]
        return flags, settings

    def file_flags(self, path, settings, entry_settings, name):
        suffix = path.suffix.lower()
        flags = []
        if suffix in {".m", ".mm"}:
            if settings.get("CLANG_ENABLE_OBJC_ARC") == "YES":
                flags.append("-fobjc-arc")
            else:
                flags.append("-fno-objc-arc")
        if suffix in {".m", ".c"}:
            flags += ["-std=" + settings.get("GCC_C_LANGUAGE_STANDARD", "gnu99")]
        if suffix in CXX_EXTENSIONS:
            standard = settings.get("CLANG_CXX_LANGUAGE_STANDARD", "gnu++11")
            standard = {"gnu++0x": "gnu++11", "c++0x": "c++11"}.get(standard, standard)
            flags += ["-std=" + standard,
                      "-stdlib=" + settings.get("CLANG_CXX_LIBRARY", "libc++")]
        compiler_flags = entry_settings.get("COMPILER_FLAGS", "")
        if compiler_flags:
            flags += shlex.split(compiler_flags)
        return flags

    def object_path(self, name, source_path):
        rel = source_path.replace("/", "__")
        return self.obj / name / (rel + ".o")

    def compile_target(self, name, sources, description):
        base_flags, settings = self.base_flags(name)
        marker = self.obj / name / ".flags"
        marker.parent.mkdir(parents=True, exist_ok=True)
        import hashlib
        header_map_hash = hashlib.sha256(
            self.header_maps[name].read_bytes()).hexdigest()
        flags_hash = json.dumps([base_flags, self.toolchain.name, str(self.sdk),
                                 header_map_hash])
        if marker.exists() and marker.read_text() != flags_hash:
            log("%s: compiler flags changed, rebuilding objects" % description)
            shutil.rmtree(marker.parent)
            marker.parent.mkdir(parents=True, exist_ok=True)
        marker.write_text(flags_hash)

        tasks = []
        for path, real, entry_settings in sources:
            obj = self.object_path(name, path)
            if not self.force and obj.is_file() and obj.stat().st_mtime >= real.stat().st_mtime:
                continue
            tasks.append((path, real, entry_settings, obj))
        log("%s: %d/%d files need compiling" % (description, len(tasks), len(sources)))
        if not tasks:
            return 0
        started = time.time()
        done = 0
        failures = []

        def worker(task):
            path, real, entry_settings, obj = task
            suffix = real.suffix.lower()
            compiler = self.clangxx if suffix in CXX_EXTENSIONS else self.clang
            extra = EXTRA_SOURCE_FLAGS.get(path, [])
            command = [str(compiler)] + base_flags + \
                      self.file_flags(real, settings, entry_settings, name) + \
                      extra + ["-c", str(real), "-o", str(obj)]
            obj.parent.mkdir(parents=True, exist_ok=True)
            code, output = run_command(command)
            return task, code, output

        with ThreadPoolExecutor(max_workers=self.jobs) as executor:
            futures = [executor.submit(worker, task) for task in tasks]
            for future in as_completed(futures):
                task, code, output = future.result()
                done += 1
                if code != 0:
                    failures.append((task, output))
                    log("FAILED %s" % task[0])
                elif done % 100 == 0 or done == len(tasks):
                    elapsed = time.time() - started
                    log("  %d/%d (%.0fs)" % (done, len(tasks), elapsed))
        if failures:
            log_path = self.out / ("compile-failures-%s.log" % name)
            with open(log_path, "w") as handle:
                for task, output in failures:
                    handle.write("---- %s\n%s\n" % (task[0], output))
            for task, output in failures[:3]:
                log("\n---- %s\n%s" % (task[0], output[:3000]))
            raise BuildError("%d source files failed in %s (details: %s)"
                             % (len(failures), description, log_path))
        return len(tasks)

    def archive(self, name, sources, output_name):
        archive = self.products / output_name
        objects = [str(self.object_path(name, path)) for path, _real, _settings in sources]
        missing = [obj for obj in objects if not Path(obj).is_file()]
        if missing:
            raise BuildError("%s: %d object files missing" % (name, len(missing)))
        if archive.exists():
            archive.unlink()
        output = self.out / "archives" / name
        output.mkdir(parents=True, exist_ok=True)
        for index, obj in enumerate(objects):
            shutil.copy2(obj, output / ("%05d_%s" % (index, Path(obj).name)))
        code, text = run_command([str(self.ar), "rcs", str(archive)] +
                                 sorted(str(p) for p in output.iterdir()))
        if code != 0:
            raise BuildError("%s: llvm-ar failed: %s" % (name, text))
        shutil.rmtree(output)
        log("%s: %s (%d objects)" % (name, archive, len(objects)))
        return archive

    def build_library(self, name, output_name):
        sources, missing = self.sources(name)
        if missing:
            log("%s: %d referenced sources are absent, skipped" % (name, len(missing)))
        self.compile_target(name, sources, name)
        return self.archive(name, sources, output_name)

    def build_legacy_database(self):
        return self.build_library("LegacyDatabase", "libLegacyDatabase.a")

    # ------------------------------------------------------------ voip core
    def build_tgvoip_core(self):
        core = self.root / "thirdparty/TgVoipWebrtcIOS6"
        script = (core / "build_core_ios6.sh").read_text()
        match = re.search(r'^SOURCES="(.*?)"', script, re.M | re.S)
        if not match:
            raise BuildError("cannot parse TgVoipWebrtcIOS6/build_core_ios6.sh source list")
        sources = [line.strip() for line in match.group(1).splitlines() if line.strip()]
        # ExternalSignalingConnection subclasses SignalingConnection, whose
        # constructor lives in a source the historical script omitted.
        extra = "tgcalls/v2/SignalingConnection.cpp"
        if extra not in sources:
            sources.append(extra)
        includes = ["-I" + str(SCRIPT_DIR / "tgvoip-override"),
                    "-I" + str(core / "include"),
                    "-I" + str(core / "src"),
                    "-I" + str(core / "src/tgcalls"),
                    "-I" + str(self.root / "Telegraph/thirdparty/opus/include/opus"),
                    "-I" + str(self.root / "submodules/libtgvoip"),
                    "-I", str(self.header_maps["libtgvoip"]),
                    "-include", str(core / "compat_force_include.h")]
        common = list(TARGET_TRIPLE) + ["-miphoneos-version-min=" + DEPLOYMENT,
                  "-isysroot", str(self.sdk), "-std=c++11", "-stdlib=libc++",
                  "-Wno-error=undef-prefix", "-O2", "-g0", "-DTGCALLS_IOS6_AUDIO_ONLY=1"] + includes
        out_dir = self.obj / "TgVoipWebrtcIOS6Core"
        out_dir.mkdir(parents=True, exist_ok=True)
        objects = []
        failures = []

        def worker(source):
            obj = out_dir / (source.replace("/", "__") + ".o")
            objects.append(obj)
            if not self.force and obj.is_file() and obj.stat().st_mtime >= (core / "src" / source).stat().st_mtime:
                return None
            command = [str(self.clangxx)] + common + ["-c", str(core / "src" / source), "-o", str(obj)]
            code, output = run_command(command)
            return None if code == 0 else (source, output)

        with ThreadPoolExecutor(max_workers=self.jobs) as executor:
            for result in executor.map(worker, sources):
                if result:
                    failures.append(result)
        if failures:
            for source, output in failures[:3]:
                log("\n---- %s\n%s" % (source, output[:4000]))
            raise BuildError("%d TgVoip core sources failed" % len(failures))
        archive = self.products / "libTgVoipWebrtcIOS6Core.a"
        if archive.exists():
            archive.unlink()
        code, text = run_command([str(self.ar), "rcs", str(archive)] +
                                 [str(obj) for obj in objects])
        if code != 0:
            raise BuildError("llvm-ar (TgVoip core) failed: %s" % text)
        log("TgVoipWebrtcIOS6Core: %s (%d objects)" % (archive, len(objects)))
        return archive

    # ------------------------------------------------------------------- link
    def link_application(self, app_sources):
        settings = self.target_settings("Telegraph")
        objects = [str(self.object_path("Telegraph", path)) for path, _real, _s in app_sources]
        link = [str(self.clangxx)] + list(TARGET_TRIPLE) + [
                "-miphoneos-version-min=" + DEPLOYMENT,
                "-isysroot", str(self.link_sdk()), "-stdlib=libc++",
                "-Wl,-dead_strip", "-ObjC"]
        link += objects
        # Archive order follows the Xcode framework phase.
        link += [str(self.products / "libLottie.a"),
                 str(self.products / "liblibtgvoip.a"),
                 str(self.products / "libLegacyComponents.a"),
                 str(self.products / "libMtProtoKit.a"),
                 str(self.products / "libSSignalKit.a")]
        link += [str(self.root / "Telegraph/thirdparty/opus/lib/libopus.a")]
        link += ["-L", str(self.root / "submodules/MtProtoKit/openssl/iOS"), "-lcrypto"]
        # WebP is a prebuilt armv7 framework; link its static slice directly.
        link += [str(self.root / "thirdparty/WebP.framework/WebP")]
        # Frameworks from the Xcode framework phase, weak-linked as the
        # original binary was.
        frameworks = [
            "Foundation", "UIKit", "GLKit", "PassKit", "CoreMotion",
            "VideoToolbox", "OpenGLES", "CoreImage", "QuickLook", "Accelerate",
            "MediaPlayer", "MobileCoreServices", "AssetsLibrary", "MapKit",
            "MessageUI", "CoreTelephony", "CoreLocation", "CFNetwork",
            "AVFoundation", "CoreVideo", "CoreMedia", "AudioToolbox", "ImageIO",
            "SystemConfiguration", "Security", "QuartzCore", "AddressBookUI",
            "AddressBook", "CoreText", "CoreGraphics",
        ]
        for framework in frameworks:
            flag = "-weak_framework" if framework in WEAK_FRAMEWORKS else "-framework"
            link += [flag, framework]
        link += ["-lz", "-licucore", "-lc++"]
        executable = self.out / "build/Telegram"
        executable.parent.mkdir(parents=True, exist_ok=True)
        link += ["-o", str(executable)]
        log("linking %s" % executable)
        log("  command length: %d bytes" % len(" ".join(link)))
        code, output = run_command(link)
        if code != 0:
            log(output[-20000:])
            raise BuildError("link failed")
        log("link ok: %s (%.1f MB)" % (executable, executable.stat().st_size / 1e6))
        return executable

    # --------------------------------------------------------------- package
    def package_app(self):
        settings = self.target_settings("Telegraph")
        app = self.app_path
        if app.exists():
            shutil.rmtree(app)
        app.mkdir(parents=True)
        built = self.out / "build/Telegram"
        if built.is_file():
            shutil.copy2(built, app / "Telegram")
            os.chmod(app / "Telegram", 0o755)
        # Info.plist from the project, with Xcode build settings substituted.
        source_plist = self.root / "Telegraph/Telegraph-Info.plist"
        identity = self.xcconfig_identity()
        substitutions = {
            "TELEGRAM_APP_NAME": identity["TELEGRAM_APP_NAME"],
            "PRODUCT_NAME": "Telegram",
            "EXECUTABLE_NAME": "Telegram",
            "TELEGRAM_APP_VERSION": identity["TELEGRAM_APP_VERSION"],
            "TELEGRAPH_BUNDLE_ID": identity["TELEGRAPH_BUNDLE_ID"],
            "TELEGRAM_APPSTORE_ID": identity["TELEGRAM_APPSTORE_ID"].lstrip("@"),
        }
        text = source_plist.read_text()
        for key, value in substitutions.items():
            text = text.replace("${%s}" % key, value)
            text = text.replace("$(%s)" % key, value)
        if re.search(r"\$[({][A-Za-z_]", text):
            leftovers = sorted(set(re.findall(r"\$[({]([A-Za-z_][A-Za-z0-9_]*)[)}]", text)))
            raise BuildError("unsubstituted Info.plist variables: %s" % leftovers)
        plist_path = app / "Info.plist"
        plist_path.write_text(text)
        self.add_required_plist_keys(plist_path)
        # Xcode writes a PkgInfo file next to the executable; recreate it
        (app / "PkgInfo").write_bytes(b"APPL????")
        # Resources from the Xcode resources phase.
        copied = 0
        skipped = []
        target = self.targets["Telegraph"]
        for phase in target["phases"]:
            if phase["type"] != "PBXResourcesBuildPhase":
                continue
            for entry in phase["entries"]:
                path = entry.get("path")
                if not path:
                    continue
                real = actual_path(self.root / path)
                if not real.exists():
                    skipped.append(path)
                    continue
                lproj = re.search(r"/([^/]+\.lproj)/", path)
                if lproj:
                    destination = app / lproj.group(1) / real.name
                elif real.is_dir():
                    destination = app / real.name
                else:
                    destination = app / real.name
                destination.parent.mkdir(parents=True, exist_ok=True)
                if real.is_dir():
                    shutil.copytree(real, destination)
                else:
                    shutil.copy2(real, destination)
                copied += 1
        if skipped:
            log("resources skipped: %d" % len(skipped))
            for item in skipped[:10]:
                log("  " + item)
        log("resources copied: %d" % copied)
        return app

    def add_required_plist_keys(self, plist_path):
        """Add the install-time keys Xcode would inject for an iOS 6 app."""
        import plistlib
        with open(plist_path, "rb") as handle:
            info = plistlib.load(handle)
        info.setdefault("UILaunchImageFile", "Default")
        info.setdefault("MinimumOSVersion", DEPLOYMENT)
        info.setdefault("UIDeviceFamily", [1, 2])
        info.setdefault("CFBundleSupportedPlatforms", ["iPhoneOS"])
        info.setdefault("DTPlatformName", "iphoneos")
        info.setdefault("DTSDKName", "iphoneos6.1")
        info.setdefault("BuildMachineOSBuild", "12F45")
        with open(plist_path, "wb") as handle:
            plistlib.dump(info, handle, fmt=plistlib.FMT_BINARY)

    def sign_and_package(self):
        executable = self.app_path / "Telegram"
        code, output = run_command([str(self.ldid), "-S", str(executable)])
        if code != 0:
            raise BuildError("ldid signing failed: %s" % output)
        ipa = self.ipa_path()
        if ipa.exists():
            ipa.unlink()
        import zipfile
        with zipfile.ZipFile(ipa, "w", zipfile.ZIP_DEFLATED) as archive:
            payload = self.out / "Payload"
            for path in sorted(payload.rglob("*")):
                rel = path.relative_to(self.out)
                if path.is_dir():
                    continue
                info = zipfile.ZipInfo(str(rel))
                info.external_attr = (0o755 if os.access(path, os.X_OK) else 0o644) << 16
                archive.writestr(info, path.read_bytes())
        log("IPA: %s (%.1f MB)" % (ipa, ipa.stat().st_size / 1e6))
        return ipa

    # --------------------------------------------------------------- helpers
    def build_helpers(self):
        """Build FuckDPID and PkgInstallD from copies of their module trees.

        The makefiles write .theos under the module directory, so they run on a
        copy; the source tree stays untouched.
        """
        import shutil as _shutil
        source_modules = self.out / "helpers-src"
        if source_modules.exists():
            _shutil.rmtree(source_modules)
        _shutil.copytree(self.root / "Modules", source_modules,
                         ignore=_shutil.ignore_patterns(".theos", "build"))
        sdks = self.out / "theos-sdks"
        sdks.mkdir(parents=True, exist_ok=True)
        link_sdk = self.link_sdk()
        link_name = sdks / "iPhoneOS6.1.sdk"
        if link_name.exists() or link_name.is_symlink():
            link_name.unlink()
        link_name.symlink_to(link_sdk, target_is_directory=True)
        env = dict(os.environ)
        env["THEOS"] = str(self.theos)
        env["THEOS_SDKS_PATH"] = str(sdks)
        env["PATH"] = str(self.toolchain / "bin") + os.pathsep + env.get("PATH", "")
        output = self.out / "helpers"
        output.mkdir(parents=True, exist_ok=True)
        make_flags = ["TARGET=iphone:clang:6.1:5.0", "ARCHS=armv7",
                      "THEOS_SDKS_PATH=" + str(sdks)]
        built = {}
        for name, module in HELPER_TARGETS.items():
            directory = source_modules / Path(module).relative_to("Modules")
            log("helper %s: make" % name)
            for command in (["make", "clean"], ["make"] + make_flags):
                result = subprocess.run(command, cwd=directory, env=env,
                                        stdout=subprocess.PIPE,
                                        stderr=subprocess.STDOUT, text=True)
                if result.returncode != 0:
                    log(result.stdout[-6000:])
                    raise BuildError("helper build failed: " + name)
            product = directory / ".theos/obj/debug/armv7" / name
            if not product.is_file():
                raise BuildError("helper product missing: " + str(product))
            destination = output / name
            _shutil.copy2(product, destination)
            os.chmod(destination, 0o755)
            built[name] = destination
            log("helper %s: %s (%.1f MB)" % (name, destination,
                                             destination.stat().st_size / 1e6))
        return built

    # -------------------------------------------------------------- packaging
    def app_identity(self):
        import plistlib
        path = self.app_path / "Info.plist"
        if not path.is_file():
            return {}
        with open(path, "rb") as handle:
            return plistlib.load(handle)

    def ipa_path(self):
        configured = os.environ.get("VG_IPA_NAME")
        if configured:
            return self.out / configured
        identity = self.app_identity()
        name = identity.get("CFBundleDisplayName") or identity.get("CFBundleName") or "app"
        name = re.sub(r"[^A-Za-z0-9._-]+", "", name) or "app"
        return self.out / (name + "-armv7.ipa")

    def package_deb(self, helpers):
        """Build a rootful .deb: the app plus setuid helper binaries."""
        stage = self.out / "deb-stage"
        if stage.exists():
            shutil.rmtree(stage)
        data = stage / "data"
        application = data / "Applications/Telegram.app"
        application.parent.mkdir(parents=True)
        shutil.copytree(self.app_path, application, symlinks=True)
        libexec = data / "usr/libexec"
        libexec.mkdir(parents=True)
        installed = {"FuckDPID": "fuckdpid", "PkgInstallD": "pkginstalld"}
        for name, filename in installed.items():
            helper = helpers.get(name)
            if helper is None or not helper.is_file():
                raise BuildError("missing helper for deb: " + name)
            destination = libexec / filename
            shutil.copy2(helper, destination)
            os.chmod(destination, 0o4755)
        debian = stage / "DEBIAN"
        debian.mkdir()
        info = self.app_identity()
        bundle_id = info.get("CFBundleIdentifier", "com.example.legacygram")
        package_name = re.sub(r"[^a-z0-9.+-]", "", bundle_id.lower()) or "legacygram"
        display = info.get("CFBundleDisplayName") or info.get("CFBundleName") or "LegacyGram"
        version = "%s-%s" % (info.get("CFBundleShortVersionString", "0.0.0"),
                             info.get("CFBundleVersion", "0"))
        control = """Package: %s
Name: %s
Version: %s
Architecture: iphoneos-arm
Description: Telegram client for iOS 6 with FuckDPI and ShitDownloader
Maintainer: Local build
Author: Local build
Section: Applications
Depends: firmware (>= 6.0), uikittools
""" % (package_name, display, version)
        (debian / "control").write_text(control)
        postinst = """#!/bin/sh
set -e
chmod 4755 /usr/libexec/fuckdpid
chmod 4755 /usr/libexec/pkginstalld
if [ -x /usr/bin/uicache ]; then
    uicache -p /Applications/Telegram.app || true
fi
killall -9 SpringBoard 2>/dev/null || true
exit 0
"""
        (debian / "postinst").write_text(postinst)
        os.chmod(debian / "postinst", 0o755)
        (stage / "debian-binary").write_text("2.0\n")
        archive = self.out / os.environ.get(
            "VG_DEB_NAME", package_name + "_" + version + "_iphoneos-arm.deb")
        import tarfile
        import io
        def make_tar(name, source):
            buffer = io.BytesIO()
            with tarfile.open(fileobj=buffer, mode="w:gz", format=tarfile.GNU_FORMAT) as tar:
                for path in sorted(source.rglob("*")):
                    arcname = path.relative_to(source.parent if source.name == "data" else stage)
                    info = tar.gettarinfo(str(path), arcname=str(arcname))
                    info.uid = 0
                    info.gid = 0
                    info.uname = "root"
                    info.gname = "root"
                    if path.is_file():
                        with open(path, "rb") as handle:
                            tar.addfile(info, handle)
                    else:
                        tar.addfile(info)
            return buffer.getvalue()
        control_tar = io.BytesIO()
        with tarfile.open(fileobj=control_tar, mode="w:gz", format=tarfile.GNU_FORMAT) as tar:
            for path in sorted(debian.rglob("*")):
                info = tar.gettarinfo(str(path), arcname=str(path.relative_to(stage)))
                info.uid = 0
                info.gid = 0
                tar.addfile(info, open(path, "rb") if path.is_file() else None)
        data_tar = io.BytesIO()
        with tarfile.open(fileobj=data_tar, mode="w:gz", format=tarfile.GNU_FORMAT) as tar:
            for path in sorted(data.rglob("*")):
                info = tar.gettarinfo(str(path), arcname=str(path.relative_to(data)))
                info.uid = 0
                info.gid = 0
                info.uname = "root"
                info.gname = "root"
                if path.is_file():
                    with open(path, "rb") as handle:
                        tar.addfile(info, handle)
                else:
                    tar.addfile(info)
        import subprocess as _subprocess
        if archive.exists():
            archive.unlink()
        # ar archive with the three deb members in order.
        temp = self.out / "deb-ar"
        if temp.exists():
            shutil.rmtree(temp)
        temp.mkdir()
        (temp / "debian-binary").write_bytes(b"2.0\n")
        (temp / "control.tar.gz").write_bytes(control_tar.getvalue())
        (temp / "data.tar.gz").write_bytes(data_tar.getvalue())
        command = [str(self.toolchain / "bin/llvm-ar"), "rc", str(archive),
                   str(temp / "debian-binary"), str(temp / "control.tar.gz"),
                   str(temp / "data.tar.gz")]
        result = _subprocess.run(command, stdout=subprocess.PIPE,
                                 stderr=subprocess.STDOUT, text=True)
        if result.returncode != 0:
            raise BuildError("ar failed for deb: " + result.stdout)
        shutil.rmtree(temp)
        log("DEB: %s (%.1f MB)" % (archive, archive.stat().st_size / 1e6))
        return archive

    # ---------------------------------------------------------------- verify
    def verify(self, executable, ipa):
        import plistlib
        objdump = self.toolchain / "bin/llvm-objdump"
        nm = self.toolchain / "bin/llvm-nm"
        problems = []
        code, text = run_command([str(objdump), "--macho", "--private-headers", str(executable)])
        if code != 0:
            problems.append("objdump failed")
        if "LC_VERSION_MIN_IPHONEOS" not in text or "version 6.0" not in text:
            problems.append("deployment target is not iOS 6.0")
        if "LC_LOAD_DYLIB" not in text:
            problems.append("no load commands")
        dylibs = []
        code, text = run_command([str(objdump), "--macho", "--dylibs-used", str(executable)])
        for line in text.splitlines():
            if line.strip().startswith("/"):
                dylibs.append(line.strip())
        needed = ["Foundation.framework", "UIKit.framework", "libc++.1.dylib",
                  "libSystem.B.dylib"]
        for name in needed:
            if not any(name in dylib for dylib in dylibs):
                problems.append("missing dylib: " + name)
        code, text = run_command([str(nm), str(executable)])
        if "_main" not in text:
            problems.append("no _main symbol")
        for symbol in ("OBJC_CLASS_$_TGTelegraph", "OBJC_CLASS_$_TGAppDelegate",
                       "OBJC_CLASS_$_TGRouteCoordinator",
                       "OBJC_CLASS_$_TGComponentsController",
                       "OBJC_CLASS_$_TGPackageInstaller",
                       "OBJC_CLASS_$_TGWatchController"):
            if symbol not in text:
                problems.append("missing class symbol: " + symbol)
        if executable.stat().st_size < 10 * 1024 * 1024:
            problems.append("executable is suspiciously small")
        info = {}
        try:
            with open(self.app_path / "Info.plist", "rb") as handle:
                info = plistlib.load(handle)
        except Exception as error:
            problems.append("Info.plist unreadable: %s" % error)
        for key in ("CFBundleIdentifier", "CFBundleExecutable", "CFBundleVersion",
                    "MinimumOSVersion"):
            if key not in info:
                problems.append("Info.plist missing " + key)
        import zipfile
        try:
            with zipfile.ZipFile(ipa) as archive:
                names = archive.namelist()
                if "Payload/Telegram.app/Telegram" not in names:
                    problems.append("IPA has no Payload/Telegram.app/Telegram")
                if "Payload/Telegram.app/Info.plist" not in names:
                    problems.append("IPA has no Info.plist")
        except Exception as error:
            problems.append("IPA unreadable: %s" % error)
        report = {
            "executable": str(executable),
            "size": executable.stat().st_size,
            "dylibs": dylibs,
            "info": {k: info.get(k) for k in (
                "CFBundleIdentifier", "CFBundleExecutable", "CFBundleName",
                "CFBundleDisplayName", "CFBundleShortVersionString",
                "CFBundleVersion", "MinimumOSVersion")},
            "problems": problems,
        }
        (self.out / "verify.json").write_text(json.dumps(report, indent=2) + "\n")
        log(json.dumps(report, indent=2))
        if problems:
            raise BuildError("verification failed: %s" % "; ".join(problems))
        log("verification passed")


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--root", default=str(DEFAULT_ROOT),
                        help="source tree (default: %(default)s)")
    parser.add_argument("--out", default=str(DEFAULT_OUT),
                        help="output directory (default: %(default)s)")
    parser.add_argument("--sdk", default=str(DEFAULT_SDK),
                        help="iPhoneOS6.1.sdk path (default: %(default)s)")
    parser.add_argument("--theos", default=str(DEFAULT_THEOS))
    parser.add_argument("--link-sdk", default=os.environ.get("VG_LINK_SDK"),
                        help="thinned SDK used only for linking (default: auto)")
    parser.add_argument("--jobs", type=int, default=min(6, os.cpu_count() or 4))
    parser.add_argument("--force", action="store_true", help="rebuild every object")
    parser.add_argument("--stage", default="all",
                        choices=["graph", "libs", "core", "app", "link", "package",
                                 "helpers", "deb", "verify", "all"])
    parser.add_argument("--with-legacydatabase", action="store_true",
                        help="also build the unused LegacyDatabase archive")
    args = parser.parse_args()

    builder = Builder(args.root, args.out, args.sdk, args.theos, args.jobs,
                      args.force, args.link_sdk)
    try:
        if args.stage == "graph":
            for target in builder.graph["targets"]:
                print(target["name"], target["product"])
            return 0
        builder.check_inputs()
        log("root: %s" % builder.root)
        log("out:  %s" % builder.out)
        log("sdk:  %s" % builder.sdk)
        builder.build_header_maps()

        libraries = {}
        if args.stage in ("libs", "all"):
            for name, output in LIBRARY_TARGETS.items():
                libraries[name] = builder.build_library(name, output)
            if args.with_legacydatabase:
                builder.build_legacy_database()
        # TgVoipWebrtcIOS6 only exists in the Twelve base; LegacyGram uses the
        # libtgvoip archive instead, so the stage is skipped when absent.
        if args.stage == "core":
            builder.build_tgvoip_core()

        if args.stage in ("app", "all", "link", "package", "verify"):
            for name, output in LIBRARY_TARGETS.items():
                if not (builder.products / output).is_file():
                    raise BuildError("missing archive %s; run --stage libs first" % output)
            built = builder.out / "build/Telegram"
            need_link = args.stage in ("app", "all", "link") or not built.is_file()
            if need_link:
                app_sources, missing = builder.app_sources()
                log("application sources: %d (%d dangling references skipped)"
                    % (len(app_sources), len(missing)))
                builder.compile_target("Telegraph", app_sources, "Telegraph")
                executable = builder.link_application(app_sources)
            else:
                executable = built

        helpers = {}
        if args.stage in ("helpers", "deb", "all"):
            helpers = builder.build_helpers()

        if args.stage in ("package", "all", "verify", "deb"):
            ipa = builder.ipa_path()
            if args.stage in ("package", "all") or not ipa.is_file() or \
                    not builder.app_path.is_dir():
                builder.package_app()
                executable = builder.app_path / "Telegram"
                ipa = builder.sign_and_package()
            builder.verify(builder.app_path / "Telegram", ipa)
        if args.stage in ("deb", "all"):
            if not helpers:
                helpers = builder.build_helpers()
            builder.package_deb(helpers)
        log("done")
        return 0
    except BuildError as error:
        log("ERROR: %s" % error)
        return 1
    except KeyboardInterrupt:
        return 130


if __name__ == "__main__":
    sys.exit(main())
