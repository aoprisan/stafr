# Blood 0.0.20 is pinned in workspace.blood.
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

run FILE: build
    ./bin/stafr {{quote(FILE)}}

gate: check lint test build readme
