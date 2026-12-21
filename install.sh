#!/bin/sh
# Pasang dzeckc 1.0 dari sumber (butuh Rust/cargo dan cc).
set -e
cd "$(dirname "$0")"
cargo build --release --manifest-path Cargo.toml
mkdir -p "$HOME/.local/bin"
cp target/release/dzeckc "$HOME/.local/bin/dzeckc"
echo "OK: dzeckc terpasang di $HOME/.local/bin/dzeckc"
"$HOME/.local/bin/dzeckc" --version
