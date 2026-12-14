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

Prebuilt [Spinel](https://github.com/matz/spinel), the Ruby AOT compiler: a
multi-arch Docker image and toolchains for Linux and macOS (x86_64, aarch64),
and Windows (x86_64, experimental).

## Install

Spinel compiles through a C compiler, so install `build-essential`
(Debian/Ubuntu), `build-base` (Alpine), the Xcode Command Line Tools (macOS) or
MSYS2's `mingw-w64-ucrt-x86_64-gcc` (Windows) as well.

```sh
# via docker
docker pull ghcr.io/eggplants/spinel

# via mise
mise use -g github:eggplants/spinel-build
# for pre-release
mise use -g 'github:eggplants/spinel-build[prerelease=true]'

# via gh
gh release download -R eggplants/spinel-build -p '*-x86_64-linux-gnu.tar.gz' -O spinel.tar.gz
mkdir -p ~/.local/spinel && tar -xzf spinel.tar.gz -C ~/.local/spinel --strip-components=1
export PATH="$HOME/.local/spinel/bin:$PATH"
```

## Usage

```sh
docker run --rm -v "$PWD:/work" ghcr.io/eggplants/spinel spinel app.rb --link -static
./app  # statically linked: runs on any Linux of the same arch
```

## Release

```sh
gh workflow run release.yml

# a tag, branch or commit
gh workflow run release.yml -f ref=2026.11.29
```

## License

[MIT](LICENSE)
