#!/bin/sh
# Lint and tests. Needs luajit and luacheck (brew install luajit luarocks;
# luarocks --lua-dir="$(brew --prefix luajit)" --lua-version=5.1 install --local luacheck).
set -e
cd "$(dirname "$0")"
eval "$(luarocks --lua-dir="$(brew --prefix luajit)" --lua-version=5.1 path)"
luajit "$(ls -d ~/.luarocks/lib/luarocks/rocks-5.1/luacheck/*/bin/luacheck | head -1)" . --no-color -q
luajit tests/run.lua
