#!/bin/bash
set -e

##############################################
# CONFIG
##############################################

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
LOG_BASE_DIR="$ROOT_DIR/benchmark/logs"

CIRCUIT_NAME="${1:-main}"
RUNS="${2:-10}"

# Pre-generated artifacts
WASM="$BUILD_DIR/${CIRCUIT_NAME}_js/${CIRCUIT_NAME}.wasm"
WITGEN="$BUILD_DIR/${CIRCUIT_NAME}_js/generate_witness.js"
INPUT_JSON="$BUILD_DIR/input.json"
WITNESS_WTN="$BUILD_DIR/witness.wtns"

# System-specific zkeys
ZKEY_G16="$BUILD_DIR/${CIRCUIT_NAME}_groth16_final.zkey"
VK_G16="$BUILD_DIR/verification_key_groth16.json"

ZKEY_PLONK="$BUILD_DIR/${CIRCUIT_NAME}_plonk_final.zkey"
VK_PLONK="$BUILD_DIR/verification_key_plonk.json"

ZKEY_FFLONK="$BUILD_DIR/${CIRCUIT_NAME}_fflonk_final.zkey"
VK_FFLONK="$BUILD_DIR/verification_key_fflonk.json"


##############################################
# TIMESTAMP DIRECTORY FOR THIS RUN
##############################################

TS="$(date +"%Y%m%d-%H%M%S")"
LOG_DIR="$LOG_BASE_DIR/$TS"
mkdir -p "$LOG_DIR"

MASTER_LOG="$LOG_DIR/master.log"

echo "[INFO] Logs stored under: $LOG_DIR"
exec > >(tee "$MASTER_LOG") 2>&1


##############################################
# CHECKS
##############################################

if [ ! -f "$WASM" ] || [ ! -f "$WITGEN" ]; then
  echo "[ERROR] wasm or generate_witness.js not found."
  exit 1
fi

if [ ! -f "$INPUT_JSON" ]; then
  echo "[ERROR] Missing build/input.json"
  exit 1
fi


##############################################
# PEAK RSS MONITOR (FIXED)
##############################################
monitor_rss() {
  local pid="$1"
  local max=0
  while [ -d "/proc/$pid" ]; do
    if rss=$(grep -s "VmHWM:" /proc/$pid/status | awk '{print $2}'); then
      if [ -n "$rss" ] && [ "$rss" -gt "$max" ]; then
        max="$rss"
      fi
    fi
    sleep 0.01
  done
  echo "$max"
}

##############################################
# MEASUREMENT FUNCTION (TIME FIX PRESERVED)
##############################################
measure() {
  local label="$1"; shift
  local runs="$1"; shift
  local logfile="$1"; shift
  local cmd=( "$@" )

  echo
  echo "[BENCH] $label (${runs} runs)"
  echo "[BENCH] Log: $logfile"
  echo > "$logfile"

  local total=0

  for ((i=1; i<=runs; i++)); do
    local start end elapsed peak pid

    start=$(date +%s%3N)

    # RUN PROCESS IN BACKGROUND (unchanged)
    "${cmd[@]}" >> "$logfile" 2>&1 &
    pid=$!

    # FIXED PEAK MEM
    peak=$(monitor_rss "$pid")

    wait "$pid"
    end=$(date +%s%3N)

    elapsed=$((end - start))

    echo "  run $i: ${elapsed} ms | mem: $((peak / 1024)) MB" | tee -a "$logfile"
    total=$((total + elapsed))
  done

  echo "  avg: $((total / runs)) ms" | tee -a "$logfile"
  echo
}

##############################################
# HEADER
##############################################

echo "[INFO] Root dir:   $ROOT_DIR"
echo "[INFO] Build dir:  $BUILD_DIR"
echo "[INFO] Circuit:    $CIRCUIT_NAME"
echo "[INFO] Runs:       $RUNS"
echo


##############################################
# 1) WITNESS GENERATION
##############################################

measure "witness generation" "$RUNS" "$LOG_DIR/witness.log" \
  node "$WITGEN" "$WASM" "$INPUT_JSON" "$WITNESS_WTN"


##############################################
# 2) GROTH16
##############################################
if [ -f "$ZKEY_G16" ]; then
  measure "groth16 prove" "$RUNS" "$LOG_DIR/prove_groth16.log" \
    snarkjs groth16 prove "$ZKEY_G16" "$WITNESS_WTN" "$LOG_DIR/proof_g16.json" "$LOG_DIR/public_g16.json"

  measure "groth16 verify" "$RUNS" "$LOG_DIR/verify_groth16.log" \
    snarkjs groth16 verify "$VK_G16" "$LOG_DIR/public_g16.json" "$LOG_DIR/proof_g16.json"
else
  echo "[SKIP] Groth16: zkey not found"
fi


##############################################
# 3) PLONK
##############################################
if [ -f "$ZKEY_PLONK" ]; then
  measure "plonk prove" "$RUNS" "$LOG_DIR/prove_plonk.log" \
    snarkjs plonk prove "$ZKEY_PLONK" "$WITNESS_WTN" "$LOG_DIR/proof_plonk.json" "$LOG_DIR/public_plonk.json"

  measure "plonk verify" "$RUNS" "$LOG_DIR/verify_plonk.log" \
    snarkjs plonk verify "$VK_PLONK" "$LOG_DIR/public_plonk.json" "$LOG_DIR/proof_plonk.json"
else
  echo "[SKIP] Plonk: zkey not found"
fi


##############################################
# 4) FFLONK
##############################################
if [ -f "$ZKEY_FFLONK" ]; then
  measure "fflonk prove" "$RUNS" "$LOG_DIR/prove_fflonk.log" \
    snarkjs fflonk prove "$ZKEY_FFLONK" "$WITNESS_WTN" "$LOG_DIR/proof_fflonk.json" "$LOG_DIR/public_fflonk.json"

  measure "fflonk verify" "$RUNS" "$LOG_DIR/verify_fflonk.log" \
    snarkjs fflonk verify "$VK_FFLONK" "$LOG_DIR/public_fflonk.json" "$LOG_DIR/proof_fflonk.json"
else
  echo "[SKIP] Fflonk: zkey not found"
fi


##############################################
# END
##############################################

echo
echo "[DONE] All logs written under:"
echo "       $LOG_DIR"
