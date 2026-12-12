#!/bin/sh
# skills/<name>/ を変えたのに、プラグインの version を上げていない変更を検出する。
#
# Claude Code は plugin.json の version が変わるまで、インストール済みのプラグインを
# 更新しない。誤字の修正でも、利用者に届けるには version を上げる必要がある。
#
#   - 比べるのは、ベースと HEAD のマージベースから HEAD までのコミット済みの変更
#     （PR の差分と同じ範囲）
#   - skills/<name>/ に変更があれば、plugins/<name>/.claude-plugin/plugin.json の
#     version がマージベースの値から変わっていなければならない
#   - マージベースに plugin.json がないプラグイン（新しく足したもの、改名したもの）と、
#     HEAD で削除したスキルは対象外
#   - 生成物（.apm/skills/・plugins/*/skills/）は skills/ から作られるので見ない
#   - Codex 用の plugins/<name>/plugin.json と version がそろっているかは
#     check-codex-plugins.mjs が確かめる
#
# 使い方: ./scripts/check-version-bump.sh <base-ref>   例: origin/main
#
# 依存: POSIX sh、git、sed

set -eu

if [ $# -ne 1 ]; then
	printf 'usage: %s <base-ref>\n' "$0" >&2
	exit 2
fi
base=$1

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

# ベースやマージベースが見つからないまま進むと、すべてのプラグインが
# 「ベースに plugin.json がない」扱いになって素通りするので、先に止める。
if ! git rev-parse --verify --quiet "$base^{commit}" >/dev/null; then
	printf 'ERROR: ベース "%s" が見つかりません。浅いクローンなら履歴をすべて取得してください（actions/checkout の fetch-depth: 0 等）\n' "$base" >&2
	exit 2
fi
if ! merge_base=$(git merge-base "$base" HEAD); then
	printf 'ERROR: "%s" と HEAD のマージベースが見つかりません。履歴が浅い可能性があります\n' "$base" >&2
	exit 2
fi

# plugin.json の文字列から version の値を取り出す
version_of() {
	sed -n 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1
}

ERRFILE=$(mktemp)
trap 'rm -f "$ERRFILE"' EXIT HUP INT TERM

checked=0
for name in $(git diff --name-only "$merge_base" HEAD -- skills/ |
	sed -n 's|^skills/\([^/][^/]*\)/.*|\1|p' | sort -u); do
	manifest="plugins/$name/.claude-plugin/plugin.json"

	# HEAD で削除したスキルは配布されないので対象外
	if ! git cat-file -e "HEAD:skills/$name/SKILL.md" 2>/dev/null; then
		continue
	fi
	# マージベースに plugin.json がない（新しく足した、または改名した）プラグインは対象外
	if ! git cat-file -e "$merge_base:$manifest" 2>/dev/null; then
		continue
	fi
	# HEAD に plugin.json がない場合は lint-skills.sh が報告する
	if ! git cat-file -e "HEAD:$manifest" 2>/dev/null; then
		continue
	fi

	checked=$((checked + 1))
	old=$(git show "$merge_base:$manifest" | version_of)
	new=$(git show "HEAD:$manifest" | version_of)
	if [ -z "$new" ]; then
		printf '  - %s: version がありません\n' "$manifest" >>"$ERRFILE"
	elif [ "$old" = "$new" ]; then
		printf '  - skills/%s/ を変えていますが、%s の version が %s のままです。plugins/%s/plugin.json と同じ値に上げてください\n' \
			"$name" "$manifest" "$new" "$name" >>"$ERRFILE"
	fi
done

if [ -s "$ERRFILE" ]; then
	count=$(wc -l <"$ERRFILE" | tr -d ' ')
	printf 'NG: %s件のプラグインで version を上げていません\n\n' "$count" >&2
	cat "$ERRFILE" >&2
	exit 1
fi
printf 'OK: skills/ を変えたプラグインの version はすべて上がっています（確認したプラグイン: %s件）\n' "$checked"
