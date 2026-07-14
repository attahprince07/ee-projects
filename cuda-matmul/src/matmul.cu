// matmul.cu
// Matrix multiplication three ways: CPU reference, naive CUDA kernel,
// and a shared-memory tiled CUDA kernel. Benchmarks all three and
// verifies the GPU results against the CPU reference.
//
// Build:  nvcc -O3 -o matmul matmul.cu
// Run:    ./matmul [N]        (default N = 1024, matrices are N x N)

#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <cuda_runtime.h>

#define TILE 32  // tile edge, matches a 32x32 thread block

#define CUDA_CHECK(call)                                                 \
    do {                                                                 \
        cudaError_t err = (call);                                        \
        if (err != cudaSuccess) {                                        \
            fprintf(stderr, "CUDA error %s at %s:%d\n",                  \
                    cudaGetErrorString(err), __FILE__, __LINE__);        \
            exit(1);                                                     \
        }                                                                \
    } while (0)

// ---------------------------------------------------------------
// CPU reference (i-k-j loop order for better cache behavior)
// ---------------------------------------------------------------
void matmul_cpu(const float* A, const float* B, float* C, int n) {
    for (int i = 0; i < n; ++i) {
        for (int j = 0; j < n; ++j) C[i * n + j] = 0.0f;
        for (int k = 0; k < n; ++k) {
            float a = A[i * n + k];
            for (int j = 0; j < n; ++j)
                C[i * n + j] += a * B[k * n + j];
        }
    }
}

// ---------------------------------------------------------------
// Naive kernel: one thread per output element, every operand
// fetched from global memory.
// ---------------------------------------------------------------
__global__ void matmul_naive(const float* A, const float* B, float* C, int n) {
    int row = blockIdx.y * blockDim.y + threadIdx.y;
    int col = blockIdx.x * blockDim.x + threadIdx.x;
    if (row >= n || col >= n) return;

    float acc = 0.0f;
    for (int k = 0; k < n; ++k)
        acc += A[row * n + k] * B[k * n + col];
    C[row * n + col] = acc;
}

// ---------------------------------------------------------------
// Tiled kernel: each block stages a TILE x TILE tile of A and B
// into shared memory, so each global-memory word is reused TILE
// times instead of fetched once per multiply.
// ---------------------------------------------------------------
__global__ void matmul_tiled(const float* A, const float* B, float* C, int n) {
    __shared__ float As[TILE][TILE];
    __shared__ float Bs[TILE][TILE];

    int row = blockIdx.y * TILE + threadIdx.y;
    int col = blockIdx.x * TILE + threadIdx.x;

    float acc = 0.0f;
    for (int t = 0; t < (n + TILE - 1) / TILE; ++t) {
        int a_col = t * TILE + threadIdx.x;
        int b_row = t * TILE + threadIdx.y;

        As[threadIdx.y][threadIdx.x] =
            (row < n && a_col < n) ? A[row * n + a_col] : 0.0f;
        Bs[threadIdx.y][threadIdx.x] =
            (b_row < n && col < n) ? B[b_row * n + col] : 0.0f;

        __syncthreads();

        #pragma unroll
        for (int k = 0; k < TILE; ++k)
            acc += As[threadIdx.y][k] * Bs[k][threadIdx.x];

        __syncthreads();
    }

    if (row < n && col < n)
        C[row * n + col] = acc;
}

// ---------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------
static float max_abs_diff(const float* x, const float* y, int count) {
    float m = 0.0f;
    for (int i = 0; i < count; ++i) {
        float d = fabsf(x[i] - y[i]);
        if (d > m) m = d;
    }
    return m;
}

static double gflops(int n, float ms) {
    return (2.0 * n * n * n) / (ms * 1e6);
}

int main(int argc, char** argv) {
    int n = (argc > 1) ? atoi(argv[1]) : 1024;
    size_t bytes = (size_t)n * n * sizeof(float);
    printf("Matrix size: %d x %d (%.1f MB per matrix)\n", n, n, bytes / 1e6);

    float *hA = (float*)malloc(bytes), *hB = (float*)malloc(bytes);
    float *hC_cpu = (float*)malloc(bytes), *hC_gpu = (float*)malloc(bytes);
    srand(42);
    for (int i = 0; i < n * n; ++i) {
        hA[i] = (float)rand() / RAND_MAX;
        hB[i] = (float)rand() / RAND_MAX;
    }

    // CPU reference (skip timing pain for very large n)
    cudaEvent_t t0, t1;
    CUDA_CHECK(cudaEventCreate(&t0));
    CUDA_CHECK(cudaEventCreate(&t1));

    CUDA_CHECK(cudaEventRecord(t0));
    matmul_cpu(hA, hB, hC_cpu, n);
    CUDA_CHECK(cudaEventRecord(t1));
    CUDA_CHECK(cudaEventSynchronize(t1));
    float ms_cpu;
    CUDA_CHECK(cudaEventElapsedTime(&ms_cpu, t0, t1));
    printf("CPU reference : %8.2f ms  (%6.1f GFLOP/s)\n", ms_cpu, gflops(n, ms_cpu));

    float *dA, *dB, *dC;
    CUDA_CHECK(cudaMalloc(&dA, bytes));
    CUDA_CHECK(cudaMalloc(&dB, bytes));
    CUDA_CHECK(cudaMalloc(&dC, bytes));
    CUDA_CHECK(cudaMemcpy(dA, hA, bytes, cudaMemcpyHostToDevice));
    CUDA_CHECK(cudaMemcpy(dB, hB, bytes, cudaMemcpyHostToDevice));

    dim3 block(TILE, TILE);
    dim3 grid((n + TILE - 1) / TILE, (n + TILE - 1) / TILE);

    // Naive kernel (warm-up run, then timed run)
    matmul_naive<<<grid, block>>>(dA, dB, dC, n);
    CUDA_CHECK(cudaDeviceSynchronize());
    CUDA_CHECK(cudaEventRecord(t0));
    matmul_naive<<<grid, block>>>(dA, dB, dC, n);
    CUDA_CHECK(cudaEventRecord(t1));
    CUDA_CHECK(cudaEventSynchronize(t1));
    float ms_naive;
    CUDA_CHECK(cudaEventElapsedTime(&ms_naive, t0, t1));
    CUDA_CHECK(cudaMemcpy(hC_gpu, dC, bytes, cudaMemcpyDeviceToHost));
    printf("GPU naive     : %8.2f ms  (%6.1f GFLOP/s)  max err %.2e\n",
           ms_naive, gflops(n, ms_naive), max_abs_diff(hC_cpu, hC_gpu, n * n));

    // Tiled kernel (warm-up run, then timed run)
    matmul_tiled<<<grid, block>>>(dA, dB, dC, n);
    CUDA_CHECK(cudaDeviceSynchronize());
    CUDA_CHECK(cudaEventRecord(t0));
    matmul_tiled<<<grid, block>>>(dA, dB, dC, n);
    CUDA_CHECK(cudaEventRecord(t1));
    CUDA_CHECK(cudaEventSynchronize(t1));
    float ms_tiled;
    CUDA_CHECK(cudaEventElapsedTime(&ms_tiled, t0, t1));
    CUDA_CHECK(cudaMemcpy(hC_gpu, dC, bytes, cudaMemcpyDeviceToHost));
    printf("GPU tiled     : %8.2f ms  (%6.1f GFLOP/s)  max err %.2e\n",
           ms_tiled, gflops(n, ms_tiled), max_abs_diff(hC_cpu, hC_gpu, n * n));

    printf("Speedup tiled vs naive: %.2fx | tiled vs CPU: %.1fx\n",
           ms_naive / ms_tiled, ms_cpu / ms_tiled);

    cudaFree(dA); cudaFree(dB); cudaFree(dC);
    free(hA); free(hB); free(hC_cpu); free(hC_gpu);
    return 0;
}
