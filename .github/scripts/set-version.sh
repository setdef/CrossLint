#!/usr/bin/env bash
# Writes VERSION into each file of this checkout that holds CrossLint's
# version: the version line of crosslint.usage.kdl, which the app prints
# and the gemspec reads; the cross_lint lines of Gemfile.lock, since a
# frozen bundle refuses a lockfile whose version isn't the gemspec's; and
# the version line of docs/reference/cli.md, as usage generates it from
# crosslint.usage.kdl. It checks every file before it changes one, so it
# changes all three or none.
#
#   set-version.sh VERSION
#
# VERSION is three plain numbers, such as 0.5.0. CI runs it in a tag's
# run, with the tag's version, before it builds, and Cutter's record step
# runs it on trunk, with the version it released.

set -eu

version=${1-}
if ! [[ "$version" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
  echo "set-version.sh: '$version' is not a version of three plain numbers, such as 0.5.0" >&2
  exit 1
fi

cd "$(dirname "$0")/../.."

usage='^version "[^"]*"$'
lock='^( +)cross_lint \([^)]*\)$'
reference='^- \*\*Version:\*\* .*$'

# Stops, naming FILE, unless it has as many lines matching PATTERN as
# WANT allows: exactly 1, or 1+ for one or more.
expect() {
  local file=$1 pattern=$2 want=$3 found
  found=$(grep -cE "$pattern" "$file" || true)
  case "$want:$found" in
    1:1) ;;
    1+:0) echo "set-version.sh: $file has no line that gives the version" >&2; exit 1 ;;
    1+:*) ;;
    *) echo "set-version.sh: $file has no single line that gives the version" >&2; exit 1 ;;
  esac
}

# Rewrites FILE with the sed script, through a file beside it, which
# GNU's sed and BSD's both do the same way.
rewrite() {
  sed -E "$2" "$1" > "$1.set-version"
  mv "$1.set-version" "$1"
}

expect crosslint.usage.kdl "$usage" 1
expect Gemfile.lock "$lock" 1+
expect docs/reference/cli.md "$reference" 1

rewrite crosslint.usage.kdl "s/$usage/version \"$version\"/"
rewrite Gemfile.lock "s/$lock/\\1cross_lint ($version)/"
rewrite docs/reference/cli.md "s/$reference/- **Version:** $version/"

echo "set-version.sh: wrote $version into crosslint.usage.kdl, Gemfile.lock, and docs/reference/cli.md"
