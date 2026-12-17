#!/bin/sh
# Gives a Windows job, after jdx/mise-action has installed mise.toml's
# Ruby and MSYS2 and exported their environment, the rest of what
# ruby/setup-ruby would give it:
#
# - TMPDIR, HOME, and MSYS2_PATH_TYPE, as setup-ruby exports them.
#   Without TMPDIR, Ruby's Dir.tmpdir is TMP, a short 8.3 path such as
#   C:\Users\RUNNER~1\..., which some gems' builds can't use.
# - MSYS2's compiler folder, ahead of the rest of PATH, and LANG from MSYS2's
#   locale.

set -eu

: "${MSYS2_PATH:?mise.toml sets no MSYS2_PATH}"
# The locale of the MSYS2 that is running this script, which mise puts first
# on PATH (http:msys2-usr). A program of http:msys2's copy of the archive
# can't be started by it: MSYS2 programs of two installations end with
# exit 127 and no message.
locale=$(locale -uU)
case "$locale" in *UTF-8*) ;; *) locale=C ;; esac
mingw=$(cygpath -w "$MSYS2_PATH/ucrt64/bin")

{
  echo "TMPDIR=$RUNNER_TEMP"
  echo "HOME=$USERPROFILE"
  echo "MSYS2_PATH_TYPE=inherit"
  echo "LANG=$locale"
} >> "$GITHUB_ENV"

echo "$mingw" >> "$GITHUB_PATH"
