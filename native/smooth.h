// Sichtlinien-Glättung der Wege, deckungsgleich mit Game.find_path/line_clear (nur Ganzzahlen).
// Aufruf: (PackedVector2Array Zellenweg, PackedByteArray Raster, Rasterbreite, Wert für "frei")
// Ergebnis: PackedFloat64Array mit den Indizes der Wegpunkte, die bleiben.
struct CellView {
    const uint8_t *cells;
    int width;
    uint8_t open;
    bool free(int x, int y) const {
        return x >= 0 && y >= 0 && x < width && y < width && cells[y*width+x] == open;
    }
    bool line(int ax, int ay, int bx, int by) const {
        int sx = std::abs(bx-ax), sy = std::abs(by-ay);
        int dirx = (bx > ax) - (bx < ax), diry = (by > ay) - (by < ay);
        int crossedx = 0, crossedy = 0, x = ax, y = ay;
        while (x != bx || y != by) {
            int dx = (2*crossedx+1)*sy, dy = (2*crossedy+1)*sx;
            if (dx == dy && (!free(x+dirx, y) || !free(x, y+diry))) return false;
            if (dx <= dy) { x += dirx; ++crossedx; }
            if (dy <= dx) { y += diry; ++crossedy; }
            if (!free(x, y)) return false;
        }
        return true;
    }
};

void smooth(void *, const void *const *args, GDExtensionInt count, void *out, GDExtensionCallError *err) {
    err->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
    if (count != 4 || VariantGetType(args[0]) != GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY ||
        VariantGetType(args[1]) != GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY ||
        VariantGetType(args[2]) != GDEXTENSION_VARIANT_TYPE_INT ||
        VariantGetType(args[3]) != GDEXTENSION_VARIANT_TYPE_INT) return;
    int64_t width, open, size, bytes;
    GetVariantToTypeConstructor(GDEXTENSION_VARIANT_TYPE_INT)(&width, const_cast<void *>(args[2]));
    GetVariantToTypeConstructor(GDEXTENSION_VARIANT_TYPE_INT)(&open, const_cast<void *>(args[3]));
    if (!call(const_cast<void *>(args[0]), "size", nullptr, 0, &size) ||
        !call(const_cast<void *>(args[1]), "size", nullptr, 0, &bytes) ||
        width <= 0 || width > 4096 || bytes < width*width || size <= 0 || size > 4000000) return;

    Storage points, raster;
    GetVariantToTypeConstructor(GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY)(&points, const_cast<void *>(args[0]));
    GetVariantToTypeConstructor(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY)(&raster, const_cast<void *>(args[1]));
    const float *p = static_cast<const float *>(PackedVector2ArrayOperatorIndexConst(&points, 0));
    CellView view{PackedByteArrayOperatorIndexConst(&raster, 0), int(width), uint8_t(open)};
    auto px = [p](int64_t i) { return int(p[2*i]); };
    auto py = [p](int64_t i) { return int(p[2*i+1]); };
    std::vector<double> keep;
    int ax = px(0), ay = py(0);
    for (int64_t i = 1; i < size;) {
        int64_t j = i;
        int stepx = px(i)-ax, stepy = py(i)-ay;
        while (j+1 < size && px(j+1)-px(j) == stepx && py(j+1)-py(j) == stepy) ++j;
        while (j+1 < size && view.line(ax, ay, px(j+1), py(j+1))) ++j;
        ax = px(j);
        ay = py(j);
        keep.push_back(double(j));
        i = j+1;
    }
    VariantGetPtrDestructor(GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY)(&points);
    VariantGetPtrDestructor(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY)(&raster);

    Storage buffer;
    VariantConstruct(packed, &buffer, nullptr, 0, err);
    if (err->error != GDEXTENSION_CALL_OK) return;
    int64_t length = int64_t(keep.size()), status = 0;
    Value length_arg(GDEXTENSION_VARIANT_TYPE_INT, &length);
    const void *resize_args[] = {&length_arg};
    if (!call(&buffer, "resize", resize_args, 1, &status) || status != 0) {
        VariantDestroy(&buffer);
        err->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
        return;
    }
    Storage data;
    GetVariantToTypeConstructor(packed)(&data, &buffer);
    VariantDestroy(&buffer);
    if (length > 0) {
        double *result = PackedFloat64ArrayOperatorIndex(&data, 0);
        std::copy(keep.begin(), keep.end(), result);
    }
    VariantDestroy(out);
    GetVariantFromTypeConstructor(packed)(out, &data);
    VariantGetPtrDestructor(packed)(&data);
    err->error = GDEXTENSION_CALL_OK;
}
