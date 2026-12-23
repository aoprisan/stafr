# Blood 0.0.20 is pinned in workspace.blood.
set shell := ["bash", "-euo", "pipefail", "-c"]
export PATH := env("HOME") + "/.blood/bin:" + env("PATH")

default:
    @just --list

check:
    blood check --all-errors

test:
    blood test

# Naming the packages leaves out advice about dependencies.
lint:
    blood lint stafr editor

build:
    mkdir -p bin
    blood build editor.main -o bin/stafr --release

run FILE: build
    ./bin/stafr {{quote(FILE)}}

gate: check lint test build
