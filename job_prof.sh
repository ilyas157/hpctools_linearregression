#!/bin/bash
#SBATCH -J prof
#SBATCH -t 02:00:00
#SBATCH -N 1
#SBATCH -n 1
#SBATCH --mem=8G
#SBATCH -o prof_%j.out

SRC="src/linreg.c src/gemm.c src/gemv.c src/gaussian.c src/gaussjordan.c src/rng.c"
module purge
module load cesga/2020 intel/2021.3.0
module load valgrind
mkdir -p bin prof

echo "===== A) gprof ====="
gcc -O2 -march=native -pg -std=gnu11 -o bin/lr_gprof $SRC -lm
for CFG in "20000 50" "50000 300" "2000 2000"; do
  TAG=$(echo $CFG | tr ' ' '_')
  ./bin/lr_gprof $CFG 42 0.5 gauss > /dev/null
  gprof -b bin/lr_gprof gmon.out > prof/gprof_$TAG.txt
done

echo "===== B) perf stat ====="
gcc -O2 -march=native -g -std=gnu11 -o bin/lr_O2 $SRC -lm
for CFG in "20000 50" "50000 300" "2000 2000"; do
  TAG=$(echo $CFG | tr ' ' '_')
  perf stat -o prof/perf_$TAG.txt \
    -e cycles,instructions,L1-dcache-loads,L1-dcache-load-misses,LLC-loads,LLC-load-misses \
    -e cpu/event=0xc7,umask=0x01,name=fp_scalar_double/,cpu/event=0xc7,umask=0x10,name=fp_256b_packed_double/,cpu/event=0xc7,umask=0x40,name=fp_512b_packed_double/ \
    ./bin/lr_O2 $CFG 42 0.5 gauss
  perf stat -r 5 -o prof/perf_r5_$TAG.txt -e cycles,instructions \
    ./bin/lr_O2 $CFG 42 0.5 gauss > /dev/null
done

echo "===== B2) perf record + annotate ====="
perf record -o prof/perf.data ./bin/lr_O2 50000 300 42 0.5 gauss
perf annotate -i prof/perf.data --stdio compute_XtX > prof/perf_annotate_XtX.txt

echo "===== C) cachegrind ====="
gcc -O2 -march=haswell -g -std=gnu11 -o bin/lr_vg $SRC -lm
for CFG in "20000 50" "50000 300"; do
  TAG=$(echo $CFG | tr ' ' '_')
  valgrind --tool=cachegrind --cachegrind-out-file=prof/cg_$TAG.out \
    ./bin/lr_vg $CFG 42 0.5 gauss
  cg_annotate --auto=yes prof/cg_$TAG.out > prof/cg_$TAG.txt
done

echo "===== D) Advisor + VTune ====="
module load advisor/2021.4.0 vtune/2022.1.0

advisor --collect=roofline --project-dir=adv_base -- ./bin/lr_O2 50000 300 42 0.5 gauss
advisor --report=roofline --project-dir=adv_base --report-output=prof/roofline_base.html
advisor --report=survey --project-dir=adv_base --format=text --report-output=prof/survey_base.txt

vtune -collect hotspots -result-dir vt_base -- ./bin/lr_O2 50000 300 42 0.5 gauss
vtune -report hotspots -result-dir vt_base -format text -report-output prof/vtune_hot_base.txt

echo "===== E) Advisor MAP on the XtX inner loop (gemm.c line 23) ====="
advisor --collect=survey --project-dir=adv_map -- ./bin/lr_O2 20000 50 42 0.5 gauss
advisor --collect=map --project-dir=adv_map --mark-up-list=gemm.c:23 -- ./bin/lr_O2 20000 50 42 0.5 gauss
advisor --report=map --project-dir=adv_map --format=text --report-output=prof/map_base.txt
