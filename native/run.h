// Der Takt aller Einheiten und Gebäude in einem Zug, in der Reihenfolge der Engine (scripts/troops.gd).
// Fußeinheiten rechnet unit_tick, alles andere und jeder seltene Fall läuft in GDScript.
GDExtensionMethodBindPtr can_process, own_process;
struct Runner {
    std::vector<uint64_t> ids;
    std::vector<int64_t> slot;   // Zeile der Gruppenrechnung für Fußeinheiten, sonst -1
    uint64_t grid = 0;
} R;

// Was GDScript während des Takts ändern kann. Nach jedem Aufruf dorthin neu lesen und vorher loslassen,
// sonst kopiert Godot das Feld beim Schreiben und C++ sähe den alten Stand.
struct World {
    const void *game;
    std::unique_ptr<Var> cells;
    Var terrain, heights, craters, before;
    bool running = false, native = false, dug = false;
    explicit World(const void *g) : game(g) {}
    void release() { cells.reset(); }
    bool look() {
        if (cells) return true;
        static Key running_key("running"), ready("tick_ready"), close("close_valid"), cells_key("motion_cells");
        static Key terrain_key("terrain"), heights_key("heights");
        Reader r{game};
        cells = std::make_unique<Var>();
        r.get(cells_key, *cells);
        if (heights.type() == GDEXTENSION_VARIANT_TYPE_NIL) {
            r.get(terrain_key, terrain);
            Reader t{&terrain};
            t.get(heights_key, heights);
            static Key craters_key("craters"), before_key("original");
            t.get(craters_key, craters);
            Reader c{&craters};
            c.get(before_key, before);
            r.ok = r.ok && t.ok && c.ok;
            dug = r.ok && before.type() == GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY && length_of(&before) == length_of(&heights);
        }
        running = r.flag(running_key);
        native = r.flag(ready) && r.flag(close);
        const int64_t half = S.rows.empty() ? 0 : int64_t(S.rows[6]);
        native = native && r.ok && cells->type() == GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY &&
            heights.type() == GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY &&
            length_of(cells.get()) == half*half && length_of(&heights) == (2*half+1)*(2*half+1);
        return r.ok;
    }
    MapView map() const {
        return {int(S.rows[6]), PackedFloat32ArrayOperatorIndexConst(raw(&heights), 0),
                PackedByteArrayOperatorIndexConst(raw(cells.get()), 0), S.rows[8],
                dug ? PackedFloat32ArrayOperatorIndexConst(raw(&before), 0) : nullptr};
    }
};

// run(Kinder, Schrittweite, Bild, Game) -> Zahl der ganz in C++ gerechneten Takte.
void run_all(void *, const void *const *args, GDExtensionInt count, void *out, GDExtensionCallError *err) {
    err->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
    if (count != 4 || VariantGetType(args[0]) != GDEXTENSION_VARIANT_TYPE_ARRAY ||
        VariantGetType(args[1]) != GDEXTENSION_VARIANT_TYPE_FLOAT || VariantGetType(args[2]) != GDEXTENSION_VARIANT_TYPE_INT ||
        VariantGetType(args[3]) != GDEXTENSION_VARIANT_TYPE_OBJECT) return;
    err->error = GDEXTENSION_CALL_OK;
    static Key whole("_physics_process"), rest("_script_tick");
    const void *list = raw(args[0]);
    const int64_t n = length_of(args[0]), frame = *static_cast<const int64_t *>(raw(args[2]));
    std::vector<uint64_t> ids(std::max<int64_t>(n, 0));
    for (int64_t i = 0; i < n; ++i) ids[i] = VariantGetObjectInstanceId(ArrayOperatorIndexConst(list, i));
    if (ids != R.ids || R.grid != G.version) {
        std::unordered_map<uint64_t, int64_t> place;
        for (size_t i = 0; i < G.ids.size(); ++i) place[G.ids[i]] = int64_t(i);
        R.slot.assign(n, -1);
        for (int64_t i = 0; i < n; ++i) {
            const auto it = place.find(ids[i]);
            if (it == place.end()) continue;
            const Grid::Kind &k = G.kinds[it->second];
            if (!k.vehicle && !k.flying && !k.naval) R.slot[i] = header+it->second*stride;
        }
        R.ids = ids;
        R.grid = G.version;
    }
    // Eine Kopie: GDScript darf währenddessen neue Einheiten aufstellen.
    const std::vector<int64_t> slots = R.slot;
    World world(args[3]);
    int64_t done = 0, shots = 0, scans = 0, rejoined = 0, late = 0;
    S.fired = S.rushed = S.points = S.failed = 0;
    static Key shoot("_do_burst"), seek("_seek"), rejoin("_rejoin"), orders("_tick_rest");
    int64_t failed = 0;
    const void *step[] = {args[1]};
    // Ein falscher Name oder eine falsche Zahl an Argumenten bliebe sonst unbemerkt, weil GDScript danach übernimmt.
    auto script = [&](Value &self, const Key &method) {
        world.release();
        Var none;
        GDExtensionCallError e{};
        VariantCall(&self, &method.s, step, &method == &seek || &method == &rejoin ? 0 : 1, &none, &e);
        if (e.error != GDEXTENSION_CALL_OK) ++failed;
    };
    for (int64_t i = 0; i < n; ++i) {
        void *node = object(ids[i]);
        if (!node) continue;
        GDExtensionBool inside = false, able = false, alone = false;
        ObjectMethodBindPtrcall(in_tree, node, nullptr, &inside);
        if (!inside) continue;
        ObjectMethodBindPtrcall(can_process, node, nullptr, &able);
        ObjectMethodBindPtrcall(own_process, node, nullptr, &alone);
        if (!able || alone) continue;
        Value self(GDEXTENSION_VARIANT_TYPE_OBJECT, &node);
        const Key *method = &whole;
        if (slots[i] >= 0 && world.look() && world.native) {
            Reader r{&self};
            const bool alive = r.flag(K->alive);
            if (r.ok && (!alive || !world.running)) {
                put(&self, K->group_speed, -1.0);
                continue;
            }
            // Neu fragen nach jedem Aufruf in GDScript.
            bool quiet = false;
            auto ready = [&] {
                quiet = S.calm_of(ids[i], slots[i]).valid && !r.flag(K->tick_odd);
                return (quiet || (!r.id(K->rescue) && S.time >= r.num(K->shelter_until))) && r.ok;
            };
            if (r.ok && ready()) {
                put(&self, K->group_speed, -1.0);
                S.drifted = false;
                Outcome result = unit_tick(&self, frame, world.map(), slots[i], IN_PARTS, quiet);
                method = &rest;
                // Höchstens einmal Schuss, dann Zielsuche, dann zurück auf den Weg.
                for (int part = 0; part < 3 && result != GIVE_UP && result != DONE; ++part) {
                    ++(result == SHOOT ? shots : result == SEEK ? scans : rejoined);
                    script(self, result == SHOOT ? shoot : result == SEEK ? seek : rejoin);
                    // Ein Schuss kann Einheiten und Häuser zerstören, auch die Karte ist danach neu zu lesen.
                    result = GIVE_UP;
                    method = &orders;
                    if (r.flag(K->alive) && ready() && world.look() && world.native)
                        result = unit_tick(&self, frame, world.map(), slots[i], STATUS_DONE, quiet);
                }
                if (result != DONE && method == &orders) ++late;
                if (result == DONE) {
                    ++done;
                    if (S.drifted) world.release();
                    continue;
                }
            }
        }
        script(self, *method);
    }
    // Für tools/tick_compare.gd: Belegt, dass ein Vergleich diese Wege auch genommen hat.
    static Key shot_ticks("shot_ticks"), scan_ticks("scan_ticks"), fire_ticks("fire_ticks"), rest_ticks("rest_ticks"),
        failed_calls("failed_calls"), rush_ticks("rush_ticks"), rejoin_ticks("rejoin_ticks"), point_ticks("point_ticks");
    Reader g{args[3]};
    auto count_up = [&](const Key &k, int64_t by) {
        if (by) put(const_cast<void *>(args[3]), k, int64_t(g.num(k))+by);
    };
    count_up(shot_ticks, shots);
    count_up(scan_ticks, scans);
    count_up(fire_ticks, S.fired);
    count_up(rest_ticks, late);
    count_up(rush_ticks, S.rushed);
    count_up(rejoin_ticks, rejoined);
    count_up(point_ticks, S.points);
    count_up(failed_calls, failed+S.failed);
    VariantDestroy(out);
    GetVariantFromTypeConstructor(GDEXTENSION_VARIANT_TYPE_INT)(out, &done);
}

bool run_setup() {
    Key node("Node"), able("can_process"), own("is_physics_processing");
    can_process = ClassdbGetMethodBind(&node.s, &able.s, 36873697);
    own_process = ClassdbGetMethodBind(&node.s, &own.s, 36873697);
    return can_process && own_process;
}
