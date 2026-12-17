#!/bin/sh
# Gives a Windows job, after jdx/mise-action has installed mise.toml's
# Ruby and MSYS2 and exported their environment, the rest of what
# ruby/setup-ruby would give it:
#
# - TMPDIR, HOME, and MSYS2_PATH_TYPE, as setup-ruby exports them.
#   Without TMPDIR, Ruby's Dir.tmpdir is TMP, a short 8.3 path such as
#   C:\Users\RUNNER~1\..., which some gems' builds can't use.
# - MSYS2's usr/bin, behind its compiler's folder, and LANG from MSYS2's
#   locale.

set -eu

: "${MSYS2_PATH:?mise.toml sets no MSYS2_PATH}"
# MSYS2's own bash, which mise puts first on PATH, takes the folder of MSYS2
# for its root and prints it as "/", so a trailing slash comes off before
# a path is built from it ("//usr/bin" names a network share).
msys2=$(cygpath -u "$MSYS2_PATH")
msys2=${msys2%/}
locale=$("$msys2/usr/bin/locale" -uU)
case "$locale" in *UTF-8*) ;; *) locale=C ;; esac
mingw=$(cygpath -w "$msys2/ucrt64/bin")

{
  echo "TMPDIR=$RUNNER_TEMP"
  echo "HOME=$USERPROFILE"
  echo "MSYS2_PATH_TYPE=inherit"
  echo "LANG=$locale"
} >> "$GITHUB_ENV"

# GITHUB_PATH puts each later line ahead of the earlier ones.
{
  cygpath -w "$msys2/usr/bin"
  echo "$mingw"
} >> "$GITHUB_PATH"
