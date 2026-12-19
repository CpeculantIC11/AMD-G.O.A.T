#!/bin/bash
# Linux: run llama-bench and log GPU power, temperatures, clock, VRAM and free RAM once per second.
# The CSV is synced every second, so it survives a sudden power-off (useful when tuning limits).
# usage: BUILD_DIR=<build>/bin MODELS_DIR=~/models [ROCM_DIR=...] [OUT_DIR=results] ./run_bench.sh <name> <llama-bench args...>
# example (published settings):
#   ./run_bench.sh native_b13219 -ncmoe 30 -fa 1 -ctk q8_0 -ctv q8_0 -b 2048 -ub 2048 -t 6 -lm dio -p 2048 -n 128 -d 0,32768,65536 -r 2
# Optional safety checks before the run (set CHECK_LIMITS=1): power cap <= 256 W, max sclk <= SMAX_LIMIT MHz,
# negative voltage offset. They read /sys/class/drm and need the amdgpu overdrive interface.
set -u
B=${BUILD_DIR:?set BUILD_DIR to the folder with llama-bench}
: "${MODELS_DIR:?set MODELS_DIR}"
[ -n "${ROCM_DIR:-}" ] && export LD_LIBRARY_PATH="$ROCM_DIR/lib:$ROCM_DIR/llvm/lib:${LD_LIBRARY_PATH:-}"
O=$(realpath -m "${OUT_DIR:-results}"); mkdir -p "$O"
M=${MODEL:-$MODELS_DIR/luce/LuceQwen4-35B-Fast-UD-Q4_K_XL-00001-of-00002.gguf}
name=${1:?usage: run_bench.sh <name> <llama-bench args...>}; shift
# first AMD GPU (vendor 0x1002) with a hwmon folder
G=""
for d in /sys/class/drm/card*/device; do
  [ "$(cat "$d/vendor" 2>/dev/null)" = "0x1002" ] && ls "$d"/hwmon/hwmon* >/dev/null 2>&1 && { G=$(realpath "$d"); break; }
done
[ -z "$G" ] && { echo "STOP: no AMD GPU found in /sys/class/drm"; exit 1; }
H=$(echo "$G"/hwmon/hwmon*)
if [ "${CHECK_LIMITS:-0}" = 1 ]; then
  cap=$(cat "$H/power1_cap")
  if [ "$cap" -gt 256000000 ]; then echo "STOP: power cap is $cap uW, expected <= 256 W"; exit 2; fi
  OD=$G/pp_od_clk_voltage
  if [ ! -r "$OD" ]; then echo "STOP: $OD not available, clock/voltage limits are not set"; exit 4; fi
  smax=$(awk '/^OD_SCLK/{f=1;next} /^OD_/{f=0} f&&/^1:/{gsub(/[^0-9]/,"",$2);print $2}' "$OD")
  voff=$(awk '/^OD_VDDGFX_OFFSET/{f=1;next} /^OD_/{f=0} f&&/mV/{gsub(/[^-0-9]/,"",$1);print $1}' "$OD")
  if [ -z "$smax" ] || [ "$smax" -gt "${SMAX_LIMIT:-2200}" ]; then echo "STOP: max sclk is '$smax' MHz"; exit 5; fi
  if [ -z "$voff" ] || [ "$voff" -ge 0 ]; then echo "STOP: voltage offset is '$voff' mV, expected negative"; exit 6; fi
fi
if pgrep -x llama-server >/dev/null || pgrep -x llama-bench >/dev/null; then echo "STOP: another llama process is running"; exit 3; fi
cd "$B" || exit 1
( echo "time,power_uW,edge_mC,junction_mC,mem_mC,sclk_Hz,vram_B,ram_avail_kB"
  while :; do
    echo "$(date +%T),$(cat $H/power1_average),$(cat $H/temp1_input),$(cat $H/temp2_input),$(cat $H/temp3_input),$(cat $H/freq1_input),$(cat $G/mem_info_vram_used),$(awk '/MemAvailable/{print $2}' /proc/meminfo)"
    sync -d "$O/$name.csv" 2>/dev/null; sleep 1
  done ) > "$O/$name.csv" &
mon=$!
trap 'kill $mon 2>/dev/null' EXIT
{ date; echo "./llama-bench -m <model> $*"; ./llama-bench --version 2>&1 | grep -a -E "version|built"; } > "$O/$name.log"
./llama-bench -m "$M" "$@" >> "$O/$name.log" 2>&1 &
bp=$!
for i in $(seq 1 120); do
  kill -0 $bp 2>/dev/null || break
  if grep -q libggml-hip /proc/$bp/maps 2>/dev/null; then
    { echo "--- loaded libs ---"; awk '{print $6}' /proc/$bp/maps | grep -E "\.so" | sort -u | xargs -n1 basename | grep -E "ggml|llama|amdhip|hsa-runtime|hipblas|rocblas"; echo "---"; } >> "$O/$name.log"; break
  fi
  sleep 1
done
wait $bp
rc=$?
echo "exit=$rc" >> "$O/$name.log"; date >> "$O/$name.log"; sync
exit $rc
