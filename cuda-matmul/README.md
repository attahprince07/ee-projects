# CUDA Matrix Multiplication: Naive vs Shared-Memory Tiling

A hands-on study of why memory access patterns dominate GPU performance. Three implementations of C = A x B for N x N float matrices:

1. **CPU reference** with cache-friendly i-k-j loop ordering, used for correctness checking and a baseline
2. **Naive CUDA kernel**: one thread per output element, every operand fetched from global memory
3. **Tiled CUDA kernel**: each 32x32 thread block stages tiles of A and B into shared memory, so every global-memory word is reused 32 times instead of once

## Why the tiled kernel wins

The naive kernel performs 2N global loads per output element, so the whole multiply reads 2N^3 words from DRAM. The tiled version cooperatively loads each tile once and reuses it across the block, cutting global traffic by a factor of the tile edge (32x here). Since matmul at these sizes is memory-bound in the naive form, that reuse translates almost directly into speedup, which is the same arithmetic-intensity argument the roofline model formalizes.

The kernel also pads out-of-range tile elements with zeros, so it handles matrix sizes that are not multiples of the tile edge.

## Building and running

Requires the CUDA toolkit and an NVIDIA GPU.

```sh
make        # builds ./matmul
./matmul 1024
./matmul 2048
```

The program times all three versions with CUDA events (with a warm-up launch before each timed launch), reports GFLOP/s, and verifies both GPU results against the CPU reference with a max-abs-diff check.

## Results

Fill in after running on your hardware, e.g.:

| N | CPU (ms) | Naive (ms) | Tiled (ms) | Tiled speedup vs naive |
|---|---|---|---|---|
| 1024 | | | | |
| 2048 | | | | |

## Things to try next

- Sweep TILE (8, 16, 32) and watch occupancy vs shared-memory tradeoffs
- Register blocking: compute a 2x2 patch of C per thread
- Compare against cuBLAS to see how far hand tuning gets you
- Profile with Nsight Compute and confirm the DRAM-traffic reduction directly
