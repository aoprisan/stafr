# Blood 0.0.22 is pinned in workspace.blood.
set shell := ["bash", "-euo", "pipefail", "-c"]
export PATH := env("HOME") + "/.blood/bin:" + env("PATH")

default:
    @just --list

# Downloads the packages in package.lock. Needed once, and after the lock changes.
setup:
    blood pkg fetch

check:
    blood check --all-errors

test:
    blood test

# Naming the packages leaves out advice about dependencies.
lint:
    blood lint stafr editor example

build:
    mkdir -p bin
    blood build editor.main -o bin/stafr --release
    blood build example.main -o bin/example

# The README must show the example exactly as it is compiled.
readme:
    diff <(sed -n '/^```blood$/,/^```$/p' README.md | sed '1d;$d') example/main.blood

# The version must be the same everywhere.
version: build
    #!/usr/bin/env bash
    set -euo pipefail
    want=$(bin/stafr --version | sed 's/^stafr //')
    for file in {stafr,editor,example}/package.blood; do
        grep -qF "version: \"$want\"" "$file" || { echo "$file: not version $want"; exit 1; }
    done
    grep -qxF "## $want" CHANGELOG.md || { echo "CHANGELOG.md: no section for $want"; exit 1; }
    grep -qF "tag: \"v$want\"" README.md || { echo "README.md: not tag v$want"; exit 1; }

# Packs the program for a release, such as `just package linux-x86_64`.
# Builds for older processors and Linux systems too, so it differs from `just build`.
package PLATFORM:
    #!/usr/bin/env bash
    set -euo pipefail
    export BLOOD_CPU=generic
    case "$(uname -s)" in
        Linux) export BLOOD_CC="$PWD/tools/release-cc" ;;
        # The oldest macOS it runs on, and no hidden `._` files in the archive.
        Darwin) export MACOSX_DEPLOYMENT_TARGET=15.0 COPYFILE_DISABLE=1 ;;
    esac
    mkdir -p bin
    blood build editor.main -o bin/stafr --release
    name=stafr-$(bin/stafr --version | sed 's/^stafr //')-{{PLATFORM}}
    mkdir -p "dist/$name"
    cp -R bin/stafr LICENSE README.md CHANGELOG.md licenses "dist/$name/"
    tar -czf "dist/$name.tar.gz" -C dist "$name"

# Adds the macOS package to a draft release that CI made without it. Run it on a Mac, at the tag.
add-macos:
    #!/usr/bin/env bash
    set -euo pipefail
    [ "$(uname -sm)" = "Darwin arm64" ] || { echo "This needs a Mac with an Apple chip"; exit 1; }
    [ -z "$(git status --porcelain)" ] || { echo "There are uncommitted changes"; exit 1; }
    tag=$(git describe --tags --exact-match)
    just gate
    just package macos-arm64
    tools/draft-release "$tag" "dist/stafr-${tag#v}-macos-arm64.tar.gz"

run FILE: build
    ./bin/stafr {{quote(FILE)}}

gate: check lint test build readme version
