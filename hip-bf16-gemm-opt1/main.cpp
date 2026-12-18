#include "bf16-gemm.hpp"
#include <cmath>


namespace {

using namespace bf16_gemm;
constexpr int K = 1024;
constexpr int TILE_SZ = 16;

__global__ void gemm(const Bf16* a, const Bf16* b, const float* c, float* d)
{
    //+1 padding to avoid lds bank conflicts
    __shared__ float tile_a[TILE_SZ][TILE_SZ + 1];
    __shared__ float tile_b[TILE_SZ][TILE_SZ + 1];

    const int local_row = threadIdx.y;
    const int local_col = threadIdx.x;
    const int row = blockIdx.y * TILE_SZ + local_row;
    const int col = blockIdx.x * TILE_SZ + local_col;

    float sum = c[row * N_ + col];

    for (int tile_k = 0; tile_k < K; tile_k += TILE_SZ) {
        tile_a[local_row][local_col] = static_cast<float>(a[row * K + tile_k + local_col]);
        tile_b[local_row][local_col] = static_cast<float>(b[(tile_k + local_row) * N_ + col]);
        __syncthreads();

        for (int k = 0; k < TILE_SZ; ++k) {
            sum = fmaf(tile_a[local_row][k], tile_b[k][local_col], sum);
        }
        //ensure all threads finish reading before loading next tile
        __syncthreads();
    }

    d[row * N_ + col] = sum;
}

void launch(const Bf16* a, const Bf16* b, const float* c, float* d)
{
    static_assert(M_ % TILE_SZ == 0 && N_ % TILE_SZ == 0 && K % TILE_SZ == 0);
    const dim3 block(TILE_SZ, TILE_SZ);
    const dim3 grid(N_ / TILE_SZ, M_ / TILE_SZ);
    gemm<<<grid, block>>>(a, b, c, d);
}

}

int main()
{
    return bf16_gemm::run<K>("hip-bf16-gemm-opt1", launch);
}