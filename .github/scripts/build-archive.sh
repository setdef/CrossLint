#!/usr/bin/env bash
# Builds the app with Fledge on this computer and packs it as
# OUTPUT_DIR/crosslint-VERSION-PLATFORM.tar.gz, or .zip on Windows.
#
#   build-archive.sh PLATFORM OUTPUT_DIR
#
# PLATFORM is macos-aarch64, linux-x86_64, or windows-x86_64. Run it from a
# fresh checkout, with the Ruby and tools mise.toml pins on PATH: Fledge
# packs the whole project folder, so a folder that ran the tests would
# carry coverage/ into the archive. The script refuses to build when the
# folder holds a file Git doesn't track, ignored or not, and lists them.
# The bundle goes outside the checkout for the same reason, unless
# BUNDLE_PATH says where. A tracked file may be changed, as set-version.sh
# changes the files that hold the version in a tag's run. After that
# check, tasks/release_gems.rb fetches the files of the gems that only a
# GitHub release holds, for the platform this computer runs, into
# vendor/cache, which Fledge leaves out of the app, Bundler installs the
# gems, and rake build installs the packages each built-in plugin runs with
# (rake packages), which the app then carries, and lists them in the
# archive's notices and SBOM. Where the precompiled file of one of those
# gems has no extension for the Ruby of Fledge's runtime, rake build has
# Fledge compile the gem's source gem instead
# (tasks/source_builds.rb), which needs Rust (mise.rust.toml) and
# libclang. It stamps the app with the commit Git has
# checked out and with PLATFORM, which `crosslint --version` prints.

set -eu

platform=${1:?usage: build-archive.sh PLATFORM OUTPUT_DIR}
output=${2:?usage: build-archive.sh PLATFORM OUTPUT_DIR}
case "$platform" in
  macos-aarch64 | linux-x86_64) extension=tar.gz ;;
  windows-x86_64) extension=zip ;;
  *) echo "build-archive.sh: unknown platform $platform" >&2; exit 2 ;;
esac

root=$(cd "$(dirname "$0")/../.." && pwd)
version=$("$root/.github/scripts/spec-version.sh")
cd "$root"

found=$(git ls-files --others --directory)
if [ -n "$found" ]; then
  echo "build-archive.sh: $root is not a fresh checkout; it holds files Git doesn't track:" >&2
  printf '%s\n' "$found" >&2
  exit 1
fi

export BUNDLE_WITHOUT=${BUNDLE_WITHOUT:-check}
export BUNDLE_PATH=${BUNDLE_PATH:-${TMPDIR:-/tmp}/crosslint-bundle}
ruby tasks/release_gems.rb
bundle install --no-cache
bundle exec rake "build[$platform]"

set -- build/dist/*."$extension"
if [ "$#" -ne 1 ] || [ ! -f "$1" ]; then
  echo "build-archive.sh: expected one build/dist/*.$extension, found: $*" >&2
  exit 1
fi

mkdir -p "$output"
name="crosslint-$version-$platform.$extension"
cp "$1" "$output/$name"
echo "build-archive.sh: wrote $output/$name"
