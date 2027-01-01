// Included in search.cpp to share the Godot ABI and avoid global world state.
// Vector3 arithmetic in the standard Godot build rounds to float at each step.
// Terrain interpolation and GDScript scalar expressions use doubles.
struct MotionArray : Storage {
    GDExtensionVariantType type;
    explicit MotionArray(const void *arg) : type(VariantGetType(arg)) {
        GetVariantToTypeConstructor(type)(this, const_cast<void *>(arg));
    }
    ~MotionArray() { VariantGetPtrDestructor(type)(this); }
};

struct MapView {
    int half;
    const float *height;
    const uint8_t *mask;
    double water;
    const float *before = nullptr;   // Höhen vor den Einschlägen, leer ohne Krater (scripts/crater_field.gd)
    int cell(float x) const {
        return int(std::clamp((double(x)+half)*0.5, 0.0, double(half-1)));
    }
    bool free(float x, float z, bool sea) const {
        return mask[cell(z)*half+cell(x)] == (sea ? 1 : 0);
    }
    bool open(int x, int z) const {
        return x >= 0 && z >= 0 && x < half && z < half && mask[z*half+x] == 0;
    }
    // Wie Game.line_clear für Fußeinheiten.
    bool line_open(float ax, float az, float bx, float bz) const {
        int x = cell(ax), z = cell(az);
        const int ex = cell(bx), ez = cell(bz), across = std::abs(ex-x), along = std::abs(ez-z);
        const int sx = (ex > x)-(ex < x), sz = (ez > z)-(ez < z);
        int64_t i = 0, j = 0;
        while (x != ex || z != ez) {
            const int64_t dx = (2*i+1)*along, dz = (2*j+1)*across;
            if (dx == dz && (!open(x+sx, z) || !open(x, z+sz))) return false;
            if (dx <= dz) { x += sx; ++i; }
            if (dz <= dx) { z += sz; ++j; }
            if (!open(x, z)) return false;
        }
        return true;
    }
    double sample(double x, double z) const { return sample(height, x, z); }
    // Tiefe des Kraters an dieser Stelle, wie crater_field.gd depth().
    double depth(double x, double z) const { return before ? sample(before, x, z)-sample(height, x, z) : 0; }
    double sample(const float *field, double x, double z) const {
        const int stride = half*2+1;
        const double fx = std::clamp(double(x)+half, 0.0, half*2-0.001);
        const double fz = std::clamp(double(z)+half, 0.0, half*2-0.001);
        const float *row = field + int(fz)*stride + int(fx);
        const double t = fx-int(fx);
        const double a = row[0]+(double(row[1])-row[0])*t;
        const double b = row[stride]+(double(row[stride+1])-row[stride])*t;
        return a+(b-a)*(fz-int(fz));
    }
    double ground(float x, float z) const {
        return std::max(water, sample(x,z));
    }
};

constexpr int header = 10, contact = 5, stride = 30;
void advance(double *q, int64_t length, const MapView &map) {
    const int half = map.half;
    const float x = float(q[0]), z = float(q[1]), dt = float(q[5]);
    float vx = float(q[2]), vy = float(q[3]), vz = float(q[4]);
    const bool sea = q[7] == 2, air = q[7] == 3;
    float sx = 0, sz = 0;
    for (int64_t i = header; i < length; i += contact) {
        float dx = x-float(q[i]), dz = z-float(q[i+1]);
        double d = std::sqrt(dx*dx+dz*dz);
        const double gap = q[i+2];
        if (d >= gap) continue;
        double weight = std::abs(q[i+3]);
        if (d < 0.01) {
            dx = q[i+3] > 0 ? 0.01f : -0.01f;
            dz = 0;
            d = 0.01;
        }
        if (q[i+4] && d > gap*0.55) weight = std::min(weight, 0.2);
        sx += dx/float(d)*float(gap-d)*float(weight);
        sz += dz/float(d)*float(gap-d)*float(weight);
    }
    // Vehicles arrive with their steered velocity. The infantry slope uses
    // the same two-metre lookahead and speed limits as the script.
    if (q[7] == 0 && vx*vx+vy*vy+vz*vz > 0.01) {
        const float len = std::sqrt(vx*vx+vz*vz);
        if (len > 0) {
            const double rise = map.ground(x+vx/len*2, z+vz/len*2)-map.ground(x,z);
            const float scale = float(std::clamp(1.0-rise*0.5*1.1,0.4,1.15));
            vx *= scale; vy *= scale; vz *= scale;
        }
    }
    float nx = x+(vx+sx*3)*dt, nz = z+(vz+sz*3)*dt;
    // Blocked origin and destructible trees require gameplay side effects.
    bool fallback = !air && !map.free(x,z,sea);
    if (!air && !map.free(nx,nz,sea)) {
        if (q[9]) fallback = true;
        else if (map.free(nx,z,sea)) nz = z;
        else if (map.free(x,nz,sea)) nx = x;
        else { nx = x; nz = z; }
    }
    const float edge = float(half-8);
    nx = std::clamp(nx,-edge,edge);
    nz = std::clamp(nz,-edge,edge);
    q[0] = nx; q[1] = nz;
    q[2] = vx; q[3] = vy; q[4] = vz;
    q[6] = std::sqrt((nx-x)*(nx-x)+(nz-z)*(nz-z))/std::max(q[5],0.0001);
    q[5] = map.ground(nx,nz);
    // Surface gradients use unclipped heights, including at the shoreline.
    if (q[7] == 1 && !fallback) {
        q[8] = map.sample(nx-1.0,nz)-map.sample(nx+1.0,nz);
        q[9] = map.sample(nx,nz-1.0)-map.sample(nx,nz+1.0);
    }
    q[7] = fallback;
}

// Vehicle steering is a prediction only. Godot checks the final velocity
// before accepting the move, so differences in trig libraries are harmless.
void predict_vehicle(double *q, double heading, double turn, const MapView &map) {
    float x = float(q[0]), z = float(q[1]), vx = float(q[2]), vz = float(q[4]);
    float len = std::sqrt(vx*vx+vz*vz);
    if (len*len > 0.01f) {
        double rise = map.ground(x+vx/len*2,z+vz/len*2)-map.ground(x,z);
        float scale = float(std::clamp(1.0-rise*0.5*1.8,0.4,1.15));
        vx *= scale; vz *= scale;
        len = std::sqrt(vx*vx+vz*vz);
    }
    q[2] = q[4] = 0;
    if (len <= 0.1) return;
    constexpr double pi = 3.141592653589793;
    double diff = std::atan2(double(vx),double(vz))-heading;
    diff -= 2*pi*std::floor((diff+pi)/(2*pi));
    if (std::abs(diff) >= 1.3) return;
    double step = std::abs(turn*q[5]);
    heading += std::clamp(diff,-step,step);
    float factor = float(std::cos(diff));
    q[2] = float(std::sin(heading))*len*factor;
    q[4] = float(std::cos(heading))*len*factor;
}

// Keep at most eight possible contacts, in the original raster order.
// Positions are checked again when each unit moves, after earlier units.
void predict_group(double *data, int64_t length, const MapView &map) {
    double *rows = data+header;
    const int n = int((length-header)/stride);
    std::vector<int> sorted(n);
    double largest = 0;
    for (int i = 0; i < n; ++i) {
        sorted[i] = i*stride;
        largest = std::max(largest, rows[i*stride+4]);
    }
    std::sort(sorted.begin(), sorted.end(), [rows](int a, int b){ return rows[a+2] < rows[b+2]; });
    const double pad = data[1]+0.001;
    for (int i = 0; i < n; ++i) {
        double *r = rows+i*stride;
        const double speed = r[7];
        r[11] = r[19] = -1;
        if (speed < -1) continue;
        const bool vehicle = r[13] != 0;
        const double reach = (r[4]+largest)*(vehicle ? 1.0 : 0.85)+pad;
        auto it = std::lower_bound(sorted.begin(),sorted.end(),r[0]-reach,
            [rows](int a, double x){ return rows[a+2] < x; });
        int count = 0;
        for (; it != sorted.end(); ++it) {
            const double *other = rows+*it;
            if (other[2] > r[0]+reach) break;
            if (other == r) continue;
            double dx = std::max(0.0,std::abs(other[2]-r[0])-pad);
            double dz = std::max(0.0,std::abs(other[3]-r[1])-pad);
            double gap = (other[4]+r[4])*(vehicle && other[13] ? 1.0 : 0.85);
            if (dx*dx+dz*dz > gap*gap) continue;
            if (++count > 8) break;
            int j = count-1;
            while (j && rows[int(r[20+j-1])*stride+28] > other[28]) {
                r[20+j] = r[20+j-1];
                --j;
            }
            r[20+j] = *it/stride;
        }
        if (count > 8) continue;
        r[19] = count;
        if (speed >= 0) {
            float dx = float(r[5]-r[0]), dz = float(r[6]-r[1]);
            float len = std::sqrt(dx*dx+dz*dz);
            r[5] = len ? dx/len*float(speed) : 0;
            r[6] = len ? dz/len*float(speed) : 0;
        }
        double q[header+8*contact] = {r[0],r[1],r[5],0,r[6],data[0],data[6],r[13],data[8],r[16]};
        if (vehicle) predict_vehicle(q,r[14],r[15],map);
        // Reuse the position just predicted for earlier rows. Godot validates
        // each contributor against its live position and separation weight.
        int used = header, mask = 0;
        for (int j = 0; data[2] != 0 && j < count; ++j) {
            const double *o = rows+int(r[20+j])*stride;
            bool moved = o < r && o[11] >= 0;
            double x = o[moved ? 9 : 0], z = o[moved ? 10 : 1];
            double gap = (o[4]+r[4])*(vehicle && o[13] ? 1.0 : 0.85);
            float dx = float(r[0]-x), dz = float(r[1]-z);
            double d = std::sqrt(dx*dx+dz*dz);
            if (d >= gap || d < 0.01 || o[4] >= 3.5) continue;
            q[used++] = x; q[used++] = z; q[used++] = gap;
            q[used++] = 1.0; q[used++] = 0.0;
            mask |= 1 << j;
        }
        r[29] = mask;
        advance(q,used,map);
        if (q[7]) continue;
        r[7] = q[2]; r[8] = q[4];
        r[9] = q[0]; r[10] = q[1]; r[11] = q[6];
        r[12] = q[5];
        r[17] = q[8]; r[18] = q[9];
    }
}

void dispatch_motion(bool group, const void *const *args, GDExtensionInt count, void *out, GDExtensionCallError *err) {
    err->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
    if (count != 3) return;
    constexpr GDExtensionVariantType types[] = {packed, GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY,
                                               GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY};
    int64_t sizes[3];
    for (int i = 0; i < 3; ++i) {
        if (VariantGetType(args[i]) != types[i] ||
            !call(const_cast<void *>(args[i]), "size", nullptr, 0, &sizes[i])) return;
    }
    if (sizes[0] < header || (sizes[0]-header)%(group ? stride : contact) != 0 || (group && sizes[0] > 12000010)) return;
    MotionArray state(args[0]), heights(args[1]), cells(args[2]);
    double *q = PackedFloat64ArrayOperatorIndex(&state, 0);
    for (int64_t i = 0; i < sizes[0]; ++i)
        if (!std::isfinite(q[i]) || std::abs(q[i]) > 1e9) return;
    if (q[6] < 8 || q[6] > 16384) return;
    const int half = int(q[6]);
    if (sizes[1] != (2*half+1)*(2*half+1) || sizes[2] != half*half) return;
    MapView map{half, PackedFloat32ArrayOperatorIndexConst(&heights,0),
                PackedByteArrayOperatorIndexConst(&cells,0), q[8]};
    if (group) predict_group(q,sizes[0],map);
    else advance(q,sizes[0],map);
    VariantDestroy(out);
    GetVariantFromTypeConstructor(packed)(out, &state);
    err->error = GDEXTENSION_CALL_OK;
}
void motion(void *, const void *const *args, GDExtensionInt count, void *out, GDExtensionCallError *err) {
    dispatch_motion(false,args,count,out,err);
}
void group_motion(void *, const void *const *args, GDExtensionInt count, void *out, GDExtensionCallError *err) {
    dispatch_motion(true,args,count,out,err);
}
