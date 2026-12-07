#!/bin/bash
# =============================================================================
# bootstrap-mac.sh — ◯◯-Office 導入の入口（Mac 版・公開の入口の置き場から取る 1 本）
#
# 使い方（スタッフ）: ターミナルに次の 1 行を貼って Enter（標準入力は端末のまま＝途中の入力ができる）
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/<配布元>/office-bootstrap/main/bootstrap-mac.sh)"
# 流れ: 事前の確かめ（何も変えない）→ 道具の最小の組（git・gh）→ GitHub につなぐ → 全 PC 共通の決まりと道具を受け取る
#   → 導入の本体 wizard-setup.sh へ引き継ぐ。どの段も「済んでいれば何もしない」＝止まっても同じ 1 行で続きから
# 管理者のパスワードは要らない（道具は利用者のホームの中だけに入れる・決定 2026-11-26 追記 1）
# 単一ソース: Office-Kit/wizard/mac/bootstrap-mac.sh（頭脳には写しを置かない＝入口は公開の置き場から取る 1 本だけ）
# 契約 2026-11-26-office-kit-mac-edition（AC-M1）・計画 Office-Kit/docs/plan/2026-11-26-plan-mac-edition.md §3-2・§9
# 互換: macOS 標準の bash 3.2（頭脳を受け取る前に動く＝office-checks.sh を読めない。道具の版と照らす値は office-checks.sh と同じ値を
#   ここにも持つ＝一致は検査 bootstrap-mac-selftest.sh が照らす）
# 試験の口: BM_HOME／BM_PATH（素の PATH）／BM_BRAIN_REPO（受け取る先・手元の置き場の時は git で取る）／BM_SKIP_NET（届くかの確かめを飛ばす）／
#   OFFICE_MAMBA_URL・OFFICE_MAMBA_SHA256（取得元と照らす値）／BM_GUIDE_BASE（案内の HTML の取得元・手元の置き場の時は写す）／BM_NO_OPEN（案内を開かない）
# =============================================================================
set -uo pipefail

# ---- 設定（この 2 行だけが配布元ごとに違う・配信の道具が届け先ごとに書き換える） ----
BRAIN_REPO="https://github.com/Toshi-GA01/office-core.git"
GUIDE_BASE="https://raw.githubusercontent.com/Toshi-GA01/office-bootstrap/main/guide"

OFFICE_MAMBA_VERSION="2.10.0-0"
OFFICE_MAMBA_SHA256_ARM64="c547639f5caf742236641c362746abb4a3505774753ecd08fe341643670c4c01"
OFFICE_MAMBA_SHA256_X64="8421462a1ef1df9f7acd114f9e2a24c1332ce4f4e29f44465b4acb44e2755172"
MIN_MACOS_MAJOR=14
MIN_FREE_GB=10

H="${BM_HOME:-$HOME}"
PATH="${BM_PATH:-/usr/bin:/bin:/usr/sbin:/sbin}"; export PATH
[ -n "${BM_BRAIN_REPO:-}" ] && BRAIN_REPO="$BM_BRAIN_REPO"
TOOLS="$H/.claude/office-tools"
ENVD="$TOOLS/env"
MM="$TOOLS/bin/micromamba"

say()  { printf '\n\033[1m%s\033[0m\n' "$*"; }
info() { printf '  %s\n' "$*"; }
# 画面の形は導入の本体・最終自己検査と同じ（✗・対処:・詳しく:）。✗ の行は案内のページにも出すので控える（BM_NG）
BM_NG=""
ng()   { printf '  ✗ %s\n' "$1"; [ -n "${2:-}" ] && printf '    対処: %s\n' "$2"; [ -n "${3:-}" ] && printf '    詳しく: %s\n' "$3"
         BM_NG="${BM_NG}${BM_NG:+
}✗ $1${2:+
  対処: $2}"; }
die()  { printf '\n✗ %s\n' "$1"; [ -n "${2:-}" ] && printf '  対処: %s\n' "$2"; [ -n "${3:-}" ] && printf '  詳しく: %s\n' "$3"
         guide_step error "✗ $1${2:+
  対処: $2}${BM_NG:+
$BM_NG}"; BM_ENDED=1; exit 1; }
FIX_ADMIN="この画面を撮って管理者へ送ってください（ご自身での操作は要りません）"
FIX_RETRY="導入の 1 行を、もう一度実行してください（続きから再開します）"

# ---- 導入の案内のページ（契約 2026-12-04-office-kit-install-guide-page・計画 Office-Kit/docs/plan/2026-12-04-plan-install-guide-page.md 2-1・2-4）----
# 公開の入口の置き場から案内の HTML を取ってきてブラウザで開き、段に入る直前に progress.js を書き換える（ページが読み直す）。
# 書く形は頭脳の office-checks.sh の office_guide_step と同じ（頭脳を受け取る前に動くので、ここに同じ物を持つ＝一致は検査が照らす）。
# 置き場は OFFICE_GUIDE_DIR で導入の本体へ渡す。案内は補助＝取れない・書けない時も導入は止めない（そのことを画面に出す）
GD="$TOOLS/guide"
guide_json_str() { printf '%s' "$1" | tr '\t\r' '  ' | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | awk 'BEGIN{ORS=""} NR>1{print "\\n"} {print}'; }
guide_step() {
  [ -n "${OFFICE_GUIDE_DIR:-}" ] || return 0
  if { printf 'officeGuide({"v":1,"os":"mac","step":"%s","seq":%s,"msg":"%s"});\n' \
         "$1" "$(date +%s)" "$(guide_json_str "${2:-}")" > "$OFFICE_GUIDE_DIR/progress.js.tmp" \
       && mv -f "$OFFICE_GUIDE_DIR/progress.js.tmp" "$OFFICE_GUIDE_DIR/progress.js"; } 2>/dev/null; then
    return 0
  fi
  rm -f "$OFFICE_GUIDE_DIR/progress.js.tmp" 2>/dev/null
  [ -n "${GUIDE_WARNED:-}" ] || { GUIDE_WARNED=1; info "（案内のページを書き換えられませんでした。導入はこのまま進められます。ターミナルの表示のとおりに進めてください）"; }
  return 0
}
# die を通らずに終わった時（Ctrl+C・ウィンドウを閉じた・思わぬ誤り）も、案内のページを「止まった」にする（動いているように見せない・
# 2026-12-04 点検）。止める合図で終わった時は終わりの値が 0 のことがある（bash 3.2 の実測）ので、正しく終わった印で見分ける。
# 本体へ移る exec ではこの処理は動かない（本体が同じ形で引き継ぐ）
BM_ENDED=""
trap '[ -n "$BM_ENDED" ] || guide_step error "✗ 導入が途中で止まりました
  対処: ${FIX_RETRY}"' EXIT
guide_open() {   # 毎回取り直す（入口と案内の版をそろえる・閉じたページも開き直す）
  local src="${BM_GUIDE_BASE:-$GUIDE_BASE}"
  [ "$(id -u)" = "0" ] && return 1   # 管理者（root）のままでは開かない（すぐ下の事前の確かめで止まる・root の置き場に物を作らない）
  mkdir -p "$GD" 2>/dev/null || return 1
  case "$src" in
    /*) cp "$src/install-guide.html" "$GD/install-guide.html.tmp" 2>/dev/null ;;   # 手元の置き場（試しの時だけ）
    *)  curl -fsSL -m 20 -o "$GD/install-guide.html.tmp" "$src/install-guide.html" 2>/dev/null ;;
  esac && mv -f "$GD/install-guide.html.tmp" "$GD/install-guide.html" || { rm -f "$GD/install-guide.html.tmp"; return 1; }
  OFFICE_GUIDE_DIR="$GD"; export OFFICE_GUIDE_DIR
  guide_step precheck
  [ -n "${BM_NO_OPEN:-}" ] && return 0
  /usr/bin/open "$GD/install-guide.html" >/dev/null 2>&1
}

say "導入を始めます（この Mac の準備）"
info "途中で止まっても、導入の 1 行をもう一度実行すれば、続きから再開します。"
if guide_open; then
  info "ブラウザに導入の案内を開きました。この画面と見比べながら進めてください。"
else
  unset OFFICE_GUIDE_DIR
  info "（案内のページを開けませんでした。導入はこのまま進められます。ターミナルの表示のとおりに進めてください）"
fi

# ---- M1: 事前の確かめ（何も変えない） ---------------------------------------
say "この Mac で使えるかを確かめます（何も変えません）"
OK=1
if [ "$(id -u)" = "0" ]; then
  OK=0; ng "管理者（root）のまま動かしています" "ふだんお使いのユーザーのターミナルで、sudo を付けずに導入の 1 行を実行してください"
fi
VER=$(sw_vers -productVersion 2>/dev/null || echo 0)
MAJ="${VER%%.*}"; case "$MAJ" in ''|*[!0-9]*) MAJ=0 ;; esac
if [ "$MAJ" -ge "$MIN_MACOS_MAJOR" ]; then info "✓ macOS の版は足りています"
else OK=0; ng "macOS の版が古いです" "「システム設定」の「ソフトウェアアップデート」で macOS を新しくしてから、導入の 1 行をもう一度実行してください" "macOS ${MIN_MACOS_MAJOR} 以上が要ります（今の版: ${VER}）"; fi
ARCH=$(uname -m 2>/dev/null)
case "$ARCH" in
  arm64) SUB=osx-arm64; WANT="$OFFICE_MAMBA_SHA256_ARM64"; info "✓ この Mac の種類で使えます" ;;
  x86_64) SUB=osx-64; WANT="$OFFICE_MAMBA_SHA256_X64"; info "✓ この Mac の種類で使えます" ;;
  *) OK=0; SUB=""; WANT=""; ng "この Mac の種類には対応していません" "$FIX_ADMIN" "uname -m が ${ARCH}" ;;
esac
FREE_KB=$(df -k "$H" 2>/dev/null | awk 'NR==2{print $4}')
case "$FREE_KB" in ''|*[!0-9]*) FREE_KB=0 ;; esac
FREE_GB=$(( FREE_KB / 1024 / 1024 ))
if [ "$FREE_GB" -ge "$MIN_FREE_GB" ]; then info "✓ 空き容量は足りています（${FREE_GB}GB）"
else OK=0; ng "空き容量が足りません（今の空き: ${FREE_GB}GB）" "${MIN_FREE_GB}GB 以上を空けてから、導入の 1 行をもう一度実行してください"; fi
if [ -z "${BM_SKIP_NET:-}" ]; then
  # 送り先は呼び名で言う（番地と curl の理由は「詳しく:」＝IT 部門に何を開けてもらうかが分かる）。サーバーが HTTP の応答を返せば届いている
  # （403 も可・Windows の入口と同じ判定＝--fail を付けない）。3 つを同時に確かめる（応答しない網で 15 秒ずつ順に待たない）
  NET_PAIRS="GitHub|https://github.com
Claude|https://claude.ai
AI の道具の取得元|https://conda.anaconda.org/conda-forge/"
  NETD=$(mktemp -d) || die "つながるかを確かめられません" "$FIX_ADMIN" "一時の置き場を作れない"
  i=0
  while IFS='|' read -r nm url; do
    i=$((i + 1)); curl -s -o /dev/null -m 15 -w '%{http_code} %{errormsg}' "$url" > "$NETD/$i" 2>/dev/null </dev/null &
  done <<EOF
$NET_PAIRS
EOF
  wait
  i=0
  while IFS='|' read -r nm url; do
    i=$((i + 1)); r=$(cat "$NETD/$i" 2>/dev/null); code=${r%% *}; why=${r#"$code"}; why=${why# }
    if [ -n "$code" ] && [ "$code" != "000" ]; then info "✓ ${nm} につながります"
    else OK=0; ng "${nm} につながりません" "インターネットにつながっているかを確かめて、導入の 1 行をもう一度実行してください。会社のネットワークなら、導入の案内の「IT 部門への依頼のひな型」を IT 部門へ送ってください" "${url} に届かない${why:+（${why}）}"; fi
    rm -f "$NETD/$i"
  done <<EOF
$NET_PAIRS
EOF
  rmdir "$NETD" 2>/dev/null
fi
[ "$OK" = "1" ] || die "この Mac では、まだ導入を始められません" "上の ✗ の項目のすぐ下にある「対処:」のとおりにしてください"
info "✓ この Mac で使えます"

# ---- M2: 道具の最小の組（git・gh）---------------------------------------------
# 取り込みの道具は利用者の記録（~/.conda・~/.mamba・~/.cache・~/.condarc）に触れないよう、専用のホームと設定 file で動かす（office-checks.sh の _office_mamba と同じ）
mamba() {
  mkdir -p "$TOOLS/home" "$TOOLS/state" "$TOOLS/cache" || return 1
  printf 'channels: [conda-forge]\nchannel_priority: strict\npkgs_dirs: ["%s"]\nalways_yes: true\n' "$TOOLS/mamba/pkgs" > "$TOOLS/state/mambarc" || return 1
  env -i HOME="$TOOLS/home" USER="$(id -un)" PATH=/usr/bin:/bin:/usr/sbin:/sbin LANG=C XDG_CACHE_HOME="$TOOLS/cache" \
    "$MM" "$@" --rc-file "$TOOLS/state/mambarc" --no-env -r "$TOOLS/mamba"
}
if [ ! -x "$ENVD/bin/git" ] || [ ! -x "$ENVD/bin/gh" ]; then
  guide_step tools_auto
  say "導入に使う道具を入れます（数分かかることがあります・パスワードは要りません）"
  [ -n "${OFFICE_MAMBA_SHA256:-}" ] && WANT="$OFFICE_MAMBA_SHA256"
  if [ ! -x "$MM" ] || [ "$(shasum -a 256 "$MM" 2>/dev/null | awk '{print $1}')" != "$WANT" ]; then
    mkdir -p "$TOOLS/bin" || die "道具の置き場を作れません" "$FIX_ADMIN" "${TOOLS}/bin"
    URL="${OFFICE_MAMBA_URL:-https://github.com/mamba-org/micromamba-releases/releases/download/${OFFICE_MAMBA_VERSION}/micromamba-${SUB}}"
    curl -fsSL --retry 2 -o "$MM.download" "$URL" || { rm -f "$MM.download"; die "道具を取り込む道具を取ってこられませんでした" "インターネットにつながっているかを確かめて、${FIX_RETRY}" "$URL"; }
    GOT=$(shasum -a 256 "$MM.download" | awk '{print $1}')
    [ "$GOT" = "$WANT" ] || { rm -f "$MM.download"; die "取ってきた道具が決まった物と違うので、入れるのをやめました" "$FIX_ADMIN" "照らす値 ${WANT}・実物 ${GOT}"; }
    chmod 755 "$MM.download" && mv "$MM.download" "$MM" || die "道具を置けません" "$FIX_ADMIN" "$MM"
  fi
  mkdir -p "$TOOLS/state" || die "道具の置き場を作れません" "$FIX_ADMIN" "${TOOLS}/state"   # 下の記録の書き先（関数の中で作るのでは間に合わない）
  MV=create; [ -d "$ENVD/conda-meta" ] && MV=install
  mamba "$MV" -y -q -p "$ENVD" -c conda-forge --override-channels git gh >"$TOOLS/state/bootstrap.log" 2>&1 \
    || die "導入に使う道具を入れられませんでした" "インターネットにつながっているかを確かめて、${FIX_RETRY}" "$(tail -1 "$TOOLS/state/bootstrap.log" 2>/dev/null)"
  # 取り込みの控えは、ここでは消さない（すぐ後の導入の本体が残りの道具を同じ控えから足し、最後に消す＝一覧を 2 回取り込まない）
  [ -x "$ENVD/bin/git" ] && [ -x "$ENVD/bin/gh" ] || die "導入に使う道具が見当たりません" "$FIX_ADMIN" "git か gh が ${ENVD}/bin に無い"
fi
info "✓ 導入に使う道具が揃っています"
# ここから先はキットの道具の並び（office-checks.sh の office_mac_path と同じ）
PATH="$ENVD/bin:$H/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin"; export PATH

# ---- M3: GitHub につなぐ → 全 PC 共通の決まりと道具を受け取る → 導入の本体へ --------
until gh auth status >/dev/null 2>&1; do
  guide_step gh_login
  say "GitHub につなぎます（ブラウザでの作業）"
  info "GitHub のアカウントが無い時は、先にブラウザで GitHub を開いて作ってください（無料）。"
  info "この後、画面に 8 桁のコードが出ます。開いたブラウザに、そのコードを入力してください。"
  gh auth login --web --git-protocol https || sleep 2
done
info "✓ GitHub につながっています"
BRAIN="$H/.claude-brain"
if [ ! -d "$BRAIN/.git" ]; then
  guide_step brain
  say "全 PC 共通の決まりと道具を受け取ります"
  case "$BRAIN_REPO" in
    /*|file://*)   # 手元の置き場（試しの時だけ）
      git clone -q "$BRAIN_REPO" "$BRAIN" || die "全 PC 共通の決まりと道具を受け取れませんでした" "$FIX_ADMIN" "$BRAIN_REPO" ;;
    *)
      info "受け取る許可がまだ無いと、受信できません。その時は、GitHub のアカウント名を管理者へ伝えてください。"
      info "招待のメールが届いたら「Accept invitation」を押し、ここへ戻って Enter を押してください。"
      COORD=$(printf '%s' "$BRAIN_REPO" | sed 's|https://github.com/||; s|\.git$||')
      # 受け取れない理由（招待の承諾がまだ・通信・空き容量など）は gh の最後の 1 行を「詳しく:」に出す（承諾済みの人が招待を探し続けない）
      until GERR=$(gh repo clone "$COORD" "$BRAIN" -- -q 2>&1 >/dev/null) || [ -d "$BRAIN/.git" ]; do
        [ -n "$GERR" ] && info "詳しく: $(printf '%s' "$GERR" | tail -1)"
        printf '  まだ受信できません。招待のメールで「Accept invitation」を押してから Enter（やめる時は Ctrl+C）: '; read -r _
      done ;;
  esac
fi
# 再実行の時は最新にしてから進む（配信済みの直しを確実に使う・早送りだけ＝安全・2026-12-04 点検）。
#   受け取れない（通信）＝知らせて、今ある物で進む（一時的に切れただけの再実行まで止めない）
#   食い違う（早送りできない）＝止める（古い本体のまま同じ所で止まり続けるため。手元の変更は消さない＝管理者が見る）
if ! PERR=$(git -C "$BRAIN" fetch -q 2>&1); then
  info "（全 PC 共通の決まりと道具の更新を受け取れなかったので、今ある物で進みます。続く時は、この画面を撮って管理者へ送ってください）"
  info "詳しく: $(printf '%s' "$PERR" | tail -1)"
elif git -C "$BRAIN" merge-base --is-ancestor HEAD '@{u}' 2>/dev/null; then
  PERR=$(git -C "$BRAIN" merge --ff-only -q '@{u}' 2>&1) \
    || die "全 PC 共通の決まりと道具を新しくできません" "$FIX_ADMIN" "$(printf '%s' "$PERR" | tail -1)"
  info "✓ 全 PC 共通の決まりと道具を受け取ってあります"
elif git -C "$BRAIN" merge-base --is-ancestor '@{u}' HEAD 2>/dev/null; then
  info "✓ 全 PC 共通の決まりと道具を受け取ってあります"   # 手元が先にある（受け取る物は無い）
else
  die "全 PC 共通の決まりと道具が、受け取り元と食い違っているので、新しくできません" "$FIX_ADMIN" "${BRAIN} に、受け取り元に無い変更がある（早送りできない）"
fi
[ -f "$BRAIN/wizard-setup.sh" ] || die "導入の本体が見当たりません" "$FIX_ADMIN" "${BRAIN}/wizard-setup.sh が無い"
exec /bin/bash "$BRAIN/wizard-setup.sh"
