// Optional native integration check. Uses one tiny allocation per visible card.
#include <hip/hip_runtime.h>
#include <cstdio>
#include <cstdlib>

static void check(hipError_t result) {
    if (result != hipSuccess) {
        std::fprintf(stderr, "%s\n", hipGetErrorString(result));
        std::exit(1);
    }
}

__global__ void probe(unsigned *output, unsigned card) {
    output[threadIdx.x] = card * 1000 + threadIdx.x;
}

int main() {
    int count = 0;
    check(hipGetDeviceCount(&count));
    if (!count) return 1;
    for (int card = 0; card < count; ++card) {
        check(hipSetDevice(card));
        hipDeviceProp_t props{};
        check(hipGetDeviceProperties(&props, card));
        char address[32]{};
        check(hipDeviceGetPCIBusId(address, sizeof address, card));
        unsigned host[64]{}, *gpu = nullptr;
        check(hipMalloc(&gpu, sizeof host));
        probe<<<1, 64>>>(gpu, card);
        check(hipGetLastError());
        check(hipMemcpy(host, gpu, sizeof host, hipMemcpyDeviceToHost));
        check(hipFree(gpu));
        for (unsigned i = 0; i < 64; ++i)
            if (host[i] != card * 1000 + i) return 1;
        std::printf("HIP %d %s %s %s %zu MiB PASS\n", card, address, props.name,
                    props.gcnArchName, props.totalGlobalMem >> 20);
    }
}
