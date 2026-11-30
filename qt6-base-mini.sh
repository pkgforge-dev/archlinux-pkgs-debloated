#!/bin/sh

set -e

sed -i -e 's|-O2|-Os|' /etc/makepkg.conf

get-pkgbuild

cp -rv ./aux/qt6-base "$BUILD_DIR"/qt6-base-patches
cd "$BUILD_DIR"

# debloat package, remove the line that enables icu support
sed -i \
	-e 's/-DCMAKE_BUILD_TYPE=RelWithDebInfo/-DCMAKE_BUILD_TYPE=MinSizeRel/' \
	-e 's/-DFEATURE_journald=ON/-DFEATURE_journald=OFF -DFEATURE_vnc=OFF/'  \
	-e '/-DFEATURE_libproxy=ON \\/a\    -DFEATURE_icu=OFF \\'               \
	"$PKGBUILD"

# Per-monitor fractional scaling on X11 through the DPI RandR output property,
# from https://github.com/dec05eba/qtbase (commits 88875e1 and f1f2aa1).
#
# The xcb platform plugin reads the scale of each screen from the output's DPI
# property (96 means 1x, 144 means 1.5x), follows changes at runtime and resizes
# windows by the new scale once a move/resize with the pointer is finished.
intercept-prepare <<'BODY'
	for _p in qt6-base-x11-dpi-randr qt6-base-x11-dpi-randr-resize; do
		echo "Applying $_p.patch..."
		patch -d "$_pkgfn" -Np1 -i "$BUILD_DIR"/qt6-base-patches/"$_p".patch || {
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
rm -fv ./*-docs-*.pkg.tar.* ./*-debug-*.pkg.tar.*
mv -v ./"$PACKAGE"-*.pkg.tar.zst ../"$PACKAGE"-mini-"$ARCH".pkg.tar.zst
cd ..
# keep older name to not break existing CIs
cp -v ./"$PACKAGE"-mini-"$ARCH".pkg.tar.zst ./"$PACKAGE"-iculess-"$ARCH".pkg.tar.zst
echo "All done!"
