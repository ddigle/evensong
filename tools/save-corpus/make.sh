#!/bin/sh
# Save corpus (game/tests/fixtures/saves/README.md): makes one fixture with the build of a checked-out commit.
# Runs in WSL and in Windows Git Bash.
#   sh tools/save-corpus/make.sh <worktree of the commit> <format version> <tag> <class> <seed> [<hair> <outfit>]
# The worktree is a throwaway one (git worktree add --detach <dir> <commit>); the files land in game/tests/fixtures/saves/<version>/.
set -e
WT=${1:?worktree of the commit}; V=$2; TAG=$3; CLASS=$4; SEED=$5; HAIR=$6; OUTFIT=$7
REPO=$(cd "$(dirname "$0")/../.." && pwd)
# Windows Git Bash (cygpath) or WSL / Linux; GODOT= overrides either path.
if command -v cygpath > /dev/null; then
	GODOT=${GODOT:-/c/dev/tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}
	native() { cygpath -m "$1"; }
else
	GODOT=${GODOT:-$HOME/tools/godot/4.7.2/Godot_v4.7.2-stable_linux.x86_64}
	native() { printf '%s\n' "$1"; }
fi
WT=$(cd "$WT" && pwd)  # Godot and --corpus-saves need it absolute
OUT="$REPO/game/tests/fixtures/saves/$V"
SAVES="$WT/corpus_saves_$TAG"
mkdir -p "$OUT"
rm -rf "$SAVES"
cp "$REPO/tools/save-corpus/make_corpus.gd" "$WT/game/tests/test_corpus_make.gd"
cp "$REPO/game/tests/save_corpus_state.gd" "$WT/game/tests/save_corpus_state.gd"
EXTRA=""
if [ -n "$HAIR" ]; then EXTRA="--corpus-hair=$HAIR --corpus-outfit=$OUTFIT"; fi
timeout 300 "$GODOT" --headless --path "$WT/game" --import < /dev/null > /dev/null 2>&1 || true
timeout 600 "$GODOT" --headless --path "$WT/game" --script res://tests/run_all.gd -- --only=corpus_make \
	--corpus-out="$(native "$OUT")" --corpus-saves="$(native "$SAVES")" --corpus-tag="$TAG" --corpus-class="$CLASS" \
	--corpus-seed="$SEED" $EXTRA < /dev/null
