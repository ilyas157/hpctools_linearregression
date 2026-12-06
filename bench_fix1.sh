#!/bin/bash
#SBATCH -J bench
#SBATCH -t 00:30:00
#SBATCH -N 1
#SBATCH -n 1
#SBATCH --mem=8G
#SBATCH -o bench_fix1_%j.out

module purge
module load cesga/2020 intel/2021.3.0
mkdir -p bin

COMMON="src/linreg.c src/gemv.c src/gaussian.c src/gaussjordan.c src/rng.c"

# old gemm.c (before Fix 1) taken from commit a912188
git show a912188:src/gemm.c > bin/gemm_base.c

# build both versions
gcc -O3 -march=native -std=gnu11 -Isrc -o bin/lr_base $COMMON bin/gemm_base.c -lm
gcc -O3 -march=native -std=gnu11 -Isrc -o bin/lr_fix1 $COMMON src/gemm.c -lm

# run both, 3 times each, on the 3 configs
for CFG in "20000 50" "50000 300" "2000 2000"; do
  for R in 1 2 3; do
    for V in base fix1; do
      echo "### $V $CFG rep$R"
      ./bin/lr_$V $CFG 42 0.5 gauss | grep -E "Max|XtX|Total"
    done
  done
done
