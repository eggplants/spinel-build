# spinel-build

[![ci](
  <https://github.com/eggplants/spinel-build/actions/workflows/ci.yml/badge.svg>
)](
  <https://github.com/eggplants/spinel-build/actions/workflows/ci.yml>
) [![release](
  <https://github.com/eggplants/spinel-build/actions/workflows/release.yml/badge.svg>
)](
  <https://github.com/eggplants/spinel-build/actions/workflows/release.yml>
) [![GitHub Release](
  <https://img.shields.io/github/v/release/eggplants/spinel-build?include_prereleases>
)](
  <https://github.com/eggplants/spinel-build/releases>
)

Prebuilt [Spinel](https://github.com/matz/spinel)

## Install

Spinel compiles through `cc`.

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
```

Then spinel itself:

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

```sh
spinel app.rb --link -static

# docker
docker run --rm -v "$PWD:/work" ghcr.io/eggplants/spinel spinel app.rb --link -static

# statically linked: runs on any Linux of the same arch
./app
```

## Release

```sh
gh workflow run release.yml

# a tag, branch or commit
gh workflow run release.yml -f ref=2026.11.29
```

## License

[MIT](LICENSE)
