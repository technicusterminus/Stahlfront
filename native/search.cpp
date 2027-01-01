// Godot 4.7, Windows x64. No retained pointers to game objects or arrays.
#include "gdextension_interface.h"
#include <cmath>
#include <cstdint>
#include <algorithm>
#include <cstring>
#include <map>
#include <memory>
#include <string_view>
#include <unordered_map>
#include <vector>

namespace {
#define API(name) GDExtensionInterface##name name
API(VariantCall);
API(VariantConstruct);
API(VariantDestroy);
API(VariantGetType);
API(GetVariantFromTypeConstructor);
API(GetVariantToTypeConstructor);
API(VariantGetPtrDestructor);
API(CallableCustomCreate2);
API(GlobalGetSingleton);
API(StringNameNewWithLatin1Chars);
API(PackedFloat64ArrayOperatorIndex);
API(PackedFloat64ArrayOperatorIndexConst);
API(PackedFloat32ArrayOperatorIndexConst);
API(PackedByteArrayOperatorIndexConst);
API(PackedVector2ArrayOperatorIndexConst);
API(VariantGetNamed);
API(VariantSetNamed);
API(VariantGetObjectInstanceId);
API(ObjectGetInstanceFromId);
API(ObjectMethodBindPtrcall);
API(ClassdbGetMethodBind);
API(VariantGetPtrUtilityFunction);
API(VariantGetPtrConstructor);
API(VariantGetPtrBuiltinMethod);
API(GetVariantGetInternalPtrFunc);
API(ArrayOperatorIndexConst);
API(DictionaryOperatorIndex);
API(StringToUtf32Chars);
#undef API

constexpr auto packed = GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY;
constexpr auto name_type = GDEXTENSION_VARIANT_TYPE_STRING_NAME;
// Opaque, aligned storage for Godot values, initialized via the engine ABI.
struct alignas(16) Storage { unsigned char bytes[64]; };
struct Name : Storage {
    Name() { std::memset(bytes, 0, sizeof bytes); }
    explicit Name(const char *s) { StringNameNewWithLatin1Chars(this, s, false); }
    ~Name() { VariantGetPtrDestructor(name_type)(this); }
};
struct Value : Storage {
    Value(GDExtensionVariantType type, void *value) { GetVariantFromTypeConstructor(type)(this, value); }
    ~Value() { VariantDestroy(this); }
};
bool call(void *obj, const char *method, const void **args, int count, int64_t *number = nullptr) {
    Name key(method);
    Storage result;
    GDExtensionCallError error{};
    VariantCall(obj, &key, args, count, &result, &error);
    bool ok = error.error == GDEXTENSION_CALL_OK;
    if (number) {
        ok = ok && VariantGetType(&result) == GDEXTENSION_VARIANT_TYPE_INT;
        if (ok) GetVariantToTypeConstructor(GDEXTENSION_VARIANT_TYPE_INT)(number, &result);
    }
    VariantDestroy(&result);
    return ok;
}

struct Candidate { double score; int index; };
void shortlist(void *, const void *const *args, GDExtensionInt count, void *out, GDExtensionCallError *err) {
    err->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
    if (count != 5 || VariantGetType(args[0]) != packed ||
        VariantGetType(args[4]) != GDEXTENSION_VARIANT_TYPE_INT) return;
    double q[3];
    for (int i = 0; i < 3; ++i) {
        if (VariantGetType(args[i+1]) != GDEXTENSION_VARIANT_TYPE_FLOAT) return;
        GetVariantToTypeConstructor(GDEXTENSION_VARIANT_TYPE_FLOAT)(&q[i], const_cast<void *>(args[i+1]));
    }
    int64_t mask, size;
    GetVariantToTypeConstructor(GDEXTENSION_VARIANT_TYPE_INT)(&mask, const_cast<void *>(args[4]));
    if (!call(const_cast<void *>(args[0]), "size", nullptr, 0, &size) ||
        size < 32 || size % 4 || size > 4000000) return;

    // Keep the eight lowest optimistic scores and the first omitted bound.
    constexpr int limit = 8;
    Candidate best[limit+1];
    int n = 0;
    Storage data;
    GetVariantToTypeConstructor(packed)(&data, const_cast<void *>(args[0]));
    const double *p = PackedFloat64ArrayOperatorIndexConst(&data, 0);
    for (int i = 0; i < size; i += 4) {
        if (!(p[i+2] >= 0 && p[i+2] < 64) || !(uint64_t(mask) & (uint64_t(1) << int(p[i+2])))) continue;
        double dx = p[i]-q[0], dz = p[i+1]-q[1];
        double dist2 = dx*dx + dz*dz;
        if (dist2 > q[2]*q[2]) continue;
        double score = std::sqrt(dist2)-p[i+3];
        if (n > limit && score >= best[limit].score) continue;
        int j = std::min(n, limit);
        while (j && best[j-1].score > score) {
            best[j] = best[j-1];
            --j;
        }
        best[j] = {score, i/4};
        if (n <= limit) ++n;
    }
    // Return only [count, omitted bound, index, score, ...], never the snapshot.
    VariantGetPtrDestructor(packed)(&data);
    Storage buffer;
    VariantConstruct(packed, &buffer, nullptr, 0, err);
    if (err->error != GDEXTENSION_CALL_OK) return;
    int64_t length = 2 + 2*std::min(n, limit);
    Value length_arg(GDEXTENSION_VARIANT_TYPE_INT, &length);
    const void *resize_args[] = {&length_arg};
    int64_t status;
    if (!call(&buffer, "resize", resize_args, 1, &status) || status != 0) {
        VariantDestroy(&buffer);
        err->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
        return;
    }
    GetVariantToTypeConstructor(packed)(&data, &buffer);
    VariantDestroy(&buffer);
    double *result = PackedFloat64ArrayOperatorIndex(&data, 0);
    result[0] = std::min(n, limit);
    result[1] = n > limit ? best[limit].score : 1e30;
    for (int i = 0; i < result[0]; ++i) {
        result[2*i+2] = best[i].index;
        result[2*i+3] = best[i].score;
    }
    VariantDestroy(out);
    GetVariantFromTypeConstructor(packed)(out, &data);
    VariantGetPtrDestructor(packed)(&data);
    err->error = GDEXTENSION_CALL_OK;
}

#include "motion.h"
#include "smooth.h"
#include "tick.h"
#include "grid.h"
#include "crowd.h"
#include "run.h"

void expose(void *token, const char *name, GDExtensionCallableCustomCall callback) {
    Name engine("Engine"), key(name);
    auto obj = GlobalGetSingleton(&engine);
    Value self(GDEXTENSION_VARIANT_TYPE_OBJECT, &obj), label(name_type, &key);
    GDExtensionCallableCustomInfo2 info{};
    info.token = token;
    info.call_func = callback;
    Storage cb;
    CallableCustomCreate2(&cb, &info);
    Value method(GDEXTENSION_VARIANT_TYPE_CALLABLE, &cb);
    const void *args[] = {&label, &method};
    call(&self, "set_meta", args, 2);
    VariantGetPtrDestructor(GDEXTENSION_VARIANT_TYPE_CALLABLE)(&cb);
}

void install(void *token, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    expose(token, "stahlfront_search_v1", shortlist);
    expose(token, "stahlfront_motion_v1", motion);
    expose(token, "stahlfront_group_v3", group_motion);
    expose(token, "stahlfront_smooth_v1", smooth);
    if (tick_setup()) {
        expose(token, "stahlfront_tick_begin_v1", tick_begin);
        expose(token, "stahlfront_tick_v4", tick_unit);
        expose(token, "stahlfront_index_v1", unit_index);
        expose(token, "stahlfront_near_v1", units_near);
        expose(token, "stahlfront_buckets_v1", fill_buckets);
        if (crowd_setup()) {
            expose(token, "stahlfront_crowd_v1", crowd);
            expose(token, "stahlfront_crowd_step_v1", crowd_step);
            if (run_setup()) expose(token, "stahlfront_run_v4", run_all);
        }
    }
}
}

extern "C" __declspec(dllexport) GDExtensionBool stahlfront_search_init(
    GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr library, GDExtensionInitialization *init) {
#define LOAD(name, key) if (!(name = reinterpret_cast<decltype(name)>(get(key)))) return false
    LOAD(VariantCall, "variant_call");
    LOAD(VariantConstruct, "variant_construct");
    LOAD(VariantDestroy, "variant_destroy");
    LOAD(VariantGetType, "variant_get_type");
    LOAD(GetVariantFromTypeConstructor, "get_variant_from_type_constructor");
    LOAD(GetVariantToTypeConstructor, "get_variant_to_type_constructor");
    LOAD(VariantGetPtrDestructor, "variant_get_ptr_destructor");
    LOAD(CallableCustomCreate2, "callable_custom_create2");
    LOAD(GlobalGetSingleton, "global_get_singleton");
    LOAD(StringNameNewWithLatin1Chars, "string_name_new_with_latin1_chars");
    LOAD(PackedFloat64ArrayOperatorIndex, "packed_float64_array_operator_index");
    LOAD(PackedFloat64ArrayOperatorIndexConst, "packed_float64_array_operator_index_const");
    LOAD(PackedFloat32ArrayOperatorIndexConst, "packed_float32_array_operator_index_const");
    LOAD(PackedByteArrayOperatorIndexConst, "packed_byte_array_operator_index_const");
    LOAD(PackedVector2ArrayOperatorIndexConst, "packed_vector2_array_operator_index_const");
    LOAD(VariantGetNamed, "variant_get_named");
    LOAD(VariantSetNamed, "variant_set_named");
    LOAD(VariantGetObjectInstanceId, "variant_get_object_instance_id");
    LOAD(ObjectGetInstanceFromId, "object_get_instance_from_id");
    LOAD(ObjectMethodBindPtrcall, "object_method_bind_ptrcall");
    LOAD(ClassdbGetMethodBind, "classdb_get_method_bind");
    LOAD(VariantGetPtrUtilityFunction, "variant_get_ptr_utility_function");
    LOAD(VariantGetPtrConstructor, "variant_get_ptr_constructor");
    LOAD(VariantGetPtrBuiltinMethod, "variant_get_ptr_builtin_method");
    LOAD(GetVariantGetInternalPtrFunc, "variant_get_ptr_internal_getter");
    LOAD(ArrayOperatorIndexConst, "array_operator_index_const");
    LOAD(DictionaryOperatorIndex, "dictionary_operator_index");
    LOAD(StringToUtf32Chars, "string_to_utf32_chars");
#undef LOAD
    init->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    init->userdata = library;
    init->initialize = install;
    init->deinitialize = [](void *, GDExtensionInitializationLevel level) {
        if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
        S.traits.clear();
        G.drives.clear();
    };
    return true;
}
