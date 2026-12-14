#!/bin/sh
set -eu

SRC=$1
OUT=$2
NAME=$3
LINK=$4
PREFIX=/opt/spinel
JOBS=$(nproc)

case "$LINK" in
  static) MAKE_LINK=PLATFORM_LIBS=-static ;;
  dynamic) MAKE_LINK= ;;
  *) echo "usage: $0 SOURCE_TARBALL OUTDIR NAME static|dynamic" >&2; exit 2 ;;
esac

say() { printf '\n==> %s\n' "$*"; }

say "unpack $SRC"
rm -rf /tmp/spinel-build && mkdir -p /tmp/spinel-build
tar -C /tmp/spinel-build -xJf "$SRC"
cd /tmp/spinel-build/spinel-*

say "make all"
# shellcheck disable=SC2086 # MAKE_LINK is one word or none
if ! make -j"$JOBS" NO_CCACHE=1 $MAKE_LINK all >/tmp/make.log 2>&1; then
  tail -80 /tmp/make.log
  exit 1
fi

# The optional packages drop out of the build silently when their probe
# fails; a published tree must have all of them.
say "check optional packages"
missing=
for f in packages/openssl/sp_openssl.o packages/ffi/sp_ffi.o \
         packages/sqlite3/build/cext/sqlite3_native.a \
         packages/racc/build/cext/cparse.a; do
  [ -f "$f" ] || missing="$missing $f"
done
if [ -n "$missing" ]; then
  echo "missing:$missing" >&2
  exit 1
fi

say "make install PREFIX=$PREFIX"
rm -rf "$PREFIX"
# shellcheck disable=SC2086
if ! make NO_CCACHE=1 $MAKE_LINK PREFIX="$PREFIX" install >/tmp/install.log 2>&1; then
  tail -60 /tmp/install.log
  exit 1
fi

if [ "$LINK" = static ]; then
  say "relink the spinel-compiled tools statically"
  sp="$PREFIX/lib/spinel/spinel"
  "$sp" -I build tools/spin.rb -o "$PREFIX/lib/spinel/spin" --link -static
  "$sp" tools/cext-build.rb -o "$PREFIX/lib/spinel/spinel-cext-build" --link -static
  for t in doctor reduce flatten diff bisect; do
    "$sp" "tools/$t.rb" -o "$PREFIX/bin/spinel-$t" --link -static
  done
fi

# make install links bin/ to lib/spinel with absolute paths; relative ones
# keep the tree working wherever it is unpacked (spinel finds its runtime
# from the resolved path of its own executable).
for l in "$PREFIX"/bin/*; do
  [ -L "$l" ] || continue
  target=$(readlink "$l")
  ln -sfn "../lib/spinel/${target##*/}" "$l"
done

say "executables"
find "$PREFIX" -type f -perm -100 > /tmp/executables
bad=
while IFS= read -r f; do
  head -c 4 "$f" | grep -q 'ELF' || continue
  if readelf -l "$f" 2>/dev/null | grep -q 'Requesting program interpreter'; then
    echo "dynamic: ${f#"$PREFIX"/}"
    bad="$bad ${f#"$PREFIX"/}"
  else
    echo "static:  ${f#"$PREFIX"/}"
  fi
done < /tmp/executables
if [ "$LINK" = static ] && [ -n "$bad" ]; then
  echo "dynamically linked:$bad" >&2
  exit 1
fi

"$PREFIX/bin/spinel" --version

say "pack $OUT/$NAME.tar.gz"
mkdir -p "$OUT" /tmp/spinel-pack
rm -rf "/tmp/spinel-pack/$NAME"
cp -a "$PREFIX" "/tmp/spinel-pack/$NAME"
tar -C /tmp/spinel-pack --owner=0 --group=0 --numeric-owner -czf "$OUT/$NAME.tar.gz" "$NAME"
ls -l "$OUT/$NAME.tar.gz"
