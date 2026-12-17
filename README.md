# spinel-build

[![ci](
  <https://github.com/eggplants/spinel-build/actions/workflows/ci.yml/badge.svg>
)](
  <https://github.com/eggplants/spinel-build/actions/workflows/ci.yml>
) [![release](
  <https://github.com/eggplants/spinel-build/actions/workflows/release.yml/badge.svg>
)](
  <https://github.com/eggplants/spinel-build/actions/workflows/release.yml>
) [![GitHub Release (stable)](
  <https://img.shields.io/github/v/release/eggplants/spinel-build?label=stable>
)](
  <https://github.com/eggplants/spinel-build/releases?q=prerelease%3Afalse&expanded=true>
) [![GitHub Release (nightly)](
  <https://img.shields.io/github/v/release/eggplants/spinel-build?include_prereleases&label=nightly>
)](
  <https://github.com/eggplants/spinel-build/releases?q=prerelease%3Atrue&expanded=true>
)

Prebuilt [Spinel](https://github.com/matz/spinel)

## Prerequisites

```sh
# Debian/Ubuntu
sudo apt-get install build-essential libssl-dev zlib1g-dev libffi-dev libsqlite3-dev

# Alpine
apk add build-base openssl-dev openssl-libs-static zlib-dev zlib-static \
  libffi-dev sqlite-dev sqlite-static

# macOS
xcode-select --install
brew install openssl@3

# Windows (MSYS2 UCRT64)
pacman -S mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-zlib mingw-w64-ucrt-x86_64-sqlite3

# Termux
pkg install clang libandroid-execinfo libandroid-spawn libcrypt libsqlite
```

## Install

```sh
# via mise
mise use -g github:eggplants/spinel-build
# for pre-release
mise use -g 'github:eggplants/spinel-build[prerelease=true]'

# via gh
gh release download -R eggplants/spinel-build -p '*-x86_64-linux-gnu.tar.gz' -O spinel.tar.gz
mkdir -p ~/.local/spinel && tar -xzf spinel.tar.gz -C ~/.local/spinel --strip-components=1
export PATH="$HOME/.local/spinel/bin:$PATH"

# via docker
docker pull ghcr.io/eggplants/spinel
```

## Usage

See [docs/spin.md](https://github.com/matz/spinel/blob/master/docs/spin.md) for details.

### `spinel`

```sh
spinel --version
echo 'puts "Hello world!"' > app.rb
spinel app.rb --link -static
./app
```

### `spin`

```sh
spin --version
spin new myapp && cd myapp
spin run
spin build && ./build/bin/myapp
```

### Docker

```sh
docker run --rm -v "$PWD:/work" ghcr.io/eggplants/spinel spin new myapp

echo 'puts "Hello world!"' > app.rb
docker run --rm -v "$PWD:/work" ghcr.io/eggplants/spinel spinel app.rb --link -static
```

### Multi-stage build

```dockerfile
FROM ghcr.io/eggplants/spinel AS build
COPY app.rb .
RUN spinel app.rb --link -static

FROM scratch
COPY --from=build /work/app /app
ENTRYPOINT ["/app"]
```

## Release

```sh
gh workflow run release.yml

# a tag, branch or commit
gh workflow run release.yml -f ref=2026.11.29
```

## License

[MIT](LICENSE)
