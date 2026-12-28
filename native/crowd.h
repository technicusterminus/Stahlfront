// Fernmodelle der Infanterie: ein Aufruf je Bild statt eines _process je Figur. Entspricht dem Teil von
// scripts/infantry_detail.gd::_process, der bei sichtbarem Fernmodell läuft. Reine Darstellung.
GDExtensionMethodBindPtr current_animation, speed_scale_of, global_position, in_tree, visible_in_tree, set_instance;
constexpr int palette_steps = 24;   // march_palette.gd STEPS
struct Figure {
    uint64_t detail = 0, player = 0;
    void *playing = nullptr;        // Zeiger des StringName, nur zum Vergleichen
    double clip = -1, length = 1, elapsed = 0, delay = 0.1;
    bool loops = false;
};
struct Crowd {
    std::vector<Figure> all;
    std::unordered_map<uint64_t, size_t> place;
    void remove(size_t i) {
        place.erase(all[i].detail);
        if (i+1 < all.size()) {
            all[i] = all.back();
            place[all[i].detail] = i;
        }
        all.pop_back();
    }
} C;

// crowd(Fernmodell, AnimationPlayer, was): 1 = aufnehmen, 2 = Bewegung neu lesen, 0 = entlassen.
// Beim Entlassen kommt (Bewegung, Zeit) zurück, damit das Nahmodell dort weitermacht.
void crowd(void *, const void *const *args, GDExtensionInt count, void *out, GDExtensionCallError *err) {
    err->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
    if (count != 3 || VariantGetType(args[0]) != GDEXTENSION_VARIANT_TYPE_OBJECT ||
        VariantGetType(args[1]) != GDEXTENSION_VARIANT_TYPE_OBJECT || VariantGetType(args[2]) != GDEXTENSION_VARIANT_TYPE_INT) return;
    err->error = GDEXTENSION_CALL_OK;
    const uint64_t id = VariantGetObjectInstanceId(args[0]);
    const int64_t what = *static_cast<const int64_t *>(raw(args[2]));
    const auto it = C.place.find(id);
    if (what == 1) {
        Figure f;
        f.detail = id;
        f.player = VariantGetObjectInstanceId(args[1]);
        if (it != C.place.end()) {
            C.all[it->second] = f;
        } else {
            C.place[id] = C.all.size();
            C.all.push_back(f);
        }
        return;
    }
    if (it == C.place.end()) return;
    if (what == 2) {
        C.all[it->second].clip = -1;
        return;
    }
    const float state[2] = {float(C.all[it->second].clip), float(C.all[it->second].elapsed)};
    C.remove(it->second);
    VariantDestroy(out);
    GetVariantFromTypeConstructor(GDEXTENSION_VARIANT_TYPE_VECTOR2)(out, const_cast<float *>(state));
}

// step(Zeit, Kamerastandort): alle Fernmodelle um ein Bild weiter.
void crowd_step(void *, const void *const *args, GDExtensionInt count, void *, GDExtensionCallError *err) {
    err->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
    if (count != 2 || VariantGetType(args[0]) != GDEXTENSION_VARIANT_TYPE_FLOAT ||
        VariantGetType(args[1]) != GDEXTENSION_VARIANT_TYPE_VECTOR3) return;
    err->error = GDEXTENSION_CALL_OK;
    static Key row_name("row"), read_clip("_read_clip"), change("_switch");
    const double delta = *static_cast<const double *>(raw(args[0]));
    const Vec3 eye = *static_cast<const Vec3 *>(raw(args[1]));
    // Von hinten nach vorn: Entlassene Figuren tauschen den Platz mit einer schon gerechneten.
    for (size_t i = C.all.size(); i-- > 0;) {
        if (i >= C.all.size()) continue;
        const uint64_t id = C.all[i].detail;
        void *detail = object(id), *player = object(C.all[i].player);
        if (!detail || !player) {
            C.remove(i);
            continue;
        }
        GDExtensionBool inside = false;
        ObjectMethodBindPtrcall(in_tree, detail, nullptr, &inside);
        if (!inside) continue;
        Value self(GDEXTENSION_VARIANT_TYPE_OBJECT, &detail);
        C.all[i].delay -= delta;
        if (C.all[i].delay <= 0) {
            C.all[i].delay = 0.1;
            Vec3 p;
            ObjectMethodBindPtrcall(global_position, detail, nullptr, &p);
            const float x = eye.x-p.x, y = eye.y-p.y, z = eye.z-p.z;
            if (!(x*x+y*y+z*z > 26.0f*26.0f)) {
                GDExtensionBool far_view = false;
                Value flag(GDEXTENSION_VARIANT_TYPE_BOOL, &far_view);
                const void *one[] = {&flag};
                Var none;
                GDExtensionCallError e{};
                VariantCall(&self, &change.s, one, 1, &none, &e);
                continue;
            }
        }
        Name playing;
        ObjectMethodBindPtrcall(current_animation, player, nullptr, &playing);
        void *now = *reinterpret_cast<void **>(playing.bytes);
        if (C.all[i].clip < 0 || now != C.all[i].playing) {
            // Länge und Wiederholung nur beim Wechsel der Bewegung abfragen. Unbekannte Bewegung: Nahmodell.
            Var state;
            GDExtensionCallError e{};
            VariantCall(&self, &read_clip.s, nullptr, 0, &state, &e);
            if (i >= C.all.size() || C.all[i].detail != id) continue;
            if (e.error != GDEXTENSION_CALL_OK || state.type() != packed || length_of(&state) != 4) {
                C.remove(i);
                continue;
            }
            const double *v = PackedFloat64ArrayOperatorIndexConst(inner[packed](&state), 0);
            C.all[i].playing = now;
            C.all[i].clip = v[0];
            C.all[i].length = v[1];
            C.all[i].elapsed = v[2];
            C.all[i].loops = v[3] != 0;
        }
        Figure &f = C.all[i];
        double pace = 1;
        ObjectMethodBindPtrcall(speed_scale_of, player, nullptr, &pace);
        f.elapsed += delta*pace;
        f.elapsed = f.loops ? std::fmod(f.elapsed, f.length) : std::min(f.elapsed, f.length);
        if (f.elapsed < 0) f.elapsed += f.length;
        GDExtensionBool shown = false;
        ObjectMethodBindPtrcall(visible_in_tree, detail, nullptr, &shown);
        if (!shown) continue;
        double row = f.clip*(palette_steps+1)+palette_steps*f.elapsed/f.length;
        Value value(GDEXTENSION_VARIANT_TYPE_FLOAT, &row);
        const void *set[] = {&row_name.s, &value};
        ObjectMethodBindPtrcall(set_instance, detail, set, nullptr);
    }
}

bool crowd_setup() {
    auto bind = [](const char *c, const char *m, int64_t hash) {
        Key cls(c), method(m);
        return ClassdbGetMethodBind(&cls.s, &method.s, hash);
    };
    current_animation = bind("AnimationPlayer", "get_current_animation", 2002593661);
    speed_scale_of = bind("AnimationPlayer", "get_speed_scale", 1740695150);
    global_position = bind("Node3D", "get_global_position", 3360562783);
    visible_in_tree = bind("Node3D", "is_visible_in_tree", 36873697);
    in_tree = bind("Node", "is_inside_tree", 36873697);
    set_instance = bind("GeometryInstance3D", "set_instance_shader_parameter", 3776071444);
    return current_animation && speed_scale_of && global_position && visible_in_tree && in_tree && set_instance;
}
