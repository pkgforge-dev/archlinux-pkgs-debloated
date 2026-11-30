#!/bin/sh

set -e

sed -i -e 's|-O2|-Os|' /etc/makepkg.conf

get-pkgbuild

cp -rv ./aux/gtk4 "$BUILD_DIR"/gtk4-patches
cd "$BUILD_DIR"

# debloat package, remove vulkan renderer, remove linking to broadway and cloudproviders
sed -i \
	-e '/broadway/d'        \
	-e '/sysprof=/d'        \
	-e '/cloudproviders=/d' \
	-e '/libcups/d'         \
	-e '/libcolord/d'       \
	-e 's/-D colord=enabled/-D colord=disabled -D print-cups=disabled -D media-gstreamer=disabled -D vulkan=disabled -D build-testsuite=false/' \
	"$PKGBUILD"

# Per-monitor fractional scaling on X11 through the DPI RandR output property,
# from https://github.com/dec05eba/gtk (commits 8ac3c6c and d8d96d1).
#
# GDK reads the scale of each monitor from the output's DPI property (96 means
# 1x, 144 means 1.5x), follows changes at runtime and resizes windows by the
# new scale once a move/resize with the pointer is finished.
intercept-prepare <<'BODY'
	for _p in gtk4-x11-dpi-randr gtk4-x11-dpi-randr-resize; do
		echo "Applying $_p.patch..."
		patch -Np1 -i "$BUILD_DIR"/gtk4-patches/"$_p".patch || {
			>&2 echo "Failed to apply $_p.patch!"
			return 1
		}
	done
BODY

cat "$PKGBUILD"

# Do not build if version does not match with upstream
if check-upstream-version; then
	makepkg -fs --noconfirm --skippgpcheck
else
	exit 0
fi

ls -la
rm -fv ./*-docs-*.pkg.tar.* ./*-debug-*.pkg.tar.* ./*-demos-*.pkg.tar.*
mv -v ./"$PACKAGE"-*.pkg.tar.zst ../"$PACKAGE"-mini-"$ARCH".pkg.tar.zst

echo "All done!"
