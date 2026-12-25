#!/usr/bin/env bash
# Runs the unit tests, builds the examples, checks a few of their command lines as real processes, and tries the completion
# scripts in the shells that are installed (test/shells.sh).
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
# Git Bash on Windows: the programs are Windows programs and need `D:/a/...`, not `/d/a/...`.
command -v cygpath >/dev/null 2>&1 && root=$(cygpath -m "$root")
cd "$root" || exit 1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
exe=; case "$(uname -s)" in MINGW* | MSYS* | CYGWIN*) exe=.exe ;; esac
pass=0; fail=0
ok() { echo "ok   [$1]"; pass=$((pass + 1)); }
bad() { echo "FAIL [$1]"; [ -n "${2:-}" ] && echo "$2"; fail=$((fail + 1)); }
build() { xl build "$1" -o "$2" 2>"$work/err" || { bad "$1" "$(cat "$work/err")"; return 1; }; }

if xl test; then ok "xl test"; else bad "xl test"; fi

mkdir "$work/bin"
for src in "$root"/examples/*.xl; do
  name=$(basename "$src" .xl)
  build "$src" "$work/bin/$name$exe" && ok "build $name"
done

# run <exit status> <text standard output must hold> <text standard error must hold> <program> [args...]
run() {
  local want=$1 out=$2 err=$3 gotOut got; shift 3
  gotOut=$("$work/bin/$1$exe" "${@:2}" 2>"$work/err" </dev/null); got=$?
  if [ "$got" = "$want" ] && [[ "$gotOut" == *"$out"* ]] && [[ "$(cat "$work/err")" == *"$err"* ]]; then ok "$*"; else bad "$*" "exit $got, want $want: $gotOut $(cat "$work/err")"; fi
}
run 0 'Hello, Ada!' '' greet hello Ada
GREETING=Merhaba run 0 'Merhaba, Ada!' '' greet hello Ada
run 3 '' '"code":"no_such_person"' greet --json hello nobody
run 2 '' 'did you mean `hello`?' greet helo
run 0 'run alpine sh -c echo hi --help' '' docker run -it alpine sh -c 'echo hi' --help
run 2 '' 'pass --yes to confirm' docker container rm old
run 5 '' '"code":"container_running"' docker container rm web --json
run 0 'git log: C=repo max-count=3 path=src' '' git -C repo log -3 -- src
run 2 '' 'no `git-nothing-like-this`' git nothing-like-this
run 0 'class Cmd' '' grep -rn --include '*.xl' 'class Cmd' "$root/src"
run 1 '' '' grep 'no such text [0-9]{9}' "$root/src/cmd.xl"

# A pipe gets no escape sequences; FORCE_COLOR brings them back.
esc=$(printf '\033')
if [[ "$("$work/bin/git$exe" --help)" != *"$esc"* && "$(FORCE_COLOR=1 "$work/bin/git$exe" --help)" == *"$esc"* ]]; then ok colors; else bad colors; fi

if out=$("$root/test/shells.sh" "$work/bin" 2>&1); then ok "shells"; else bad "shells"; fi
echo "$out"

echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
