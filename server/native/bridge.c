//go:build pawmate_native

// Godot owns every Variant. Copy bounded UTF-8 commands across cgo and
// never call the engine API from QUIC network goroutines.
#include "gdextension_interface.h"
#include <stdlib.h>
#include <stdint.h>

extern char *exchange(char *command);
extern void shutdownLinks(void);
static GDExtensionInterfaceGetProcAddress api;
static GDExtensionClassLibraryPtr library;
#define API(type, key) ((GDExtensionInterface##type)api(key))
static uintptr_t name, parent, method, empty;
static GDExtensionInterfaceStringToUtf8Chars to_utf8;
static GDExtensionInterfaceStringNewWithUtf8Chars from_utf8;
static GDExtensionInterfaceVariantGetType variant_type;
static GDExtensionTypeFromVariantConstructorFunc read_string;
static GDExtensionVariantFromTypeConstructorFunc write_string;
static GDExtensionPtrDestructor release_string;

static void call(void *data, GDExtensionClassInstancePtr instance,
                 const GDExtensionConstVariantPtr *args, GDExtensionInt count,
                 GDExtensionVariantPtr result, GDExtensionCallError *error) {
    uintptr_t value = 0;
    char *reply = NULL;
    if (count == 1 && variant_type(args[0]) == GDEXTENSION_VARIANT_TYPE_STRING) {
        read_string(&value, (void *)args[0]);
        char buf[4096];
        int64_t size = to_utf8(&value, NULL, 0);
        if (size > 0 && size < sizeof(buf)) {
            to_utf8(&value, buf, size);
            buf[size] = 0;
            reply = exchange(buf);
        }
        release_string(&value);
    }
    from_utf8(&value, reply ? reply : "");
    write_string(result, &value);
    release_string(&value);
    free(reply);
    error->error = GDEXTENSION_CALL_OK;
}

static void init(void *data, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    GDExtensionInterfaceStringNameNewWithLatin1Chars sn =
        API(StringNameNewWithLatin1Chars, "string_name_new_with_latin1_chars");
    sn(&name, "PawmateQUIC", 0);
    sn(&parent, "Object", 0);
    sn(&method, "exchange", 0);
    sn(&empty, "", 0);
    to_utf8 = API(StringToUtf8Chars, "string_to_utf8_chars");
    from_utf8 = API(StringNewWithUtf8Chars, "string_new_with_utf8_chars");
    variant_type = API(VariantGetType, "variant_get_type");
    read_string = API(GetVariantToTypeConstructor, "get_variant_to_type_constructor")(GDEXTENSION_VARIANT_TYPE_STRING);
    write_string = API(GetVariantFromTypeConstructor, "get_variant_from_type_constructor")(GDEXTENSION_VARIANT_TYPE_STRING);
    release_string = API(VariantGetPtrDestructor, "variant_get_ptr_destructor")(GDEXTENSION_VARIANT_TYPE_STRING);
    GDExtensionClassCreationInfo6 info = {.is_abstract = 1, .is_exposed = 1};
    API(ClassdbRegisterExtensionClass6, "classdb_register_extension_class6")(library, &name, &parent, &info);
    uintptr_t hint = 0;
    GDExtensionPropertyInfo ret = {.hint_string = &hint,.type = GDEXTENSION_VARIANT_TYPE_STRING, .name = &empty, .class_name = &empty, .usage = 6};
    GDExtensionClassMethodInfo fn = {
        .name = &method, .call_func = call,
        .method_flags = GDEXTENSION_METHOD_FLAG_STATIC | GDEXTENSION_METHOD_FLAG_VARARG | GDEXTENSION_METHOD_FLAG_NORMAL,
        .has_return_value = 1, .return_value_info = &ret
    };
    API(ClassdbRegisterExtensionClassMethod, "classdb_register_extension_class_method")(library, &name, &fn);
}

static void finish(void *data, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    shutdownLinks();
    API(ClassdbUnregisterExtensionClass, "classdb_unregister_extension_class")(library, &name);
    GDExtensionPtrDestructor release = API(VariantGetPtrDestructor, "variant_get_ptr_destructor")(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
    release(&name);
    release(&parent);
    release(&method);
    release(&empty);
}

__attribute__((visibility("default")))
GDExtensionBool pawmate_init(GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr lib,
                             GDExtensionInitialization *out) {
    api = get;
    library = lib;
    out->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    out->initialize = init;
    out->deinitialize = finish;
    return 1;
}
