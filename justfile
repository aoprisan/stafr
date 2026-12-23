# Blood 0.0.20 is pinned in workspace.blood. During Phase 0 the only package is `spike`.
set shell := ["bash", "-euo", "pipefail", "-c"]
export PATH := env("HOME") + "/.blood/bin:" + env("PATH")

default:
    @just --list

check:
    blood check --all-errors

test:
    blood test

# Naming the package leaves out advice about dependencies.
lint:
    blood lint spike

build:
    mkdir -p bin
    blood build spike.main -o bin/spike --release

run: build
    ./bin/spike

# Draw times. Run on an idle machine.
bench: build
    ./bin/spike bench

gate: check lint test build
