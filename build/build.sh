#!/bin/bash
set -e
export NO_COLOR=0


#########################################
# Absolute path helper
#########################################
abs_path() {
  echo "$(cd "$(dirname "$1")"; pwd)/$(basename "$1")"
}

#########################################
# SCRIPT LOCATION = OUTPUT DIRECTORY (build/)
#########################################
OUTPUT_DIR=$(cd "$(dirname "$0")"; pwd)
mkdir -p "$OUTPUT_DIR"

# Log file
LOGFILE="$OUTPUT_DIR/build.log"
exec > >(
  sed -u 's/\x1b\[[0-9;]*[mK]//g' | tee "$LOGFILE"
) 2>&1

#########################################
# ARGUMENTS
#########################################
CIRCUIT_FILE_REL=${1:-../circuits/main.circom}
CIRCUIT_FILE=$(abs_path "$CIRCUIT_FILE_REL")
CIRCUIT_NAME=$(basename "$CIRCUIT_FILE" .circom)

#########################################
# PTAU DIRECTORIES
#########################################
POT_DEPTH=14

PTAU_ROOT="$OUTPUT_DIR/ptau"
PTAU_GROTH16_DIR="$PTAU_ROOT/groth16"
PTAU_PLONK_DIR="$PTAU_ROOT/plonk"
PTAU_FFLONK_DIR="$PTAU_ROOT/fflonk"

mkdir -p "$PTAU_ROOT" "$PTAU_GROTH16_DIR" "$PTAU_PLONK_DIR" "$PTAU_FFLONK_DIR"

# Shared phase1 / phase2 files
POT_PHASE1_INIT="$PTAU_ROOT/pot${POT_DEPTH}_0000.ptau"
POT_PHASE1_CONTRIB="$PTAU_ROOT/pot${POT_DEPTH}_0001.ptau"
POT_PHASE2_FINAL="$PTAU_ROOT/pot${POT_DEPTH}_final.ptau"

# Per-system copies of phase2 (for estética de rutas)
POT_GROTH16="$PTAU_GROTH16_DIR/pot${POT_DEPTH}_final.ptau"
POT_PLONK="$PTAU_PLONK_DIR/pot${POT_DEPTH}_final.ptau"
POT_FFLONK="$PTAU_FFLONK_DIR/pot${POT_DEPTH}_final.ptau"

echo "Script dir (output): $OUTPUT_DIR"
echo "Circuit file (abs):  $CIRCUIT_FILE"
echo "Circuit name:        $CIRCUIT_NAME"
echo "Log file:            $LOGFILE"

#########################################
# POWERS OF TAU (shared phase2)
#########################################
echo ""
echo "=========================================="
echo "[0] Generating Powers of Tau (shared phase2)"
echo "=========================================="

if [ ! -f "$POT_PHASE2_FINAL" ]; then
  START_PTAU=$(date +%s.%N)

  echo "→ Step 1: Initialize Powers of Tau"
  snarkjs --no-color powersoftau new bn128 $POT_DEPTH "$POT_PHASE1_INIT" -v

  echo "→ Step 2: Contribute"
  snarkjs powersoftau contribute "$POT_PHASE1_INIT" "$POT_PHASE1_CONTRIB" \
    -e="local-ptau" > /dev/null

  echo "→ Step 3: Prepare phase2"
  snarkjs powersoftau prepare phase2 "$POT_PHASE1_CONTRIB" "$POT_PHASE2_FINAL" > /dev/null

  END_PTAU=$(date +%s.%N)
  PTAU_TIME=$(echo "$END_PTAU - $START_PTAU" | bc -l)
  echo "✅ PTAU (phase2) generated in $PTAU_TIME s"
else
  echo "Shared phase2 PTAU already exists: $POT_PHASE2_FINAL"
  PTAU_TIME="already existed"
fi

# Copiar el phase2 a las carpetas de cada sistema
for dest in "$POT_GROTH16" "$POT_PLONK" "$POT_FFLONK"; do
  dest_dir=$(dirname "$dest")
  mkdir -p "$dest_dir"
  if [ ! -f "$dest" ]; then
    cp "$POT_PHASE2_FINAL" "$dest"
  fi
done

#########################################
# CIRCOM COMPILATION
#########################################
echo ""
echo "=========================================="
echo "[1] Compiling circuit"
echo "=========================================="

START_COMPILE=$(date +%s.%N)

circom "$CIRCUIT_FILE" --r1cs --wasm --sym -o "$OUTPUT_DIR"

END_COMPILE=$(date +%s.%N)
COMPILE_TIME=$(echo "$END_COMPILE - $START_COMPILE" | bc -l)
echo "⏱ Compilation: $COMPILE_TIME s"

#########################################
# PATHS TO GENERATED FILES
#########################################
R1CS="$OUTPUT_DIR/${CIRCUIT_NAME}.r1cs"
WASM="$OUTPUT_DIR/${CIRCUIT_NAME}_js/${CIRCUIT_NAME}.wasm"

# Groth16 artifacts
ZKEY0_GROTH16="$OUTPUT_DIR/${CIRCUIT_NAME}_groth16_0000.zkey"
ZKEY_GROTH16="$OUTPUT_DIR/${CIRCUIT_NAME}_groth16_final.zkey"
VK_GROTH16="$OUTPUT_DIR/verification_key_groth16.json"

# Plonk artifacts
ZKEY_PLONK="$OUTPUT_DIR/${CIRCUIT_NAME}_plonk_final.zkey"
VK_PLONK="$OUTPUT_DIR/verification_key_plonk.json"

# Fflonk artifacts
ZKEY_FFLONK="$OUTPUT_DIR/${CIRCUIT_NAME}_fflonk_final.zkey"
VK_FFLONK="$OUTPUT_DIR/verification_key_fflonk.json"

#########################################
# GROTH16 SETUP
#########################################
echo ""
echo "=========================================="
echo "[2] Groth16 setup"
echo "=========================================="

START_SETUP_G16=$(date +%s.%N)

snarkjs groth16 setup "$R1CS" "$POT_GROTH16" "$ZKEY0_GROTH16"
snarkjs zkey contribute "$ZKEY0_GROTH16" "$ZKEY_GROTH16" \
  -e="local-setup-groth16" > /dev/null
snarkjs zkey export verificationkey "$ZKEY_GROTH16" "$VK_GROTH16" > /dev/null

END_SETUP_G16=$(date +%s.%N)
SETUP_G16_TIME=$(echo "$END_SETUP_G16 - $START_SETUP_G16" | bc -l)
echo "Groth16 setup: $SETUP_G16_TIME s"

#########################################
# PLONK SETUP
#########################################
echo ""
echo "=========================================="
echo "[3] Plonk setup"
echo "=========================================="

START_SETUP_PLONK=$(date +%s.%N)

snarkjs plonk setup "$R1CS" "$POT_PLONK" "$ZKEY_PLONK"
snarkjs zkey export verificationkey "$ZKEY_PLONK" "$VK_PLONK" > /dev/null

END_SETUP_PLONK=$(date +%s.%N)
SETUP_PLONK_TIME=$(echo "$END_SETUP_PLONK - $START_SETUP_PLONK" | bc -l)
echo "Plonk setup: $SETUP_PLONK_TIME s"

#########################################
# FFLONK SETUP
#########################################
echo ""
echo "=========================================="
echo "[4] Fflonk setup"
echo "=========================================="

START_SETUP_FFLONK=$(date +%s.%N)

snarkjs fflonk setup "$R1CS" "$POT_FFLONK" "$ZKEY_FFLONK"
snarkjs zkey export verificationkey "$ZKEY_FFLONK" "$VK_FFLONK" > /dev/null

END_SETUP_FFLONK=$(date +%s.%N)
SETUP_FFLONK_TIME=$(echo "$END_SETUP_FFLONK - $START_SETUP_FFLONK" | bc -l)
echo "⏱ Fflonk setup: $SETUP_FFLONK_TIME s"

#########################################
# DONE
#########################################
echo ""
echo "=========================================="
echo "BUILD DONE"
echo "=========================================="
echo "Circuit file        : $CIRCUIT_FILE"
echo "Output directory    : $OUTPUT_DIR"
echo "R1CS                : $R1CS"
echo "WASM                : $WASM"
echo ""
echo "Groth16 zkey        : $ZKEY_GROTH16"
echo "Groth16 vk          : $VK_GROTH16"
echo "Plonk zkey          : $ZKEY_PLONK"
echo "Plonk vk            : $VK_PLONK"
echo "Fflonk zkey         : $ZKEY_FFLONK"
echo "Fflonk vk           : $VK_FFLONK"
echo ""
echo "Shared PTAU (phase2): $POT_PHASE2_FINAL"
echo "Groth16 PTAU        : $POT_GROTH16"
echo "Plonk PTAU          : $POT_PLONK"
echo "Fflonk PTAU         : $POT_FFLONK"
echo ""
echo "PTAU time           : $PTAU_TIME"
echo "Compile time        : $COMPILE_TIME"
echo "Groth16 setup time  : $SETUP_G16_TIME"
echo "Plonk setup time    : $SETUP_PLONK_TIME"
echo "Fflonk setup time   : $SETUP_FFLONK_TIME"
echo ""
echo "Log file            : $LOGFILE"
echo "=========================================="
