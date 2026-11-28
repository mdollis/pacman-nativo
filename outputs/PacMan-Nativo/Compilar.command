#!/bin/zsh
set -e
cd "${0:A:h}"
BUILD_CACHE=$(mktemp -d /tmp/pacman-build.XXXXXX)
trap 'rm -rf "$BUILD_CACHE"' EXIT
xcrun swiftc -O -assert-config Debug -target arm64-apple-macosx13.0 -module-cache-path "$BUILD_CACHE" -framework AppKit -framework SpriteKit -framework GameController -framework AVFoundation Fonte/Game.swift Fonte/App.swift Fonte/Tests.swift Fonte/main.swift -o Pac-Man.app/Contents/MacOS/PacMan
xattr -cr Pac-Man.app
codesign --force --sign - Pac-Man.app
Pac-Man.app/Contents/MacOS/PacMan --self-test
printf '\nAplicativo compilado: Pac-Man.app\n'
