#!/bin/bash
# Exercita o manifesto real sem alterar o Git ou os arquivos do usuário.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/codex-init.XXXXXX")
trap 'rm -rf "$work"' EXIT
export HOME="$work" XDG_CONFIG_HOME="$work/.config" GIT_CONFIG_GLOBAL="$work/.gitconfig"
repo="$HOME/Developer/environment"
mkdir -p "$repo"
cp -R "$root"/{ai,bin,bootstrap,git,manifest} "$repo/"
git init -q "$repo"
target="$HOME/.codex/AGENTS.md"
for pass in 1 2; do
  "$repo/bin/dev-env" init
  [[ -L "$target" && "$target" -ef "$repo/ai/shared/AGENTS.md" ]]
done
mv "$target" "$work/previous-link"
echo 'local' > "$target"
"$repo/bin/dev-env" init
[[ ! -L "$target" && "$(cat "$target")" == local ]]
