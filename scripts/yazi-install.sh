#!/bin/bash

echo Updating rustc toolchain
rustup update stable

echo Installing yazi
cargo install --locked yazi-fm yazi-cli

echo Installing trash-cli
sudo dnf install -y trash-cli
