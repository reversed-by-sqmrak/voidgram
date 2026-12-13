# VoidGram build entry point.
#
# The canonical build is the Linux/legacy toolchain build in tools/build; the
# Xcode project is kept for building on macOS with Xcode 5.1. Outputs go to
# build/ (ignored by git).

.PHONY: all ipa deb libs app package verify helpers clean

all:
	@./tools/build/build.sh --stage all

ipa deb: all

libs:
	@./tools/build/build.sh --stage libs

app:
	@./tools/build/build.sh --stage app

package:
	@./tools/build/build.sh --stage package

verify:
	@./tools/build/build.sh --stage verify

helpers:
	@./tools/build/build.sh --stage helpers

clean:
	rm -rf build
