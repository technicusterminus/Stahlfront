// Ein Takt einer Fußeinheit. Entspricht Unit._physics_process in scripts/unit.gd.
// Grundregel: erst alles lesen und rechnen, dann schreiben. Jeder seltene Fall (Schuss, Zielsuche,
// Wegpunkt erreicht, neuer Weg, Sonderfähigkeit) gibt false zurück, bevor etwas verändert wurde.
// Dann läuft derselbe Takt unverändert in GDScript. Winkelfunktionen kommen aus Godot, damit
// die Ergebnisse bis aufs letzte Bit gleich bleiben.
struct Var : Storage {
    Var() { std::memset(bytes, 0, sizeof bytes); }
    ~Var() { VariantDestroy(this); }
    Var(const Var &) = delete;
    Var &operator=(const Var &) = delete;
    GDExtensionVariantType type() const { return VariantGetType(this); }
};
struct Vec3 { float x, y, z; };
struct Pose { float basis[9]; Vec3 at; };

GDExtensionVariantGetInternalPtrFunc inner[GDEXTENSION_VARIANT_TYPE_VARIANT_MAX];
GDExtensionPtrUtilityFunction u_atan2, u_rotate, u_lerp_angle, u_wrapf;
GDExtensionPtrConstructor make_basis;
GDExtensionPtrBuiltInMethod array_size, array_append;
GDExtensionMethodBindPtr get_position, get_transform, set_transform, is_visible, set_watch;

struct Key {
    Storage s;
    explicit Key(const char *n) { StringNameNewWithLatin1Chars(&s, n, true); }
};
#define KEYS(X) X(stun_until) X(carrier) X(garrison) X(burst_left) X(path_wait) X(cover_goal) X(order) X(def) X(weapon) \
    X(cd) X(scan_t) X(repath_t) X(suppress) X(pinned) X(last_hit_t) X(hp) X(max_hp) X(shield) X(max_shield) X(shield_link) \
    X(_shield_link_check) X(_aura_t) X(aura) X(field_aid) X(regen) X(rank) X(_last_fire_t) X(_still_t) X(stealthed) \
    X(speed_now) X(want) X(target) X(path) X(heading) X(radius) X(owner_id) X(alive) X(is_depot) X(is_unit) X(flying) \
    X(_formation_slot) X(slot_tries) X(guard_pos) X(_resume) X(dest) X(horde) X(_horde_t) X(cover_until) X(speed_mult) X(march_speed) \
    X(_progress_point) X(_best_distance) X(stuck_t) X(group_goal) X(group_speed) X(group_slot) X(_close_pass_until) X(_anim_t) \
    X(_anim_rest) X(_pose_heading) X(_anim_frame) X(_foot_state) X(_foot_speed) X(_foot_stride) X(_last_animated_shot) X(_has_shoot) \
    X(_infantry_detail) X(_foot_player) X(_shown_upgrades) X(rescue) X(_dive_at) X(_brace_at) X(treating_until) X(upgrades) X(speed_scale) \
    X(tick_odd) X(shelter_until)
struct Keys {
#define X(n) Key n{#n};
    KEYS(X)
#undef X
};
Keys *K;

enum { OTHER, IDLE, MOVE, ATTACKMOVE, ATTACK, GUARD };
struct Reader {
    const void *self;
    bool ok = true;
    void get(const Key &k, Var &v) {
        GDExtensionBool valid = false;
        VariantGetNamed(self, &k.s, &v, &valid);
        ok = ok && valid;
    }
    double num(const Key &k) {
        Var v;
        get(k, v);
        const auto t = v.type();
        if (t == GDEXTENSION_VARIANT_TYPE_FLOAT) return *static_cast<double *>(inner[t](&v));
        if (t == GDEXTENSION_VARIANT_TYPE_INT) return double(*static_cast<int64_t *>(inner[t](&v)));
        if (t == GDEXTENSION_VARIANT_TYPE_BOOL) return *static_cast<uint8_t *>(inner[t](&v)) ? 1 : 0;
        ok = false;
        return 0;
    }
    bool flag(const Key &k) { return num(k) != 0; }
    Vec3 vec(const Key &k) {
        Var v;
        get(k, v);
        const auto t = v.type();
        if (t != GDEXTENSION_VARIANT_TYPE_VECTOR3) { ok = false; return {}; }
        return *static_cast<Vec3 *>(inner[t](&v));
    }
    // 0 = kein Objekt, sonst Kennung. Freigegebene Objekte erkennt erst object().
    uint64_t id(const Key &k) {
        Var v;
        get(k, v);
        return v.type() == GDEXTENSION_VARIANT_TYPE_OBJECT ? VariantGetObjectInstanceId(&v) : 0;
    }
    int order() {
        Var v;
        get(K->order, v);
        const auto t = v.type();
        if (t != GDEXTENSION_VARIANT_TYPE_STRING) { ok = false; return OTHER; }
        char32_t text[11];
        const int64_t n = StringToUtf32Chars(inner[t](&v), text, 11);
        static const std::u32string_view names[] = {U"", U"idle", U"move", U"attackmove", U"attack", U"guard"};
        for (int i = 1; i < 6; ++i)
            if (names[i].size() == size_t(n) && !std::memcmp(text, names[i].data(), n*sizeof(char32_t))) return i;
        return OTHER;
    }
};

void put(void *self, const Key &k, GDExtensionVariantType type, const void *value) {
    Value v(type, const_cast<void *>(value));
    GDExtensionBool valid = false;
    VariantSetNamed(self, &k.s, &v, &valid);
}
void put(void *self, const Key &k, double v) { put(self, k, GDEXTENSION_VARIANT_TYPE_FLOAT, &v); }
void put(void *self, const Key &k, int64_t v) { put(self, k, GDEXTENSION_VARIANT_TYPE_INT, &v); }
void put(void *self, const Key &k, bool v) {
    GDExtensionBool b = v;
    put(self, k, GDEXTENSION_VARIANT_TYPE_BOOL, &b);
}
void put(void *self, const Key &k, const Vec3 &v) { put(self, k, GDEXTENSION_VARIANT_TYPE_VECTOR3, &v); }

double angle2(GDExtensionPtrUtilityFunction f, double a, double b) {
    const void *args[] = {&a, &b};
    double r;
    f(&r, args, 2);
    return r;
}
double angle3(GDExtensionPtrUtilityFunction f, double a, double b, double c) {
    const void *args[] = {&a, &b, &c};
    double r;
    f(&r, args, 3);
    return r;
}
constexpr double half_turn = 3.14159265358979323846;
// GDScript: Vector2(a.x-b.x, a.z-b.z).length()
double flat(const Vec3 &a, const Vec3 &b) {
    const float x = float(double(a.x)-b.x), z = float(double(a.z)-b.z);
    return std::sqrt(x*x+z*z);
}
bool same(const Vec3 &a, const Vec3 &b) { return a.x == b.x && a.y == b.y && a.z == b.z; }
bool finite(const Vec3 &v) { return std::isfinite(v.x) && std::isfinite(v.y) && std::isfinite(v.z); }

// Feste Werte einer Einheitenart, einmal je (def, weapon) aus Unit._tick_traits gelesen.
// Das Spiel ersetzt beide Wörterbücher bei Änderungen durch Kopien.
enum { T_SPEED, T_SIGHT, T_STEALTH, T_SPECIAL, T_HORDE, T_PAIR, T_BREAK, T_RAID,
       T_ARMED, T_RANGE, T_MINRANGE, T_AIR, T_GROUND, T_DEMOLITION, T_COUNT };
struct Traits {
    Var def, weapon;   // hält die Wörterbücher fest, damit ihre Adresse eindeutig bleibt
    double v[T_COUNT];
};

// Selten wechselnde Werte einer Einheit. Sie gelten, solange valid gesetzt und Unit.tick_odd false ist. Dann steckt
// die Einheit auch in keinem seltenen Zustand: Haus, Transport, Betäubung, Bergung, Schutz, Deckung, Haltung.
struct Calm {
    uint64_t id = 0, player = 0, detail = 0;
    bool valid = false, shoots = false;
    const double *traits = nullptr;
    double max_hp = 0, max_shield = 0;
};
struct Sort { bool unit, depot, flying; };   // fest für jedes Objekt ab dem Aufstellen

struct Session {
    std::vector<uint64_t> units;
    std::vector<double> rows;
    std::unordered_map<uint64_t, int64_t> nids;
    std::map<std::pair<void *, void *>, std::unique_ptr<Traits>> traits;
    double time = 0, delta = 0, rain = 0;
    bool drifted = false;   // zuletzt bewegte Einheit hat die Reserve des Feinrasters fast verbraucht
    int64_t fired = 0, rushed = 0, points = 0, failed = 0;   // in diesem Takt: Salven, davon im Durchbruch, Wegpunkte, misslungene Aufrufe
    bool openings = false, tactics_off = false, field_cover = false;
    uint64_t hostile[64] = {};
    std::unordered_map<uint64_t, Calm> calm;
    std::vector<Calm *> place;   // dieselben Einträge nach Zeile der Gruppenrechnung
    std::unordered_map<uint64_t, Sort> sorts;
    // Neue Partie, geladener Stand oder zu viele alte Kennungen.
    bool outdated(double now) const {
        return now < time || nids.size() > 20000 || traits.size() > 2000 || calm.size() > 20000 || sorts.size() > 20000;
    }
    void forget() {
        nids.clear();
        traits.clear();
        calm.clear();
        place.clear();
        sorts.clear();
    }
    Calm &calm_of(uint64_t id, int64_t slot) {
        const size_t i = size_t((slot-header)/stride);
        if (i >= place.size()) place.resize(i+1);
        Calm *&c = place[i];
        if (!c || c->id != id) {
            c = &calm[id];
            c->id = id;
        }
        return *c;
    }
} S;

void *object(uint64_t id) { return id ? ObjectGetInstanceFromId(id) : nullptr; }

int64_t nid_of(uint64_t id, void *self) {
    const auto it = S.nids.find(id);
    if (it != S.nids.end()) return it->second;
    static Key meta("get_meta"), tag("nid");
    int64_t zero = 0, result = 0;
    Value name(name_type, &tag.s), none(GDEXTENSION_VARIANT_TYPE_INT, &zero);
    const void *args[] = {&name, &none};
    Var r;
    GDExtensionCallError e{};
    VariantCall(self, &meta.s, args, 2, &r, &e);
    if (e.error == GDEXTENSION_CALL_OK && r.type() == GDEXTENSION_VARIANT_TYPE_INT)
        result = *static_cast<int64_t *>(inner[GDEXTENSION_VARIANT_TYPE_INT](&r));
    return S.nids[id] = result;
}

const double *traits_of(void *self, Reader &r) {
    Var def, weapon;
    r.get(K->def, def);
    r.get(K->weapon, weapon);
    if (!r.ok || def.type() != GDEXTENSION_VARIANT_TYPE_DICTIONARY) return nullptr;
    auto address = [](Var &v) -> void * {
        return v.type() == GDEXTENSION_VARIANT_TYPE_DICTIONARY ? *static_cast<void **>(inner[v.type()](&v)) : nullptr;
    };
    const auto key = std::make_pair(address(def), address(weapon));
    const auto it = S.traits.find(key);
    if (it != S.traits.end()) return it->second->v;
    static Key method("_tick_traits");
    Var list;
    GDExtensionCallError e{};
    VariantCall(self, &method.s, nullptr, 0, &list, &e);
    int64_t size = 0;
    if (e.error != GDEXTENSION_CALL_OK || list.type() != packed ||
        !call(&list, "size", nullptr, 0, &size) || size != T_COUNT) return nullptr;
    auto t = std::make_unique<Traits>();
    const double *p = PackedFloat64ArrayOperatorIndexConst(inner[packed](&list), 0);
    std::copy(p, p+T_COUNT, t->v);
    std::swap(static_cast<Storage &>(t->def), static_cast<Storage &>(def));
    std::swap(static_cast<Storage &>(t->weapon), static_cast<Storage &>(weapon));
    return (S.traits[key] = std::move(t))->v;
}

// GIVE_UP: GDScript muss den Takt übernehmen. Geschrieben ist nichts, was sein Ergebnis ändert, höchstens tick_odd
// oder eine schon erledigte Abfrage (Heilung, Hordenbonus) samt neuer Frist.
// SHOOT, SEEK, REJOIN: Der Status steht, jetzt ist der Schuss (_do_burst), die Zielsuche (_seek) oder der Weg
// zurück auf den Marsch (_rejoin) dran, alles in GDScript. Danach geht es mit STATUS_DONE weiter.
enum Outcome { GIVE_UP, DONE, SHOOT, SEEK, REJOIN };
enum Stage { WHOLE, IN_PARTS, STATUS_DONE };

// quiet: Die gemerkten Werte gelten, tick_odd ist gerade gelesen.
Outcome unit_tick(void *self, int64_t frame, const MapView &map, int64_t slot, Stage stage, bool quiet) {
    Reader r{self};
    const bool after = stage == STATUS_DONE;
    const double t = S.time, dt = S.delta;
    const uint64_t me = VariantGetObjectInstanceId(self);
    if (slot < header || slot+stride > int64_t(S.rows.size()) || S.units[(slot-header)/stride] != me) return GIVE_UP;
    const bool salvo = r.num(K->burst_left) > 0;
    if ((salvo && stage == WHOLE) || !r.ok) return GIVE_UP;
    Calm &calm = S.calm_of(me, slot);
    double dive = 0, brace = 0, treating_until = 0;
    if (!quiet) {
        calm.valid = false;
        if (r.num(K->garrison) >= 0 || t < r.num(K->stun_until) || r.num(K->path_wait) > 0 || r.id(K->carrier) ||
            finite(r.vec(K->cover_goal)) || !r.ok) return GIVE_UP;
        calm.traits = traits_of(self, r);
        if (!calm.traits) return GIVE_UP;
        calm.max_hp = r.num(K->max_hp);
        calm.max_shield = r.num(K->max_shield);
        calm.player = r.id(K->_foot_player);
        calm.detail = r.id(K->_infantry_detail);
        calm.shoots = r.flag(K->_has_shoot);
        dive = r.num(K->_dive_at);
        brace = r.num(K->_brace_at);
        treating_until = r.num(K->treating_until);
        const bool over = t >= dive && t-dive >= 1.6 && t >= brace && t-brace >= 1.05 && t >= treating_until;
        if (over && !r.id(K->rescue) && t >= r.num(K->shelter_until) && r.ok) {
            put(self, K->tick_odd, false);
            calm.valid = quiet = true;
        }
        if (!r.ok) return GIVE_UP;
    }
    const double *T = calm.traits;
    if (T[T_SPECIAL]) return GIVE_UP;
    const int order = r.order();
    if (order == OTHER) return GIVE_UP;
    const double *row = &S.rows[slot];
    void *node = object(me);
    if (!node || row[19] < 0) return GIVE_UP;
    Pose pose;
    ObjectMethodBindPtrcall(get_transform, node, nullptr, &pose);
    const Vec3 here = pose.at;
    if (here.x != row[0] || here.z != row[1]) return GIVE_UP;

    // ---- Status
    // Nach Schuss oder Zielsuche ist der Status dieses Takts schon gerechnet und geschrieben.
    const double passed = after ? 0 : dt;
    const double cd = r.num(K->cd)-passed, scan = r.num(K->scan_t)-passed, repath = r.num(K->repath_t)-passed;
    const double speed_before = r.num(K->speed_now), suppress0 = r.num(K->suppress);
    const double hp0 = r.num(K->hp), max_hp = calm.max_hp, max_shield = calm.max_shield;
    const double last_hit = suppress0 > 0 || max_shield > 0 || hp0 < max_hp ? r.num(K->last_hit_t) : 0;
    const bool pinned0 = r.flag(K->pinned);
    double suppress = suppress0;
    bool pinned = pinned0;
    if (!after && suppress > 0) {
        if (T[T_PAIR] && order == GUARD) return GIVE_UP;
        if (t-last_hit > 1.5) suppress = std::max(0.0, suppress-0.35*dt);
        if (pinned && suppress < 0.4) pinned = false;
    }
    const double shield0 = max_shield > 0 ? r.num(K->shield) : 0;
    double shield = shield0;
    if (!after && max_shield > 0) {
        if (S.openings && t >= r.num(K->_shield_link_check)) return GIVE_UP;
        if (shield < max_shield) {
            if (order == GUARD) return GIVE_UP;
            const bool link = r.flag(K->shield_link);
            if (t-last_hit > (link ? 2.5 : 4.0))
                shield = std::min(max_shield, shield+max_shield*(link ? 0.2 : 0.12)*dt);
        }
    }
    // Heilungsquellen schreibt GDScript nur an der Einheit selbst. Gibt C++ den Takt später ab, entfällt es dort.
    if (!after && t > r.num(K->_aura_t)) {
        static Key check("_check_aura");
        Var none;
        GDExtensionCallError e{};
        VariantCall(self, &check.s, nullptr, 0, &none, &e);
        if (e.error != GDEXTENSION_CALL_OK) {
            ++S.failed;
            return GIVE_UP;
        }
    }
    double fired = r.num(K->_last_fire_t);
    double still0 = 0, still = 0;
    if (!after && T[T_STEALTH]) {
        if (order == GUARD) return GIVE_UP;
        still0 = r.num(K->_still_t);
        still = speed_before > 0.3 || t-fired < 3.0 ? 0.0 : still0+dt;
        if ((still > 2.0) != r.flag(K->stealthed)) return GIVE_UP;
    }
    double hp = hp0;
    if (!after && hp < max_hp) {
        double rate = r.num(K->regen);
        const bool aura = r.flag(K->aura), aid = r.flag(K->field_aid) && t-last_hit > 4.0;
        if (r.num(K->rank) >= 2) rate = std::max(rate, 0.01);
        if (aura) rate = std::max(rate, 0.02);
        if (aid) rate = std::max(rate, 0.025);
        if (rate > 0 && (t-last_hit > 6.0 || aura || aid)) hp = std::min(max_hp, hp+max_hp*rate*dt);
    }
    if (!r.ok) return GIVE_UP;
    auto settle = [&] {
        if (after) return;
        put(self, K->cd, cd);
        put(self, K->scan_t, scan);
        put(self, K->repath_t, repath);
        if (suppress != suppress0) put(self, K->suppress, suppress);
        if (pinned != pinned0) put(self, K->pinned, pinned);
        if (shield != shield0) put(self, K->shield, shield);
        if (still != still0) put(self, K->_still_t, still);
        if (hp != hp0) put(self, K->hp, hp);
    };
    auto pass = [&](Outcome to) {
        settle();
        if (!after) put(self, K->want, Vec3{0, 0, 0});
        return to;
    };
    if (salvo && !after) return pass(SHOOT);

    // ---- Ziel
    const int64_t owner = int64_t(r.num(K->owner_id));
    if (owner < 0 || owner >= 64) return GIVE_UP;
    Var target_var;
    r.get(K->target, target_var);
    const bool had_target = target_var.type() != GDEXTENSION_VARIANT_TYPE_NIL;
    // Für GDScript ist ein freigegebenes Objekt gleich null.
    void *aimed = target_var.type() == GDEXTENSION_VARIANT_TYPE_OBJECT ? object(VariantGetObjectInstanceId(&target_var)) : nullptr;
    void *target = T[T_ARMED] && order != MOVE ? aimed : nullptr;
    Vec3 goal{};
    double target_radius = 0;
    bool target_flying = false;
    if (target) {
        Reader q{&target_var};
        const uint64_t it = VariantGetObjectInstanceId(&target_var);
        auto sort = S.sorts.find(it);
        if (sort == S.sorts.end()) {
            const Sort fresh{q.flag(K->is_unit), q.flag(K->is_depot), q.flag(K->flying)};
            if (!q.ok) return GIVE_UP;
            sort = S.sorts.emplace(it, fresh).first;
        }
        bool valid = q.flag(K->alive) && !sort->second.depot;
        if (valid && sort->second.unit) {
            Var c;
            q.get(K->carrier, c);
            valid = c.type() != GDEXTENSION_VARIANT_TYPE_OBJECT || !object(VariantGetObjectInstanceId(&c));
        }
        if (valid) {
            const int64_t o = int64_t(q.num(K->owner_id));
            valid = o >= 0 && o < 64 && (S.hostile[owner] >> o & 1);
        }
        if (valid) {
            target_flying = sort->second.flying;
            valid = T[target_flying ? T_AIR : T_GROUND] != 0;
        }
        if (valid) {
            ObjectMethodBindPtrcall(get_position, target, nullptr, &goal);
            target_radius = q.num(K->radius);
        } else {
            target = nullptr;
        }
        if (!q.ok) return GIVE_UP;
    }

    // ---- Befehl
    const double heading0 = r.num(K->heading);
    double heading = heading0;
    const Vec3 want0 = r.vec(K->want);
    Vec3 want{0, 0, 0}, next{0, 0, 0};
    double pace = -1, best = 0, stuck0 = 0, stuck = 0;
    bool followed = false, progressed = false, passed_point = false, drop = false, set_resume = false, shoot = false, wipe = false, rush = false;
    Var path_var;
    r.get(K->path, path_var);
    if (!r.ok || path_var.type() != GDEXTENSION_VARIANT_TYPE_ARRAY) return GIVE_UP;
    void *path = inner[GDEXTENSION_VARIANT_TYPE_ARRAY](&path_var);
    int64_t steps = 0;
    array_size(path, nullptr, &steps, 0);

    // false = GDScript muss übernehmen
    auto follow = [&]() -> bool {
        if (steps == 0 || S.rain >= 0.03) return false;
        auto point = [&](int64_t i) {
            void *p = ArrayOperatorIndexConst(path, i);
            if (VariantGetType(p) != GDEXTENSION_VARIANT_TYPE_VECTOR3) r.ok = false;
            return r.ok ? *static_cast<Vec3 *>(inner[GDEXTENSION_VARIANT_TYPE_VECTOR3](p)) : Vec3{};
        };
        next = point(0);
        double d = flat(here, next);
        bool last = steps == 1;
        if (last && d < 1.0) return false;
        if (!last && d < 2.2) {
            const Vec3 after_next = point(1);
            if (d < 0.7 || map.line_open(here.x, here.z, after_next.x, after_next.z)) {
                passed_point = true;
                next = after_next;
                d = flat(here, next);
                last = steps == 2;
            }
        }
        if (!r.ok || d == 0) return false;
        float dx = float(double(next.x)-here.x), dz = float(double(next.z)-here.z);
        const float len = std::sqrt(dx*dx+dz*dz);
        dx /= len;
        dz /= len;
        double speed = T[T_SPEED]*r.num(K->speed_mult);
        if (pinned) speed *= 0.6;
        const double march = r.num(K->march_speed);
        if (march > 0 && (order == MOVE || order == ATTACKMOVE)) speed = std::min(speed, march);
        if (last && d < 3.0) speed *= std::max(d/3.0, 0.35);
        want = {dx*float(speed), 0, dz*float(speed)};
        pace = speed;
        best = r.num(K->_best_distance);
        stuck0 = r.num(K->stuck_t);
        progressed = !same(next, r.vec(K->_progress_point)) || d < best-0.3;
        stuck = progressed ? 0 : stuck0+dt;
        if (progressed) best = d;
        followed = true;
        return r.ok && stuck <= 1.4;
    };
    // Dreht zum Ziel. Steht die Waffe und ist sie geladen, fällt der Schuss unten beim Schreiben.
    auto aim = [&](double d) {
        const double a = angle2(u_atan2, double(goal.x)-here.x, double(goal.z)-here.z);
        heading = angle3(u_rotate, heading, a, 6.0*dt);
        const bool aligned = std::abs(angle3(u_wrapf, heading-a, -half_turn, half_turn)) < 0.15;
        shoot = aligned && cd <= 0 && !salvo && d >= T[T_MINRANGE]-1.0;
    };
    auto engage = [&]() -> bool {
        const double d = flat(here, goal)-target_radius;
        if (d > T[T_RANGE]) {
            if ((order == IDLE || order == GUARD) && !S.tactics_off && pinned && t < r.num(K->cover_until)) return false;
            return repath > 0 && follow();
        }
        if (T[T_DEMOLITION]) return false;
        wipe = steps != 0;
        aim(d);
        return true;
    };
    switch (order) {
    case MOVE:
        if (!follow()) return GIVE_UP;
        break;
    case IDLE:
        // Der Platz in der Formation zählt nur ohne Ziel und ohne Weg.
        if (!aimed && steps == 0 && repath <= 0) {
            const Vec3 place = r.vec(K->_formation_slot);
            const double tries = r.num(K->slot_tries), radius = row[4];
            if (finite(place) && tries != 0 &&
                flat(here, place) > (tries < 0 ? std::max(1.5, radius) : std::max(3.0, radius*2.0))) return GIVE_UP;
        }
        if (target) {
            if (flat(here, r.vec(K->guard_pos)) > T[T_SIGHT]*1.6 || !engage()) return GIVE_UP;
            break;
        }
        if (T[T_ARMED]) {
            if (scan <= 0) return GIVE_UP;
            drop = had_target;
        }
        if (steps != 0 && !follow()) return GIVE_UP;
        break;
    case ATTACKMOVE: {
        const bool resume = r.flag(K->_resume);
        if (!T[T_ARMED] || (T[T_RAID] && !S.tactics_off && steps != 0 && !resume)) return GIVE_UP;
        if (!target) {
            if (scan <= 0) return stage == WHOLE ? GIVE_UP : pass(SEEK);
            // Spähtrupps entscheiden nach dem neuen Weg noch einmal anders, das bleibt in GDScript.
            if (resume) return stage == WHOLE || T[T_RAID] ? GIVE_UP : pass(REJOIN);
            if (!follow()) return GIVE_UP;
            drop = had_target;
            break;
        }
        if (T[T_BREAK] && !S.tactics_off && !pinned && !resume && steps != 0 && !target_flying) {
            // Auch wenn C++ danach abgibt: GDScript fragt erst nach Ablauf der neuen Frist wieder.
            if (t > r.num(K->_horde_t)) {
                static Key check("_check_horde");
                Var none;
                GDExtensionCallError e{};
                VariantCall(self, &check.s, nullptr, 0, &none, &e);
                if (e.error != GDEXTENSION_CALL_OK) {
                    ++S.failed;
                    return GIVE_UP;
                }
            }
            const Vec3 dest = r.vec(K->dest);
            const float ahead = float(double(dest.x)-here.x)*float(double(goal.x)-here.x)+
                float(double(dest.z)-here.z)*float(double(goal.z)-here.z);
            const double gap = flat(here, goal)-target_radius;
            if (r.flag(K->horde) && ahead > 0 && gap > T[T_RANGE]*0.65) {
                if (cd <= 0 && !salvo && gap <= T[T_RANGE] && gap >= T[T_MINRANGE]) {
                    static Key ready("_in_fire_range");
                    const void *whom[] = {&target_var};
                    Var yes;
                    GDExtensionCallError e{};
                    VariantCall(self, &ready.s, whom, 1, &yes, &e);
                    if (e.error != GDEXTENSION_CALL_OK || yes.type() != GDEXTENSION_VARIANT_TYPE_BOOL) {
                        ++S.failed;
                        return GIVE_UP;
                    }
                    if (*static_cast<uint8_t *>(inner[GDEXTENSION_VARIANT_TYPE_BOOL](&yes))) {
                        aim(gap);
                        rush = shoot;
                        break;
                    }
                }
                if (!follow()) return GIVE_UP;
                break;
            }
        }
        if (!engage()) return GIVE_UP;
        set_resume = !resume;
        break;
    }
    case ATTACK:
        if (!target || !engage()) return GIVE_UP;
        break;
    case GUARD: {
        if (!T[T_ARMED]) return GIVE_UP;
        const Vec3 post = r.vec(K->guard_pos);
        const double reach = std::max(T[T_RANGE], T[T_SIGHT]*0.9), distance = flat(here, post);
        if (target && flat(post, goal) > reach+target_radius) target = nullptr;
        if (!target && had_target) return GIVE_UP;
        const bool resume = r.flag(K->_resume);
        if (distance <= reach && target) {
            if (!engage()) return GIVE_UP;
            set_resume = !resume;
            break;
        }
        if (target || resume || (distance <= reach && scan <= 0) ||
            (steps == 0 && distance > 2.5 && repath <= 0)) return GIVE_UP;
        if (steps != 0 && !follow()) return GIVE_UP;
        break;
    }
    }
    if (!r.ok) return GIVE_UP;

    // ---- Bewegung mit den tatsächlichen Nachbarn
    double q[header+8*contact] = {here.x, here.z, want.x, want.y, want.z, dt, double(map.half), 0, map.water, 0};
    int used = header;
    double close_pass = 0;
    bool asked = false;
    const bool advancing = want.x*want.x+want.y*want.y+want.z*want.z > 0.1 &&
        (order == MOVE || order == ATTACKMOVE || order == GUARD);
    for (int j = 0; j < int(row[19]); ++j) {
        const int index = int(row[20+j]);
        const double *other = &S.rows[header+index*stride];
        if (other[4] >= 3.5) return GIVE_UP;
        void *o = object(S.units[index]);
        if (!o) continue;
        Vec3 p;
        ObjectMethodBindPtrcall(get_position, o, nullptr, &p);
        const double gap = (row[4]+other[4])*0.85;
        const double ax = double(here.x)-p.x, az = double(here.z)-p.z;
        if (std::abs(ax) > gap+0.001 || std::abs(az) > gap+0.001) continue;
        const float fx = float(ax), fz = float(az);
        const double square = fx*fx+fz*fz;
        if (square > (gap+0.001)*(gap+0.001)) continue;
        Value node_var(GDEXTENSION_VARIANT_TYPE_OBJECT, &o);
        Reader n{&node_var};
        // Flieger und Schiffe stehen mit -2 im Raster.
        const bool counts = n.flag(K->alive) && !(other[7] < -1 && n.flag(K->flying)) && n.num(K->garrison) < 0;
        if (!n.ok) return GIVE_UP;
        if (!counts) continue;
        const bool mine = int64_t(n.num(K->owner_id)) == owner;
        double weight = 1.0;
        bool priority = false;
        if (mine && advancing) {
            const int theirs = n.order();
            priority = theirs == MOVE || theirs == ATTACKMOVE || theirs == GUARD;
        }
        if (!n.ok) return GIVE_UP;
        if (priority || square < 0.000101) {
            const bool first = nid_of(me, self) < nid_of(S.units[index], &node_var);
            if (priority) weight = first ? 0.2 : 1.2;
            if (!first) weight = -weight;
        }
        q[used++] = p.x;
        q[used++] = p.z;
        q[used++] = gap;
        q[used++] = weight;
        if (mine && !asked) {
            close_pass = r.num(K->_close_pass_until);
            asked = true;
        }
        q[used++] = mine && t < close_pass;
    }
    advance(q, used, map);
    if (q[7] || !r.ok) return GIVE_UP;
    want = {float(q[2]), float(q[3]), float(q[4])};
    if (double(std::sqrt(want.x*want.x+want.y*want.y+want.z*want.z)) > 0.1)
        heading = angle3(u_lerp_angle, heading, angle2(u_atan2, want.x, want.z), std::min(1.0, 12.0*dt));

    // ---- Ab hier wird geschrieben
    settle();
    if (drop) {
        Var none;
        GDExtensionBool valid;
        VariantSetNamed(self, &K->target.s, &none, &valid);
    }
    if (set_resume) put(self, K->_resume, true);
    if (wipe) {
        static Key clear("clear");
        Var none;
        GDExtensionCallError e{};
        VariantCall(&path_var, &clear.s, nullptr, 0, &none, &e);
        S.failed += e.error != GDEXTENSION_CALL_OK;
    }
    if (passed_point) {
        static Key pop("pop_front");
        Var none;
        GDExtensionCallError e{};
        VariantCall(&path_var, &pop.s, nullptr, 0, &none, &e);
        S.failed += e.error != GDEXTENSION_CALL_OK;
        ++S.points;
    }
    if (shoot) {
        // Setzt nur Werte an der Einheit selbst (Nachladen, Salve, Tarnung). Die Salve beginnt im nächsten Takt.
        static Key fire("_fire");
        const void *whom[] = {&target_var};
        Var none;
        GDExtensionCallError e{};
        VariantCall(self, &fire.s, whom, 1, &none, &e);
        fired = r.num(K->_last_fire_t);
        ++S.fired;
        S.rushed += rush;
        S.failed += e.error != GDEXTENSION_CALL_OK;
    }
    if (followed) {
        put(self, K->group_goal, next);
        put(self, K->group_speed, pace);
        if (progressed) {
            put(self, K->_progress_point, next);
            put(self, K->_best_distance, best);
        }
        if (stuck != stuck0) put(self, K->stuck_t, stuck);
    }
    if (!same(want, want0)) put(self, K->want, want);
    if (heading != heading0) put(self, K->heading, heading);
    const double speed = q[6];
    if (speed != speed_before) put(self, K->speed_now, speed);
    const Vec3 up{0, 1, 0};
    const void *basis_args[] = {&up, &heading};
    Pose now;
    make_basis(now.basis, basis_args);
    now.at = {float(q[0]), float(q[5]), float(q[1])};
    bool turned = false;
    for (int i = 0; i < 9; ++i) turned = turned || now.basis[i] != pose.basis[i];
    if (turned || heading != heading0) put(self, K->_pose_heading, heading);
    if (turned || !same(now.at, pose.at)) {
        const void *args[] = {&now};
        // Unit._notification prüft nur den Abstand zum Rasterpunkt. Ist er klein, entfällt der Umweg.
        S.drifted = std::max(std::abs(double(now.at.x)-row[2]), std::abs(double(now.at.z)-row[3])) > S.rows[1]*0.7;
        GDExtensionBool on = S.drifted;
        const void *watch[] = {&on};
        if (!on) ObjectMethodBindPtrcall(set_watch, node, watch, nullptr);
        ObjectMethodBindPtrcall(set_transform, node, args, nullptr);
        if (!on) {
            on = true;
            ObjectMethodBindPtrcall(set_watch, node, watch, nullptr);
        }
    }

    // ---- Figur: nur bei Änderungen nach GDScript
    const double anim_t = r.num(K->_anim_t);
    void *player = object(calm.player);
    const bool animated = player;
    if (animated && int64_t(r.num(K->_anim_frame)) == frame) {
        put(self, K->_anim_t, anim_t+dt);
        put(self, K->_anim_rest, r.num(K->_anim_rest)+dt);
        return DONE;
    }
    put(self, K->_anim_frame, frame);
    void *detail = animated ? object(calm.detail) : nullptr;
    GDExtensionBool far_view = false;
    if (detail) ObjectMethodBindPtrcall(is_visible, detail, nullptr, &far_view);
    // Bergung und ein abgebrochenes Hinwerfen wählt immer GDScript.
    if (far_view && (quiet || !r.id(K->rescue))) {
        const bool firing = t-fired < 0.5 && calm.shoots, walking = speed > 0.4;
        const bool diving = !quiet && t >= dive && t-dive < 1.6, bracing = !quiet && t >= brace && t-brace < 1.05 && !firing;
        const bool treating = !quiet && t < treating_until && !firing && !walking && (drop || !aimed);
        // Unter Beschuss im Krater duckt sich die Figur, auch ohne niedergehalten zu sein. Mit cover_goal rechnet GDScript,
        // und die Fernfigur gibt es nur für die Modelle inf und inf_at (scripts/models.gd).
        const bool low = pinned || (suppress > 0 && S.field_cover && !S.tactics_off && map.depth(now.at.x, now.at.z) >= 0.20);
        int state = int(low)+(walking ? 2 : 0)+(firing ? 4 : 0)+(hp <= max_hp*0.35 ? 8 : 0)+(diving ? 16 : 0)+
            (treating ? 32 : 0)+(bracing ? 64 : 0)+(!quiet && t < std::max(dive, brace) ? 256 : 0);
        if (diving && (walking || firing)) state = -2;   // -1 setzt fx.gd vor jedem neuen Hinwerfen
        Var upgrades;
        r.get(K->upgrades, upgrades);
        int64_t count = -1;
        if (upgrades.type() == GDEXTENSION_VARIANT_TYPE_ARRAY)
            array_size(inner[GDEXTENSION_VARIANT_TYPE_ARRAY](&upgrades), nullptr, &count, 0);
        if (state == int(r.num(K->_foot_state)) && ((state & 6) != 4 || r.num(K->_last_animated_shot) == fired) &&
            count == int64_t(r.num(K->_shown_upgrades))) {
            if ((state & 2) && speed != r.num(K->_foot_speed)) {
                put(self, K->_foot_speed, speed);
                Value figure(GDEXTENSION_VARIANT_TYPE_OBJECT, &player);
                put(&figure, K->speed_scale, std::clamp(speed/r.num(K->_foot_stride), 0.55, 2.2));
            }
            put(self, K->_anim_t, anim_t+dt);
            put(self, K->_anim_rest, 0.0);
            return DONE;
        }
    }
    static Key animate("_animate");
    Value step(GDEXTENSION_VARIANT_TYPE_FLOAT, const_cast<double *>(&dt));
    const void *args[] = {&step};
    Var none;
    GDExtensionCallError e{};
    VariantCall(self, &animate.s, args, 1, &none, &e);
    S.failed += e.error != GDEXTENSION_CALL_OK;
    return DONE;
}

// begin(units, rows, settings): einmal je Takt nach der Gruppenrechnung.
// settings: Zeit, Schrittweite, Regen, Eröffnungen, Taktik aus, Deckung an, dann je Spieler die Maske seiner Gegner.
void tick_begin(void *, const void *const *args, GDExtensionInt count, void *, GDExtensionCallError *err) {
    err->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
    int64_t n = 0, size = 0, extra = 0;
    if (count != 3 || VariantGetType(args[0]) != GDEXTENSION_VARIANT_TYPE_ARRAY || VariantGetType(args[1]) != packed ||
        VariantGetType(args[2]) != packed || !call(const_cast<void *>(args[0]), "size", nullptr, 0, &n) ||
        !call(const_cast<void *>(args[1]), "size", nullptr, 0, &size) ||
        !call(const_cast<void *>(args[2]), "size", nullptr, 0, &extra)) return;
    if (n < 1 || size != header+n*stride || extra < 6 || extra > 70) return;
    const void *units = inner[GDEXTENSION_VARIANT_TYPE_ARRAY](const_cast<void *>(args[0]));
    const double *rows = PackedFloat64ArrayOperatorIndexConst(inner[packed](const_cast<void *>(args[1])), 0);
    const double *more = PackedFloat64ArrayOperatorIndexConst(inner[packed](const_cast<void *>(args[2])), 0);
    if (S.outdated(more[0])) S.forget();
    S.rows.assign(rows, rows+size);
    S.units.resize(n);
    for (int64_t i = 0; i < n; ++i) S.units[i] = VariantGetObjectInstanceId(ArrayOperatorIndexConst(units, i));
    S.time = more[0];
    S.delta = more[1];
    S.rain = more[2];
    S.openings = more[3] != 0;
    S.tactics_off = more[4] != 0;
    S.field_cover = more[5] != 0;
    std::fill(std::begin(S.hostile), std::end(S.hostile), 0);
    for (int64_t i = 6; i < extra; ++i) S.hostile[i-6] = uint64_t(more[i]);
    err->error = GDEXTENSION_CALL_OK;
}

int64_t length_of(const void *v) {
    int64_t n = -1;
    return call(const_cast<void *>(v), "size", nullptr, 0, &n) ? n : -1;
}

// tick(unit, frame, heights, cells, Höhen vor den Einschlägen) -> true, wenn der Takt vollständig gerechnet wurde.
void tick_unit(void *, const void *const *args, GDExtensionInt count, void *out, GDExtensionCallError *err) {
    err->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
    if (count != 5 || VariantGetType(args[0]) != GDEXTENSION_VARIANT_TYPE_OBJECT ||
        VariantGetType(args[1]) != GDEXTENSION_VARIANT_TYPE_INT ||
        VariantGetType(args[2]) != GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY ||
        VariantGetType(args[4]) != GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY ||
        VariantGetType(args[3]) != GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY) return;
    auto raw = [](const void *v) { return inner[VariantGetType(v)](const_cast<void *>(v)); };
    GDExtensionBool done = false;
    if (!S.rows.empty()) {
        const MapView map{int(S.rows[6]), PackedFloat32ArrayOperatorIndexConst(raw(args[2]), 0),
                          PackedByteArrayOperatorIndexConst(raw(args[3]), 0), S.rows[8],
                          length_of(args[4]) == length_of(args[2]) ? PackedFloat32ArrayOperatorIndexConst(raw(args[4]), 0) : nullptr};
        Reader r{args[0]};
        const int64_t slot = int64_t(r.num(K->group_slot));
        done = r.ok && unit_tick(const_cast<void *>(args[0]), *static_cast<int64_t *>(raw(args[1])), map, slot, WHOLE, false) == DONE;
    }
    VariantDestroy(out);
    GetVariantFromTypeConstructor(GDEXTENSION_VARIANT_TYPE_BOOL)(out, &done);
    err->error = GDEXTENSION_CALL_OK;
}

bool tick_setup() {
    const GDExtensionVariantType types[] = {
        GDEXTENSION_VARIANT_TYPE_BOOL, GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_FLOAT,
        GDEXTENSION_VARIANT_TYPE_STRING, GDEXTENSION_VARIANT_TYPE_VECTOR3, GDEXTENSION_VARIANT_TYPE_DICTIONARY,
        GDEXTENSION_VARIANT_TYPE_ARRAY, packed, GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY,
        GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY};
    for (auto t : types)
        if (!(inner[t] = GetVariantGetInternalPtrFunc(t))) return false;
    auto utility = [](const char *n, int64_t hash) {
        Key k(n);
        return VariantGetPtrUtilityFunction(&k.s, hash);
    };
    u_atan2 = utility("atan2", 92296394);
    u_rotate = utility("rotate_toward", 998901048);
    u_lerp_angle = utility("lerp_angle", 998901048);
    u_wrapf = utility("wrapf", 998901048);
    make_basis = VariantGetPtrConstructor(GDEXTENSION_VARIANT_TYPE_BASIS, 3);
    Key size("size"), append("append"), node("Node3D"), gp("get_position"), gt("get_transform"), st("set_transform"), vis("is_visible"), watch("set_notify_local_transform");
    array_size = VariantGetPtrBuiltinMethod(GDEXTENSION_VARIANT_TYPE_ARRAY, &size.s, 3173160232);
    array_append = VariantGetPtrBuiltinMethod(GDEXTENSION_VARIANT_TYPE_ARRAY, &append.s, 3316032543);
    get_position = ClassdbGetMethodBind(&node.s, &gp.s, 3360562783);
    get_transform = ClassdbGetMethodBind(&node.s, &gt.s, 3229777777);
    set_transform = ClassdbGetMethodBind(&node.s, &st.s, 2952846383);
    is_visible = ClassdbGetMethodBind(&node.s, &vis.s, 36873697);
    set_watch = ClassdbGetMethodBind(&node.s, &watch.s, 2586408642);
    K = new Keys;
    return u_atan2 && u_rotate && u_lerp_angle && u_wrapf && make_basis && array_size && array_append && get_position &&
        get_transform && set_transform && is_visible && set_watch;
}
