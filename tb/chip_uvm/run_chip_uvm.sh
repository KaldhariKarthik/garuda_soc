#!/bin/bash
# run_chip_uvm.sh <name> <mode> <hex> [maxus] [blocks] [uvm test] - one program on the UVM chip bench
# (G6 6.1). Compiles once per tree into sim/chip_uvm/xcelium.d (pass COMPILE=1 to force),
# then runs (EXTRA = further plusargs, e.g. +SEED=3); PASS needs RESULT: PASSED, no *E/*F (bar IMPDLL), no [FAIL] or SVA-FAIL line.
# Run from the repository root after `. scripts/setup_env.sh`. Xcelium 22.09 since 2026-12-24: the
# C2S licence has no Incisive features (flow/mk/common.mk run_uvm).
set -u
N=$1; MODE=$2; HEX=$3; MAXUS=${4:-2000}; BLOCKS=${5:-}; TEST=${6:-chip_base_test}
D=sim/chip_uvm; mkdir -p "$D/$N"
XRUN=${XRUN2209:-/home/install/XCELIUM2209/tools/bin/xrun}
COMMON="-64bit -xmerror CUVDSI -uvm -uvmhome CDNS-1.2 -xmlibdirname $D/xcelium.d \
        -coverage all -covoverwrite -covworkdir $D/cov_work -covscope chip_uvm"
if [ "${COMPILE:-0}" = 1 ] || [ ! -d "$D/xcelium.d" ]; then
    rm -rf "${D:?}/INCA_libs" "${D:?}/xcelium.d"
    $XRUN $COMMON -f rtl/common/filelist_pkg.f -f tb/chip_uvm/filelist_chip_uvm.f -top tb_chip_uvm \
        -elaborate -l "$D/compile.log" < /dev/null > /dev/null 2>&1 || { echo "chip_uvm $N FAIL (compile, $D/compile.log)"; exit 1; }
fi
L="$D/$N/irun.log"
$XRUN $COMMON -R -covtest "$N" +UVM_TESTNAME="$TEST" +MODE="$MODE" +TEST="$HEX" +MAXUS="$MAXUS" ${BLOCKS:++BLOCKS=$BLOCKS} ${PLANT:++PLANT=$PLANT} ${EXTRA:-} -l "$L" < /dev/null > /dev/null 2>&1
if grep -q 'RESULT: PASSED' "$L" && [ "$(grep -E '\*[EF],' "$L" | grep -vc IMPDLL)" = 0 ] && ! grep -qE 'SVA-FAIL|^\[FAIL\]' "$L"; then
    echo "chip_uvm $N PASS"
else
    echo "chip_uvm $N FAIL ($L)"; exit 1
fi
