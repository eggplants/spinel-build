#!/bin/sh
set -eu

if [ $# -ge 1 ]; then
  PATH="$1:$PATH"
  export PATH
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"

fail() { echo "FAIL: $*" >&2; exit 1; }

check() { # name expected-output
  name=$1 expected=$2
  spinel "$name.rb" -o "$name" || fail "$name: compile"
  actual=$(./"$name") || fail "$name: run"
  [ "$actual" = "$expected" ] || fail "$name: expected [$expected], got [$actual]"
  echo "ok: $name"
}

spinel --version

cat > hello.rb <<'RUBY'
def fib(n)
  n < 2 ? n : fib(n - 1) + fib(n - 2)
end
puts fib(20)
RUBY
check hello 6765

cat > json.rb <<'RUBY'
require "json"
puts JSON.generate({ "a" => [1, 2, 3] })
puts JSON.parse('{"x": 42}')["x"]
RUBY
check json '{"a":[1,2,3]}
42'

# packages that link system libraries: zlib (-lz), openssl (-lssl -lcrypto)
cat > zlib.rb <<'RUBY'
require "zlib"
s = "spinel " * 100
puts Zlib::Inflate.inflate(Zlib::Deflate.deflate(s)) == s
puts Zlib.crc32("hello")
RUBY
check zlib 'true
907060870'

# NIST SP 800-38A F.5.1, first block
cat > openssl.rb <<'RUBY'
require "openssl"
c = OpenSSL::Cipher.new("aes-128-ctr")
c.encrypt
c.key = ["2b7e151628aed2a6abf7158809cf4f3c"].pack("H*")
c.iv = ["f0f1f2f3f4f5f6f7f8f9fafbfcfdfeff"].pack("H*")
puts (c.update(["6bc1bee22e409f96e93d7e117393172a"].pack("H*")) + c.final).unpack1("H*")
RUBY
if [ "${OS:-}" = Windows_NT ]; then
  echo "skip: openssl (optional on Windows)"
else
  check openssl 874d6191b620e3261bef6864990db6ce
fi

cat > thread.rb <<'RUBY'
t = Thread.new { 21 * 2 }
puts t.value
RUBY
check thread 42

cat > rescue.rb <<'RUBY'
begin
  raise ArgumentError, "boom"
rescue => e
  puts "#{e.class}: #{e.message}"
end
RUBY
check rescue 'ArgumentError: boom'

# A statically linked program: what a portable executable needs.
if [ "$(uname -s)" = Darwin ]; then
  echo "skip: hello-static (macOS has no static libc)"
elif [ "$(uname -o)" = Android ]; then
  echo "skip: hello-static (Termux has no static libc)"
else
  spinel hello.rb -o hello-static --link -static || fail "hello-static: compile"
  [ "$(./hello-static)" = 6765 ] || fail "hello-static: run"
  if command -v readelf >/dev/null 2>&1; then
    if readelf -l hello-static | grep -q INTERP; then fail "hello-static: not static"; fi
  fi
  echo "ok: hello-static"
fi

# spin, the project tool, end to end.
spin new smokeapp >/dev/null || fail "spin new"
(cd smokeapp && spin build >/dev/null) || fail "spin build"
[ -x smokeapp/build/bin/smokeapp ] || [ -x smokeapp/build/bin/smokeapp.exe ] || fail "spin build: no binary"
echo "ok: spin"

echo "all smoke tests passed"
