#include "../hip-bf16-gemm-1024x512x1024/bf16-gemm.hpp"

#include <cmath>

namespace {

using namespace bf16_gemm;
constexpr int K = 1024;
constexpr int BLK_DIM = 16;
constexpr int TILE_SZ = BLK_DIM * 2; // 32x32 tile per thread block

__global__ void gemm(const Bf16* a, const Bf16* b, const float* c, float* d)
{
    // +1 padding avoids LDS bank conflicts
    __shared__ float tile_a[TILE_SZ][TILE_SZ + 1];
    __shared__ float tile_b[TILE_SZ][TILE_SZ + 1];

    const int local_row = threadIdx.y;
    const int local_col = threadIdx.x;
    const int base_row = blockIdx.y * tile_size + local_row;
    const int base_col = blockIdx.x * tile_size + local_col;

    float sum[2][2];
    for (int i = 0; i < 2; ++i) {
        for (int j = 0; j < 2; ++j) {
            sum[i][j] = c[(base_row + i * block_dim) * N + (base_col + j * block_dim)];
        }
    }

    for (int tile_k = 0; tile_k < K; tile_k += TILE_SZ) {
        // each thread loads 2x2 elements cooperatively into LDS
        for (int i = 0; i < 2; ++i) {
            for (int j = 0; j < 2; ++j) {
                const int row_off = i * BLK_DIM;
                const int col_off = j * BLK_DIM;
                tile_a[local_row + row_off][local_col + col_off] =
                    static_cast<float>(a[(base_row + row_off) * K + tile_k + local_col + col_off]);
                tile_b[local_row + row_off][local_col + col_off] =
                    static_cast<float>(b[(tile_k + local_row + row_off) * N + (base_col + col_off)]);
            }
        }
        __syncthreads();

        for (int k = 0; k < TILE_SZ; ++k) {
            const float a0 = tile_a[local_row][k];
            const float a1 = tile_a[local_row + BLK_DIM][k];
            const float b0 = tile_b[k][local_col];
            const float b1 = tile_b[k][local_col + BLK_DIM];

            sum[0][0] = fmaf(a0, b0, sum[0][0]);
            sum[0][1] = fmaf(a0, b1, sum[0][1]);
            sum[1][0] = fmaf(a1, b0, sum[1][0]);
            sum[1][1] = fmaf(a1, b1, sum[1][1]);
        }
        // ensure all threads finish reading before loading the next tile
        __syncthreads();
    }

    for (int i = 0; i < 2; ++i) {
        for (int j = 0; j < 2; ++j) {
            d[(base_row + i * block_dim) * N + (base_col + j * block_dim)] = sum[i][j];
        }
    }
}

void launch(const Bf16* a, const Bf16* b, const float* c, float* d)
{
    static_assert(M % tile_size == 0 && N % tile_size == 0 && K % tile_size == 0);
    const dim3 block(BLK_DIM, BLK_DIM);
    const dim3 grid(N / tile_size, M / tile_size);
    gemm<<<grid, block>>>(a, b, c, d);
}

}

int main()
{
    return bf16_gemm::run<K>("hip-bf16-gemm-opt2", launch);
}