#!/bin/bash
# Vectorization reports for the 3 compilers (compile only, no run)
module purge
module load cesga/2020 intel/2021.3.0
mkdir -p prof

for F in gemm gaussian; do
  # gcc: -fopt-info-vec = vectorized loops, -fopt-info-vec-missed = not vectorized + reason
  gcc -O3 -march=native -std=gnu11 -fopt-info-vec -fopt-info-vec-missed \
      -c src/$F.c -o /dev/null 2> prof/vec_gcc_$F.txt

  # icc: report level 3, only the vectorization phase
  icc -O3 -march=native -std=gnu11 -qopt-report=3 -qopt-report-phase=vec \
      -qopt-report-file=prof/vec_icc_$F.txt -c src/$F.c -o /dev/null

  # icx (LLVM-based): -Rpass flags from the slides
  icx -O3 -march=native -std=gnu11 -Rpass=loop-vectorize -Rpass-missed=loop-vectorize \
      -Rpass-analysis=loop-vectorize -c src/$F.c -o /dev/null 2> prof/vec_icx_$F.txt
done
