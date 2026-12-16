#!/bin/sh
set -eu

SRC=$1
mkdir -p "$2"
OUT=$(cd "$2" && pwd)
NAME=$3
LINK=$4
PREFIX=${PREFIX:-/opt/spinel}
JOBS=$(getconf _NPROCESSORS_ONLN 2>/dev/null || nproc)

if [ "${OS:-}" = Windows_NT ]; then WINDOWS=1; else WINDOWS=; fi

case "$LINK" in
  static) MAKE_LINK="PLATFORM_LIBS=-static SPINEL_LDFLAGS=-static" ;;
  dynamic) MAKE_LINK= ;;
  *) echo "usage: $0 SOURCE_TARBALL OUTDIR NAME static|dynamic" >&2; exit 2 ;;
esac

# Spinel's probe for OpenSSL compiles sp_openssl.c without win32.mk's
# PLATFORM_FLAGS, so on Windows it misses lib/win32's <fcntl.h> and fails,
# and the package drops out. Its own rule compiles it with them.
if [ -n "$WINDOWS" ]; then
  MAKE_LINK="$MAKE_LINK OPENSSL_AVAILABLE=yes"
fi

say() { printf '\n==> %s\n' "$*"; }

say "unpack $SRC"
rm -rf /tmp/spinel-build && mkdir -p /tmp/spinel-build
tar -C /tmp/spinel-build -xJf "$SRC"
cd /tmp/spinel-build/spinel-*

if [ -n "$WINDOWS" ]; then
  # A Windows program links statically, with spinel's -lws2_32 -lbcrypt
  # ahead of openssl.rb's -lssl -lcrypto: libcrypto's calls into them and
  # into crypt32 stay unresolved. Names an ffi_lib adds go after -lcrypto,
  # in order; these are libcrypto.pc's Libs.private.
  say "patch packages/openssl/openssl.rb"
  rb=packages/openssl/openssl.rb
  anchor='    ffi_lib "crypto"'
  if [ "$(grep -cxF "$anchor" "$rb")" != 1 ]; then
    echo "$rb: no single line '$anchor' to add the Windows libraries after" >&2
    exit 1
  fi
  awk -v anchor="$anchor" '{ print } $0 == anchor {
    n = split("ws2_32 gdi32 crypt32 bcrypt", libs, " ")
    for (i = 1; i <= n; i++) printf "    ffi_lib \"%s\"\n", libs[i]
  }' "$rb" > "$rb.tmp"
  mv "$rb.tmp" "$rb"
  grep -A4 -xF "$anchor" "$rb"
fi

say "make all"
# shellcheck disable=SC2086
if ! make -j"$JOBS" NO_CCACHE=1 $MAKE_LINK all >/tmp/make.log 2>&1; then
  tail -80 /tmp/make.log
  exit 1
fi

# The optional packages drop out of the build silently when their probe
# fails; a published tree must have all of them.
say "check optional packages"
[ -f packages/openssl/sp_openssl.o ] || { echo "missing: packages/openssl/sp_openssl.o" >&2; exit 1; }
missing=
for f in packages/ffi/sp_ffi.o \
         packages/sqlite3/build/cext/sqlite3_native.a \
         packages/racc/build/cext/cparse.a; do
  [ -f "$f" ] || missing="$missing $f"
done
if [ -n "$missing" ] && [ -n "$WINDOWS" ]; then
  echo "not built on Windows:$missing"
elif [ -n "$missing" ]; then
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

"$PREFIX/lib/spinel/spinel" --version

say "pack $NAME"
rm -rf /tmp/spinel-pack && mkdir -p /tmp/spinel-pack
cd /tmp/spinel-pack
if [ -n "$WINDOWS" ]; then
  # no symlinks: spinel.exe finds lib/ beside itself
  cp -a "$PREFIX/lib/spinel" "$NAME"
  for f in "$PREFIX"/bin/spinel-*; do
    [ -e "$NAME/${f##*/}" ] || cp "$f" "$NAME/"
  done
  zip -qr "$OUT/$NAME.zip" "$NAME"
else
  cp -a "$PREFIX" "$NAME"
  tar -czf "$OUT/$NAME.tar.gz" "$NAME"
fi
ls -l "$OUT"
