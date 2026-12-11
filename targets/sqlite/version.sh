#!/usr/bin/env bash
# resolve the newest sqlite release from sqlite.org's download page and print outputs for GITHUB_OUTPUT;
# needs GH_TOKEN and GITHUB_REPOSITORY
set -euo pipefail
line=$(curl -fsSL --connect-timeout 20 --retry 4 --retry-all-errors https://www.sqlite.org/download.html |
  grep -oE 'PRODUCT,[0-9]+\.[0-9]+\.[0-9]+,[0-9]{4}/sqlite-autoconf-[0-9]+\.tar\.gz,[0-9]+,[0-9a-f]{64}' | head -1)
IFS=, read -r _ sqlite _ _ _ <<< "$line"
[[ $sqlite =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "sqlite.org gave the version '$sqlite'" >&2; exit 1; }

base=sqlite-$sqlite-d5.$(date -u +%Y%m%d)
n=$(gh api "repos/$GITHUB_REPOSITORY/git/matching-refs/tags/$base." --jq length)
version=$base.$((n + 1))
echo "sqlite=$sqlite"
echo "version=$version"
echo "tag=$version"
