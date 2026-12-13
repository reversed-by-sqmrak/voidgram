# Builds PkgInstallD, the privileged half of ShitDownloader. Everything it needs
# is here, so a fresh clone builds it with nothing but Theos:
#
#     cd Modules/ShitDownloader && THEOS=~/theos make
#     cp .theos/obj/debug/PkgInstallD Bin/PkgInstallD
#
# Bin/PkgInstallD is what the Xcode project bundles. It has to be setuid root to
# run dpkg and to escape the app sandbox for MobileInstallation, which is why the
# .deb's postinst installs it to /usr/libexec — the app itself runs as mobile and
# cannot grant that.

TARGET = iphone:clang:latest:5.0
ARCHS = armv7

include $(THEOS)/makefiles/common.mk

TOOL_NAME = PkgInstallD

PkgInstallD_FILES = pkginstall.m
PkgInstallD_CFLAGS = -Wall
PkgInstallD_LDFLAGS = -framework Foundation

# MobileInstallationInstall is gated on the caller's entitlements — without
# these it returns -1 whoever runs it.
PkgInstallD_CODESIGN_FLAGS = -Sentitlements.plist

include $(THEOS)/makefiles/tool.mk
