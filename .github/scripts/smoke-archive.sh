#!/usr/bin/env bash
# Unpacks a release archive and runs `crosslint --version`, `crosslint
# --help`, and `crosslint check` from it, with an empty folder as PATH, so
# that any Ruby installed on this computer is out of reach. The check runs
# on a project of one violation that the script writes, and has only Git on
# PATH, which CrossLint lists the project's files with. Fails when
# --version or --help exits with a status other than 0, when --version doesn't print three
# lines, `crosslint` and the version in crosslint.usage.kdl with a commit
# as build metadata ("crosslint 0.1.0+e83c516"), "built for" and the
# platform in the archive's name, and the Ruby the archive carries, or
# when the first line of --help isn't the name and version there
# ("CrossLint 0.1.0"), or when check doesn't exit with 1 and print the
# violation.
#
# For a Linux archive, it also fails when one of the archive's compiled
# files needs a newer version of a library, such as glibc, than this system
# has, since the commands above load only the files they use. CI runs it on
# the oldest glibc that CrossLint supports.
#
#   smoke-archive.sh ARCHIVE
#
# ARCHIVE is named crosslint-VERSION-PLATFORM.tar.gz, or .zip. Needs Git,
# and no Ruby and no mise.

set -eu

archive=${1:?usage: smoke-archive.sh ARCHIVE}
case "$archive" in /* | [A-Za-z]:*) ;; *) archive=$PWD/$archive ;; esac
[ -f "$archive" ] || { echo "smoke-archive.sh: no file $archive" >&2; exit 1; }

version=$("$(dirname "$0")/spec-version.sh")
name=$(sed -n 's/^name "\(.*\)"$/\1/p' "$(dirname "$0")/../../crosslint.usage.kdl")
case "$name" in
  "" | *'
'*) echo "smoke-archive.sh: crosslint.usage.kdl has no single top-level name line" >&2; exit 1 ;;
esac
work=$(mktemp -d "${TMPDIR:-/tmp}/crosslint-smoke.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/unpacked" "$work/empty"

case "$archive" in
  *.tar.gz) tar -xzf "$archive" -C "$work/unpacked" ;;
  *.zip)
    powershell.exe -NoProfile -NonInteractive -Command \
      "Expand-Archive -LiteralPath '$(cygpath -w "$archive")' -DestinationPath '$(cygpath -w "$work/unpacked")'" ;;
  *) echo "smoke-archive.sh: $archive is neither .tar.gz nor .zip" >&2; exit 2 ;;
esac

program=
for candidate in "$work"/unpacked/*/crosslint "$work"/unpacked/*/crosslint.exe; do
  [ -f "$candidate" ] && program=$candidate
done
[ -n "$program" ] || { echo "smoke-archive.sh: no crosslint program in $archive" >&2; exit 1; }

# Runs the program with an empty PATH, printing what it prints.
run() {
  local output status=0
  output=$(env PATH="$work/empty" "$program" "$@" 2>&1) || status=$?
  if [ "$status" -ne 0 ]; then
    echo "smoke-archive.sh: crosslint $* exited with $status:" >&2
    echo "$output" >&2
    return 1
  fi
  printf '%s\n' "$output"
}

platform=${archive##*/}
platform=${platform#crosslint-"$version"-}
platform=${platform%.tar.gz}
platform=${platform%.zip}

printed=$(run --version)
first=$(printf '%s\n' "$printed" | sed -n 1p)
second=$(printf '%s\n' "$printed" | sed -n 2p)
third=$(printf '%s\n' "$printed" | sed -n 3p)
lines=$(printf '%s\n' "$printed" | wc -l | tr -d ' ')
pattern='^crosslint (.+)\+[0-9a-f]{7,40}$'
if ! [[ "$first" =~ $pattern ]] || [ "${BASH_REMATCH[1]}" != "$version" ] ||
  [ "$second" != "built for $platform" ] || [[ "$third" != "ruby "?* ]] || [ "$lines" -ne 3 ]; then
  echo "smoke-archive.sh: crosslint --version printed:" >&2
  echo "$printed" >&2
  echo "smoke-archive.sh: expected 'crosslint $version+COMMIT', 'built for $platform', and the Ruby's 'ruby ...' line" >&2
  exit 1
fi
echo "crosslint --version: $first, $second, $third"

run --help > "$work/help.txt"
first=$(head -n 1 "$work/help.txt")
if [ "$first" != "$name $version" ]; then
  echo "smoke-archive.sh: crosslint --help starts with '$first', expected '$name $version'" >&2
  exit 1
fi
echo "crosslint --help: $(wc -l < "$work/help.txt" | tr -d ' ') lines, starting with '$first'"

mkdir -p "$work/project/.config/crosslint/smoke" "$work/project/db"
git -C "$work/project" init -q
echo 'plugin ".config/crosslint/smoke"' > "$work/project/.config/crosslint/config.kdl"
cat > "$work/project/.config/crosslint/smoke/plugin.kdl" <<'KDL'
artifact "migration" {
  primary "db/{name}.up.sql"
  piece "down" "db/{name}.down.sql"
}

policy "reversible" {
  applies-to "migration"
  rule "piece-exists" piece="down"
}
KDL
: > "$work/project/db/1.up.sql"

# Git for Windows keeps git.exe's libraries beside it, so its folder goes on
# PATH whole. Elsewhere a folder that holds Git alone does.
case "$platform" in
  windows-*) git_folder=$(dirname "$(command -v git)") ;;
  *)
    git_folder=$work/git
    mkdir "$git_folder"
    ln -s "$(command -v git)" "$git_folder/git"
    ;;
esac
status=0
output=$(cd "$work/project" && env PATH="$git_folder" "$program" check 2>&1) || status=$?
violation='db/1.up.sql: no down file at db/1.down.sql (smoke/reversible)'
if [ "$status" -ne 1 ] || ! printf '%s\n' "$output" | tr -d '\r' | grep -qxF "$violation"; then
  echo "smoke-archive.sh: crosslint check exited with $status:" >&2
  echo "$output" >&2
  echo "smoke-archive.sh: expected exit status 1 and the line '$violation'" >&2
  exit 1
fi
echo "crosslint check: $violation"

# ldd has the system's loader look up what each compiled file needs, without
# running the file, and says "version `GLIBC_2.29' not found" for a version
# of a library that the system lacks. Its other "not found" lines are for
# libraries that the archive carries and loads itself, such as
# libruby.so, which ldd doesn't look for where the app keeps them.
case "$platform" in
  linux-*)
    compiled=0
    too_new=0
    while IFS= read -r -d '' file; do
      [ "$(head -c 4 "$file" | tr -d '\0')" = $'\x7fELF' ] || continue
      compiled=$((compiled + 1))
      report=$(ldd "$file" 2>&1) || true
      case "$report" in
        *"version \`"*"' not found"*)
          too_new=$((too_new + 1))
          echo "smoke-archive.sh: this system can't load ${file#"$work/unpacked/"}:" >&2
          printf '%s\n' "$report" | grep "version \`.*' not found" >&2
          ;;
      esac
    done < <(find "$work/unpacked" -type f -print0)
    if [ "$compiled" -eq 0 ] || [ "$too_new" -ne 0 ]; then
      echo "smoke-archive.sh: compiled files that need newer libraries than this system has: $too_new of $compiled" >&2
      exit 1
    fi
    echo "ldd: none of $compiled compiled files needs a newer glibc or libstdc++"
    ;;
esac
