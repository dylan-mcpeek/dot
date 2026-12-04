#!/bin/bash
# Bootstrap a fresh container: editor, Rust, and TypeScript.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

# Install some bare necessities. Tree-sitter parsers need a C compiler and
# tree-sitter CLI 0.26+. vim.pack needs git. Neovim's config expects ripgrep.
sudo apt update
sudo apt install -y \
  neovim curl tmux git ca-certificates \
  build-essential tree-sitter-cli nodejs npm ripgrep

# Install grok
curl -fsSL https://x.ai/cli/install.sh | bash

# Rust toolchain, including the language server and formatters Neovim uses.
if [ ! -x "$HOME/.cargo/bin/rustup" ]; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
    | sh -s -- -y --component rust-analyzer,rustfmt,clippy
fi
# shellcheck disable=SC1091
. "$HOME/.cargo/env"
rustup component add rust-analyzer rustfmt clippy

# TypeScript language server. typescript-language-server needs TypeScript < 7.
export PATH="$HOME/.local/bin:$PATH"
if ! command -v typescript-language-server >/dev/null || ! command -v tsc >/dev/null; then
  npm install -g --prefix "$HOME/.local" 'typescript@>=5 <7' typescript-language-server
fi

# Interactive shells can see cargo and the npm prefix. Neovim also prepends
# these paths itself, so editing works even before the shell is restarted.
bashrc="$HOME/.bashrc"
touch "$bashrc"
if ! grep -q '.local/bin' "$bashrc"; then
  cat >> "$bashrc" << 'EOF'

if [ -d "$HOME/.local/bin" ] && [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    PATH="$HOME/.local/bin:$PATH"
fi
EOF
fi
if ! grep -q '.cargo/env' "$bashrc"; then
  printf '\n. "$HOME/.cargo/env"\n' >> "$bashrc"
fi

# Install Neovim plugins and compile tree-sitter parsers. The config is
# ~/.config/nvim and is expected to already be on disk.
if [ ! -f "$HOME/.config/nvim/init.lua" ]; then
  echo "missing $HOME/.config/nvim; copy the Neovim config before init" >&2
  exit 1
fi
nvim --headless "+qa"

parser_dir="$HOME/.local/share/nvim/site/parser"
for lang in rust typescript tsx javascript toml; do
  if [ ! -f "$parser_dir/$lang.so" ]; then
    echo "tree-sitter parser was not installed: $lang" >&2
    exit 1
  fi
done
