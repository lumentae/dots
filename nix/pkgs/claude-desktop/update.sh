#!/usr/bin/env bash
# Bump package.nix to the latest Claude Desktop in Anthropic's apt repo.
# Adapted from nixpkgs PR #587988 (that one relies on update-source-version,
# which only works inside a nixpkgs checkout).
set -euo pipefail

cd "$(dirname "$0")"
repo=https://downloads.claude.ai/claude-desktop/apt/stable/dists/stable/main

latest() {
  curl -fsSL "$repo/binary-$1/Packages" \
    | awk '
        /^Package: / { pkg = ($2 == "claude-desktop") }
        pkg && /^Version: / { v = $2 }
        pkg && /^SHA256: / { print v, $2 }
      ' \
    | sort -V \
    | tail -n1
}

read -r version amd64Hash < <(latest amd64)
read -r arm64Version arm64Hash < <(latest arm64)

if [[ "$version" != "$arm64Version" ]]; then
  echo "amd64 ($version) and arm64 ($arm64Version) versions differ, not updating" >&2
  exit 1
fi

current=$(sed -n 's/^  version = "\(.*\)";$/\1/p' package.nix)
if [[ "$current" == "$version" ]]; then
  echo "Already at $version"
  exit 0
fi

sri() { nix hash convert --hash-algo sha256 --to sri "$1"; }
amd64Sri=$(sri "$amd64Hash")
arm64Sri=$(sri "$arm64Hash")

# Hashes are on the line after each arch = "...";
sed -i \
  -e "s|^  version = \".*\";$|  version = \"$version\";|" \
  -e "/arch = \"amd64\";/{n;s|hash = \".*\";|hash = \"$amd64Sri\";|}" \
  -e "/arch = \"arm64\";/{n;s|hash = \".*\";|hash = \"$arm64Sri\";|}" \
  package.nix

echo "Updated claude-desktop $current -> $version"
