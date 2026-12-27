#!/bin/zsh
# Dropbox の作業フォルダ（このスクリプトの1つ上）の中身を、GitHub Desktop で管理しているローカルのフォルダに写す。
# 写したあとは、GitHub Desktop で Commit to main → Push origin を押せば公開される。
#
# 使い方：zsh tools/反映.sh          （写す）
#         zsh tools/反映.sh --check  （何が変わるかを見るだけで、写さない）
#         zsh tools/反映.sh --dropbox（両方で直されたファイルは、Dropbox の版を残して写す）
#
# 安全装置：
#   ・GitHub の画面で直接直したもの（Dropbox に入っていない変更）は、写す前に Dropbox に取り込む。
#     同じファイルを Dropbox でも直していたときは、どちらを残すか決められないので、止めて知らせる。
#   ・ローカルが GitHub より古いときは、先に最新にする（Commit していない変更があるときは止める）。
#   ・.git と、Hugo が作るファイル（public など）には触れない。
set -e
SRC="${0:A:h:h}"
DST="${WAVELET_DST:-$HOME/Documents/GitHub/jsiam-wavelet}"
CHECK=""; [[ "$1" == "--check" ]] && CHECK=1
KEEP=""; [[ "$1" == "--dropbox" ]] && KEEP=1
EXCL=(--exclude .git --exclude /public/ --exclude /resources/ --exclude .hugo_build.lock --exclude .DS_Store)

[[ -d "$DST/.git" ]] || { echo "ローカルのフォルダがありません：$DST（GitHub Desktop で jsiam-wavelet/website をクローンしてください）"; exit 1; }
cd "$DST"
BASEFILE=".git/wavelet-sync-base"   # 前回写したときの中身（Git の tree の番号）。ローカルの .git の中に置く

# 1. GitHub の最新を取ってくる
git fetch -q origin main || { echo "GitHub に接続できませんでした。ネットワークを確かめてください。"; exit 1; }
if ! git merge-base --is-ancestor origin/main HEAD; then
  if [[ -n "$(git status --porcelain)" ]]; then
    echo "GitHub 側に新しい変更がありますが、ローカルに Commit していない変更があるため止めました。"
    echo "GitHub Desktop で、今の変更を Commit to main → Push origin してから、もう一度実行してください。"
    exit 1
  fi
  [[ -n "$CHECK" ]] || git merge -q --ff-only origin/main || { echo "ローカルを最新にできませんでした。GitHub Desktop で Pull origin を押してください。"; exit 1; }
fi

# 2. 前回写したあとに GitHub の画面で直されたファイルを、Dropbox に取り込む
#   前回写したときの「GitHub の中身」(G0) と「写した中身」(S) を覚えておき、
#   GitHub の今の中身 (O) が G0 から変わっていて、しかも S とも違うファイルを「画面での直し」とみなす
#   （O が S と同じなら、写したものを Push しただけ）。
OT=$(git rev-parse 'origin/main^{tree}')
G0=""; S0=""; [[ -f "$BASEFILE" ]] && { G0=$(sed -n 1p "$BASEFILE"); S0=$(sed -n 2p "$BASEFILE"); }
{ [[ -n "$G0" && -n "$S0" ]] && git cat-file -e "$G0" 2>/dev/null && git cat-file -e "$S0" 2>/dev/null; } || { G0=$OT; S0=$OT; }
blob() { git rev-parse -q --verify "$1:$2" 2>/dev/null || true; }   # その版でのファイルの番号（なければ空）
hashf() { [[ -f "$SRC/$1" ]] && git hash-object "$SRC/$1" || true; }  # Dropbox のファイルの番号（なければ空）
taken=(); clash=()
for f in ${(f)"$(git diff --name-only "$G0" "$OT")"}; do
  o=$(blob "$OT" "$f"); s=$(blob "$S0" "$f"); d=$(hashf "$f")
  [[ "$o" == "$s" ]] && continue                     # 写したものを Push しただけ
  [[ "$d" == "$o" ]] && continue                     # Dropbox にもう入っている
  if [[ "$d" != "$s" ]]; then clash+=("$f"); continue; fi   # Dropbox でも直している
  taken+=("$f")
  [[ -n "$CHECK" ]] && continue
  if [[ -n "$o" ]]; then mkdir -p "$SRC/${f:h}"; git cat-file blob "$o" > "$SRC/$f"; else rm -f "$SRC/$f"; fi
done
if (( ${#clash} )); then
  if [[ -n "$KEEP" ]]; then echo "GitHub の画面と Dropbox の両方で直されていた次のファイルは、Dropbox の版を残します："
  else echo "次のファイルは、GitHub の画面と Dropbox の両方で直されています。どちらを残すか決めてから、もう一度実行してください"
       echo "（Dropbox の版を残すなら --dropbox を付けて実行。GitHub の版を残すなら、その版を Dropbox に写してから実行）："; fi
  printf '  %s\n' "${clash[@]}"; [[ -n "$KEEP" ]] || exit 1
fi
if (( ${#taken} )); then
  if [[ -n "$CHECK" ]]; then echo "GitHub の画面で直された次のファイルを、Dropbox に取り込みます（--check なので、まだ取り込んでいません）："
  else echo "GitHub の画面で直された次のファイルを、Dropbox に取り込みました："; fi
  printf '  %s\n' "${taken[@]}"
fi

# 3. Dropbox → ローカルに写す（前にあって今はないファイルは消す）
if [[ -n "$CHECK" ]]; then
  L=$(rsync -rcn8 --delete --itemize-changes "${EXCL[@]}" "$SRC/" "$DST/" | grep -E '^[>*c]' || true)
  echo "写すと変わるファイル："; [[ -n "$L" ]] && echo "$L" | sed 's/^/  /' || echo "  なし"
  exit 0
fi
rsync -rc --delete "${EXCL[@]}" "$SRC/" "$DST/"

# 4. 今回写した中身を覚えておく（次回、GitHub の画面での直しを見分けるため）
T=$(mktemp -u); GIT_INDEX_FILE="$T" git add -A . && ST=$(GIT_INDEX_FILE="$T" git write-tree); rm -f "$T"
printf '%s\n%s\n' "$OT" "$ST" > "$BASEFILE"

CH=$(git status --porcelain)
if [[ -z "$CH" ]]; then echo "写しました。GitHub と同じ中身なので、Commit するものはありません。"
else echo "写しました。変わったファイル："; echo "$CH" | sed 's/^/  /'; echo "GitHub Desktop で Commit to main → Push origin を押してください。"; fi
