#!/bin/zsh
# 作業フォルダの中身を写し（tools/反映.sh）、GitHub に送信する。GitHub Desktop は使わない。送信すると、1〜2分で公開サイトに出る。
# 使い方：zsh tools/送信する.sh "変更の内容"   （送信する）
#         zsh tools/送信する.sh --check        （つながるか、何が送られるかを見るだけで、写しも送信もしない）
# このリポジトリ専用の鍵（~/.ssh/jsiam-wavelet_deploy）を使う。新しいパソコンで鍵がないときは、
# 鍵を作り直して、GitHub の Settings → Deploy keys に登録する（Allow write access に印を付ける）。
set -e
[[ -n "$1" ]] || { echo "変更の内容を書いてください。"; exit 1; }
HERE="${0:A:h}"
DST="$HOME/Documents/GitHub/jsiam-wavelet"
K="$HOME/.ssh/jsiam-wavelet_deploy"; [[ -f "$K" ]] || { echo "送信用の鍵がありません：$K"; exit 1; }
U=git@github.com:jsiam-wavelet/website.git
export GIT_SSH_COMMAND="ssh -i $K -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=yes -o UserKnownHostsFile=$HOME/.ssh/jsiam-wavelet_known_hosts"
[[ "$(git -C "$DST" branch --show-current)" == main ]] || { echo "main ではないので、やめました。"; exit 1; }

if [[ "$1" == "--check" ]]; then
  zsh "$HERE/反映.sh" --check
  git -C "$DST" push --dry-run "$U" main
  exit 0
fi

zsh "$HERE/反映.sh" | grep -v '^GitHub Desktop で'
cd "$DST"
git add -A
# 公開してはいけないもの（パスワードや鍵のファイル）が混じっていたら止める
BAD=$(git diff --cached --name-only --diff-filter=d | grep -Ei '(^|/)(\.ht|\.env|id_)|\.(pem|key)$|deploy$' || true)
[[ -z "$BAD" ]] || { git reset -q; echo "公開してはいけないファイルが混じっているので、やめました：$BAD"; exit 1; }
git diff --cached --quiet || git commit -q -m "$1" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
git push -q "$U" main                          # GitHub のほうが進んでいるときは、ここで止まる（上書きはしない）
git update-ref refs/remotes/origin/main HEAD   # GitHub Desktop の表示をそろえる
echo "送信しました：$(git log -1 --format='%h %s')"
