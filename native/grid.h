// Raster aller Einheiten, einmal je Takt. Entspricht Game.refresh_unit_index in scripts/game.gd samt
// Gruppenrechnung und tick_begin. Die Umgebungssuchen darunter entsprechen Game.units_near und
// Game.comrades_near: gleiche Zellen, gleiche Reihenfolge, Entfernung nach dem aktuellen Standort.
constexpr double bucket_size = 8.0;
constexpr int variant_size = 24;   // Godot mit einfacher Genauigkeit, 64 Bit
struct Drive {
    Var def;   // hält das Wörterbuch fest, damit seine Adresse eindeutig bleibt
    double turn = 0, crusher = 0;
};
struct Grid {
    // Fest ab Unit.setup, darum nur bei geänderter Einheitenliste gelesen.
    struct Kind { double radius; bool vehicle, flying, naval; };
    std::vector<uint64_t> ids;
    std::vector<Kind> kinds;
    std::vector<Vec3> now, anchor;
    std::vector<int64_t> owner, order;
    std::vector<std::pair<int64_t, int>> cells;   // (Zelle z vor x, Platz in units), sortiert
    std::map<void *, std::unique_ptr<Drive>> drives;
    bool ready = false;
    uint64_t version = 0;   // zählt Änderungen der Einheitenliste
} G;

int64_t cell_key(int64_t x, int64_t z) { return z*(int64_t(1) << 32)+x; }
int64_t bucket_of(double v) { return int64_t(std::floor(v/bucket_size)); }

const Drive *drive_of(void *self, Reader &r) {
    Var def;
    r.get(K->def, def);
    if (def.type() != GDEXTENSION_VARIANT_TYPE_DICTIONARY) return nullptr;
    void *key = *static_cast<void **>(inner[def.type()](&def));
    const auto it = G.drives.find(key);
    if (it != G.drives.end()) return it->second.get();
    static Key turn("turn_rate"), crush("crusher");
    auto d = std::make_unique<Drive>();
    Var a, b;
    GDExtensionCallError e{};
    VariantCall(self, &turn.s, nullptr, 0, &a, &e);
    if (e.error != GDEXTENSION_CALL_OK || a.type() != GDEXTENSION_VARIANT_TYPE_FLOAT) return nullptr;
    VariantCall(self, &crush.s, nullptr, 0, &b, &e);
    if (e.error != GDEXTENSION_CALL_OK || b.type() != GDEXTENSION_VARIANT_TYPE_BOOL) return nullptr;
    d->turn = *static_cast<double *>(inner[GDEXTENSION_VARIANT_TYPE_FLOAT](&a));
    d->crusher = *static_cast<uint8_t *>(inner[GDEXTENSION_VARIANT_TYPE_BOOL](&b)) ? 1 : 0;
    std::swap(static_cast<Storage &>(d->def), static_cast<Storage &>(def));
    return (G.drives[key] = std::move(d)).get();
}

// more: Zeit, Schrittweite, Regen, Eröffnungen, Taktik aus, Zellen je Seite, Wasserhöhe, Reserve, dann Gegnermasken.
// false = nichts verändert, GDScript baut das Raster.
bool build_grid(const void *units, int64_t n, bool keep, bool fresh, const double *more, int64_t extra, const MapView &map) {
    static Key index_position("index_position"), index_order("index_order"), candidates("close_candidates");
    static Key is_vehicle("is_vehicle"), naval("naval");
    const double grid = more[5], pad = more[7];
    std::vector<uint64_t> ids(n);
    for (int64_t i = 0; i < n; ++i) ids[i] = VariantGetObjectInstanceId(ArrayOperatorIndexConst(units, i));
    const bool changed = fresh || ids != G.ids;
    // Bis zum Ende gilt das alte Raster als ungültig, falls ein Wert unbrauchbar ist.
    G.ready = false;
    if (!fresh && changed) keep = false;
    if (changed) {
        ++G.version;
        G.ids = std::move(ids);
        G.kinds.resize(n);
        G.now.resize(n);
        G.anchor.resize(n);
        G.owner.resize(n);
        G.order.assign(n, -1);
        for (int64_t i = 0; i < n; ++i) {
            Reader r{ArrayOperatorIndexConst(units, i)};
            G.kinds[i] = {r.num(K->radius), r.flag(is_vehicle), r.flag(K->flying), r.flag(naval)};
            if (keep) G.anchor[i] = r.vec(index_position);
            if (!r.ok) return false;
        }
    }
    std::vector<double> &rows = S.rows;
    rows.assign(header+n*stride, 0.0);
    rows[0] = more[1];
    rows[1] = pad;
    rows[2] = 1;
    rows[6] = grid;
    rows[8] = map.water;
    G.cells.resize(n);
    std::vector<int64_t> order(n);
    double largest = 0;
    for (int64_t i = 0; i < n; ++i) {
        const void *self = ArrayOperatorIndexConst(units, i);
        void *node = object(G.ids[i]);
        if (!node) return false;
        Reader r{self};
        const Grid::Kind &kind = G.kinds[i];
        Vec3 p;
        ObjectMethodBindPtrcall(get_position, node, nullptr, &p);
        G.now[i] = p;
        G.owner[i] = int64_t(r.num(K->owner_id));
        const int64_t kx = bucket_of(p.x), kz = bucket_of(p.z);
        G.cells[i] = {cell_key(kx, kz), int(i)};
        // Reihenfolge entspricht verschachtelten Schleifen über z, x, Einheit.
        order[i] = (kz*int64_t(grid)+kx)*n+i;
        const Vec3 &a = keep ? G.anchor[i] : p;
        double *row = &rows[header+i*stride];
        row[0] = p.x;
        row[1] = p.z;
        row[2] = a.x;
        row[3] = a.z;
        row[4] = kind.radius;
        row[13] = kind.vehicle;
        row[28] = double(order[i]);
        largest = std::max(largest, kind.radius);
        if (kind.flying || kind.naval) {
            row[7] = -2.0;
        } else {
            const double speed = r.num(K->group_speed);
            const Vec3 intent = r.vec(speed >= 0 ? K->group_goal : K->want);
            row[5] = intent.x;
            row[6] = intent.z;
            row[7] = speed;
            if (kind.vehicle) {
                const Drive *d = drive_of(const_cast<void *>(self), r);
                if (!d) return false;
                row[14] = r.num(K->heading);
                row[15] = d->turn;
                row[16] = d->crusher;
            }
        }
        if (!r.ok) return false;
        for (int j = 0; j < stride; ++j)
            if (!std::isfinite(row[j]) || std::abs(row[j]) > 1e9) return false;
    }
    predict_group(rows.data(), int64_t(rows.size()), map);
    std::sort(G.cells.begin(), G.cells.end());
    // Nur Angaben für GDScript, die Gruppenrechnung liest sie nicht.
    rows[3] = !keep;
    rows[4] = largest;

    // ---- Ab hier wird geschrieben
    for (int64_t i = 0; i < n; ++i) {
        void *self = const_cast<void *>(ArrayOperatorIndexConst(units, i));
        if (!keep) {
            G.anchor[i] = G.now[i];
            put(self, index_position, G.now[i]);
            Var none;
            GDExtensionBool valid;
            VariantSetNamed(self, &candidates.s, &none, &valid);
        }
        if (order[i] != G.order[i]) put(self, index_order, G.order[i] = order[i]);
        if (changed) put(self, K->group_slot, int64_t(header+i*stride));
    }
    if (more[0] < S.time || S.nids.size() > 20000 || S.traits.size() > 2000 || G.drives.size() > 2000) {
        S.nids.clear();
        S.traits.clear();
        G.drives.clear();
    }
    S.units = G.ids;
    S.time = more[0];
    S.delta = more[1];
    S.rain = more[2];
    S.openings = more[3] != 0;
    S.tactics_off = more[4] != 0;
    std::fill(std::begin(S.hostile), std::end(S.hostile), 0);
    for (int64_t i = 8; i < extra; ++i) S.hostile[i-8] = uint64_t(more[i]);
    G.ready = true;
    return true;
}

const void *raw(const void *v) { return inner[VariantGetType(v)](const_cast<void *>(v)); }
int64_t length_of(const void *v) {
    int64_t n = -1;
    return call(const_cast<void *>(v), "size", nullptr, 0, &n) ? n : -1;
}

// index(units, flags, settings, heights, cells) -> Zeilen der Gruppenrechnung oder null.
// flags: 1 = Feinraster behalten, 2 = zuletzt hat GDScript das Raster gebaut.
void unit_index(void *, const void *const *args, GDExtensionInt count, void *out, GDExtensionCallError *err) {
    err->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
    if (count != 5 || VariantGetType(args[0]) != GDEXTENSION_VARIANT_TYPE_ARRAY ||
        VariantGetType(args[1]) != GDEXTENSION_VARIANT_TYPE_INT || VariantGetType(args[2]) != packed ||
        VariantGetType(args[3]) != GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY ||
        VariantGetType(args[4]) != GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY) return;
    const int64_t n = length_of(args[0]), extra = length_of(args[2]);
    if (n < 1 || n > 400000 || extra < 8 || extra > 72) return;
    const double *more = PackedFloat64ArrayOperatorIndexConst(raw(args[2]), 0);
    if (more[5] < 8 || more[5] > 16384) return;
    const int half = int(more[5]);
    if (length_of(args[3]) != int64_t(2*half+1)*(2*half+1) || length_of(args[4]) != int64_t(half)*half) return;
    err->error = GDEXTENSION_CALL_OK;
    const MapView map{half, PackedFloat32ArrayOperatorIndexConst(raw(args[3]), 0),
                      PackedByteArrayOperatorIndexConst(raw(args[4]), 0), more[6]};
    const int64_t flags = *static_cast<const int64_t *>(raw(args[1]));
    if (!build_grid(raw(args[0]), n, flags & 1, flags & 2, more, extra, map)) return;
    Storage buffer;
    GDExtensionCallError e{};
    VariantConstruct(packed, &buffer, nullptr, 0, &e);
    int64_t size = int64_t(S.rows.size());
    Value length_arg(GDEXTENSION_VARIANT_TYPE_INT, &size);
    const void *resize_args[] = {&length_arg};
    int64_t status = 1;
    if (call(&buffer, "resize", resize_args, 1, &status) && status == 0) {
        std::memcpy(PackedFloat64ArrayOperatorIndex(inner[packed](&buffer), 0), S.rows.data(), size*sizeof(double));
        VariantDestroy(out);
        std::memcpy(out, &buffer, variant_size);
        return;
    }
    VariantDestroy(&buffer);
}

// near(pos, r, Spieler oder -1, eigener Radius oder -1) -> Einheiten in Rasterreihenfolge, null ohne Raster.
void units_near(void *, const void *const *args, GDExtensionInt count, void *out, GDExtensionCallError *err) {
    err->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
    if (count != 4 || VariantGetType(args[0]) != GDEXTENSION_VARIANT_TYPE_VECTOR3 ||
        VariantGetType(args[1]) != GDEXTENSION_VARIANT_TYPE_FLOAT || VariantGetType(args[2]) != GDEXTENSION_VARIANT_TYPE_INT ||
        VariantGetType(args[3]) != GDEXTENSION_VARIANT_TYPE_FLOAT) return;
    err->error = GDEXTENSION_CALL_OK;
    if (!G.ready) return;
    const Vec3 pos = *static_cast<const Vec3 *>(raw(args[0]));
    const double r = *static_cast<const double *>(raw(args[1])), own = *static_cast<const double *>(raw(args[3]));
    const int64_t pid = *static_cast<const int64_t *>(raw(args[2]));
    if (!finite(pos) || !std::isfinite(r)) return;
    VariantDestroy(out);
    GDExtensionCallError e{};
    VariantConstruct(GDEXTENSION_VARIANT_TYPE_ARRAY, out, nullptr, 0, &e);
    void *list = inner[GDEXTENSION_VARIANT_TYPE_ARRAY](out);
    const int64_t x0 = bucket_of(pos.x-r), x1 = bucket_of(pos.x+r), z0 = bucket_of(pos.z-r), z1 = bucket_of(pos.z+r);
    auto it = G.cells.begin();
    for (int64_t z = z0; z <= z1; ++z) {
        it = std::lower_bound(it, G.cells.end(), std::make_pair(cell_key(x0, z), 0));
        for (const int64_t last = cell_key(x1, z); it != G.cells.end() && it->first <= last; ++it) {
            const int i = it->second;
            if (pid >= 0 && G.owner[i] != pid) continue;
            void *node = object(G.ids[i]);
            if (!node) continue;
            Vec3 p;
            ObjectMethodBindPtrcall(get_position, node, nullptr, &p);
            const double dx = double(p.x)-pos.x, dz = double(p.z)-pos.z, d2 = dx*dx+dz*dz;
            if (d2 > r*r) continue;
            if (own >= 0) {
                const double limit = (own+G.kinds[i].radius)*1.2+0.001;
                if (d2 > limit*limit) continue;
            }
            Value unit(GDEXTENSION_VARIANT_TYPE_OBJECT, &node);
            Reader u{&unit};
            if (!u.flag(K->alive)) continue;
            const void *item[] = {&unit};
            array_append(list, item, nullptr, 1);
        }
    }
}

// buckets(buckets, owners): das grobe Raster für die Schleifen, die weiter in GDScript laufen.
void fill_buckets(void *, const void *const *args, GDExtensionInt count, void *, GDExtensionCallError *err) {
    err->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
    if (count != 2 || VariantGetType(args[0]) != GDEXTENSION_VARIANT_TYPE_DICTIONARY ||
        VariantGetType(args[1]) != GDEXTENSION_VARIANT_TYPE_DICTIONARY) return;
    err->error = GDEXTENSION_CALL_OK;
    void *buckets = const_cast<void *>(raw(args[0])), *owners = const_cast<void *>(raw(args[1]));
    for (size_t a = 0, b; G.ready && a < G.cells.size(); a = b) {
        const int first = G.cells[a].second;
        int32_t cell[2] = {int32_t(bucket_of(G.now[first].x)), int32_t(bucket_of(G.now[first].z))};
        Value key(GDEXTENSION_VARIANT_TYPE_VECTOR2I, cell);
        void *slot = DictionaryOperatorIndex(buckets, &key);
        GDExtensionCallError e{};
        VariantDestroy(slot);
        VariantConstruct(GDEXTENSION_VARIANT_TYPE_ARRAY, slot, nullptr, 0, &e);
        void *list = inner[GDEXTENSION_VARIANT_TYPE_ARRAY](slot);
        int64_t mask = 0;
        for (b = a; b < G.cells.size() && G.cells[b].first == G.cells[a].first; ++b) {
            const int i = G.cells[b].second;
            if (G.owner[i] >= 0) mask |= int64_t(1) << G.owner[i];
            void *node = object(G.ids[i]);
            if (!node) continue;
            Value unit(GDEXTENSION_VARIANT_TYPE_OBJECT, &node);
            const void *item[] = {&unit};
            array_append(list, item, nullptr, 1);
        }
        if (mask) {
            void *bits = DictionaryOperatorIndex(owners, &key);
            VariantDestroy(bits);
            GetVariantFromTypeConstructor(GDEXTENSION_VARIANT_TYPE_INT)(bits, &mask);
        }
    }
}
