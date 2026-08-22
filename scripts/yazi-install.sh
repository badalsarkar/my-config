#!/bin/bash

echo Installing yazi
cargo install --locked yazi-fm yazi-cli

echo Installing trash-cli
sudo dnf install -y trash-cli
