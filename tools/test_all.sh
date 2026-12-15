#!/usr/bin/env bash
# テストを 1 つの命令で全部(速い物 → 遅い物)。それぞれの「OK n・NG m」を足して、最後に合計の「OK n・NG m」(NG があれば終了コード 1)。
#   bash tools/test_all.sh            全部(約 25 分。ブラウザ版の書き出しと入口の更新の試しも)
#   bash tools/test_all.sh --quick    ブラウザ版(test_web・test_web_pair・test_web_stall・test_web_perf)と入口の更新(test_hot_update)を省く(約 5 分)
#   ONLY="rules online" bash tools/test_all.sh   名前を選んで(rules config online ui play2 crossplay web web_pair web_stall web_perf hot_update)
# 記録:/tmp/test_all/<名前>.log。新しいテストの命令を足すときは、下の STEPS に 1 行(最後に「OK n・NG m」を出す物)。
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT=${GODOT:-~/.tools/godot/godot}
QUICK=0; [ "${1:-}" = "--quick" ] && QUICK=1
LOGS=/tmp/test_all; mkdir -p $LOGS
cd "$ROOT"

# 名前|遅い(--quick で省く = 1)|命令
STEPS=(
  "config|0|python3 tools/apply_config.py --check"
  "rules|0|bash tools/setup_cloud.sh >/dev/null && $GODOT --headless --path game --import >/dev/null 2>&1; $GODOT --headless --path game -s res://tests/run_tests.gd"
  "online|0|bash tools/test_online.sh"
  "ui|0|bash tools/test_ui.sh"
  "play2|0|bash tools/test_play2.sh"
  "crossplay|0|bash tools/test_crossplay.sh"
  "web|1|bash tools/test_web.sh"
  "web_pair|1|bash tools/test_web_pair.sh"
  "web_stall|1|bash tools/test_web_stall.sh"
  "web_perf|1|bash tools/test_web_perf.sh"
  "hot_update|1|python3 tools/test_hot_update.py"
)

TOK=0; TNG=0; SUMMARY=()
for s in "${STEPS[@]}"; do
  IFS='|' read -r NAME SLOW CMD <<<"$s"
  [ -n "${ONLY:-}" ] && [[ " $ONLY " != *" $NAME "* ]] && continue
  [ $QUICK = 1 ] && [ "$SLOW" = 1 ] && { SUMMARY+=("$NAME:省いた(--quick)"); continue; }
  T0=$(date +%s)
  echo "=== $NAME"
  env -u ONLY bash -c "$CMD" >"$LOGS/$NAME.log" 2>&1; CODE=$?   # ONLY は test_web_stall.sh も使うので渡さない
  SEC=$(( $(date +%s) - T0 ))
  L=$(grep -aE "OK [0-9]+・NG [0-9]+" "$LOGS/$NAME.log" | tail -1)
  if [ "$NAME" = config ]; then   # apply_config --check は [OK]/[NG] の 1 行
    if grep -aq "^\[OK\]" "$LOGS/$NAME.log" && [ $CODE = 0 ]; then L="OK 1・NG 0"; else L="OK 0・NG 1"; fi
  fi
  if [ -z "$L" ]; then
    L="OK 0・NG 1"; echo "  最後まで動かなかった(終了コード $CODE・$LOGS/$NAME.log)"
  fi
  O=$(echo "$L" | sed -E 's/.*OK ([0-9]+)・NG ([0-9]+).*/\1/'); N=$(echo "$L" | sed -E 's/.*OK ([0-9]+)・NG ([0-9]+).*/\2/')
  [ "$N" = 0 ] && [ $CODE != 0 ] && { N=1; echo "  終了コード $CODE"; }
  grep -aE "^NG" "$LOGS/$NAME.log" | head -5
  echo "  OK $O・NG $N($SEC 秒)"
  TOK=$((TOK + O)); TNG=$((TNG + N)); SUMMARY+=("$NAME:OK $O・NG $N")
done
echo "--- ${SUMMARY[*]}"
echo "OK $TOK・NG $TNG"
[ $TNG = 0 ]
