// Standalone bake with the official Wicked Engine terrain noise implementation.
#include "wiNoise.h"
#include <cstdio>

int main() {
    wi::noise::Perlin noise;
    noise.init(53911);
    FILE* f = fopen("strata.f32", "wb");
    if (!f) return 1;
    // 256 m height source. Separate octaves for folded bedding and erosion.
    for (int z = 0; z < 256; ++z) {
        for (int x = 0; x < 256; ++x) {
            float u = x * 0.051f, v = z * 0.065f;
            float fold = noise.compute(u, v, 4.37f, 4);
            float ridge = noise.compute(u * 3, v * 3 + fold, 19.8f, 4);
            float h = fold * 2.45f + 0.74f * std::abs(ridge);
            if (fwrite(&h, sizeof(h), 1, f) != 1) return 2;
        }
    }
    return fclose(f) == 0 ? 0 : 3;
}
