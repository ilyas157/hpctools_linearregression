#!/bin/bash
#SBATCH -J bench
#SBATCH -t 01:00:00
#SBATCH -N 1
#SBATCH -n 1
#SBATCH --mem=8G
#SBATCH -o bench_%j.out

# Compares the Task 1 baseline (commit a912188) with the current code
FLAGS="-O3 -march=native -std=gnu11"
REPS=3

module purge
module load cesga/2020 intel/2021.3.0
mkdir -p bin/base

# copy of src/ as it was in the baseline commit
git archive a912188 src | tar -x -C bin/base

for CC in gcc icc icx; do
  $CC $FLAGS -o bin/lr_base_$CC bin/base/src/*.c -lm
  $CC $FLAGS -o bin/lr_new_$CC  src/*.c -lm
done

for CFG in "20000 50" "50000 300" "2000 2000"; do
  for R in $(seq $REPS); do
    for CC in gcc icc icx; do
      for V in base new; do
        echo "### $CC $V $CFG rep$R"
        ./bin/lr_${V}_$CC $CFG 42 0.5 gauss | grep -E "Max|XtX|Total"
      done
    done
  done
done
