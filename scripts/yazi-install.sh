#!/bin/bash

echo Installing yazi
tmpdir=$(mktemp -d)
curl -sL "https://github.com/sxyazi/yazi/releases/latest/download/yazi-x86_64-unknown-linux-musl.zip" -o "$tmpdir/yazi.zip"
unzip -q "$tmpdir/yazi.zip" -d "$tmpdir"
mkdir -p ~/.local/bin
install -m 755 "$tmpdir"/yazi-*/yazi "$tmpdir"/yazi-*/ya ~/.local/bin/
rm -rf "$tmpdir"

echo Installing trash-cli
sudo dnf install -y trash-cli
