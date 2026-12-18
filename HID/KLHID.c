#include "KLHID.h"

#include <IOKit/IOKitLib.h>
#include <IOKit/hid/IOHIDLib.h>
#include <IOKit/hidsystem/IOHIDEventSystemClient.h>
#include <IOKit/hidsystem/IOHIDLib.h>          // IOHIDCheckAccess, IOHIDRequestAccess
#include <IOKit/hidsystem/IOHIDServiceClient.h>

#define KL_KEY_MAP CFSTR("UserKeyMapping")
#define KL_SRC CFSTR("HIDKeyboardModifierMappingSrc")
#define KL_DST CFSTR("HIDKeyboardModifierMappingDst")

// Le filtre clavier de macOS (IOHIDKeyboardFilter, IOHIDFamily) ne traduit F1-F12 que si le pilote du
// clavier fournit cette table. Elle manque quand macOS ne connaît pas le modèle.
#define KL_FN_MAP CFSTR("FnFunctionUsageMap")

// MARK: - Liste des claviers

static IOHIDEventSystemClientRef gClient = NULL;
static CFArrayRef gServices = NULL;

static void refreshServices(void) {
    if (gServices) { CFRelease(gServices); gServices = NULL; }
    if (gClient) { CFRelease(gClient); gClient = NULL; }
    gClient = IOHIDEventSystemClientCreateSimpleClient(kCFAllocatorDefault);
    if (gClient) gServices = IOHIDEventSystemClientCopyServices(gClient);
}

static uint64_t serviceID(IOHIDServiceClientRef service) {
    uint64_t value = 0;
    CFTypeRef n = IOHIDServiceClientGetRegistryID(service);
    if (n && CFGetTypeID(n) == CFNumberGetTypeID()) CFNumberGetValue((CFNumberRef)n, kCFNumberSInt64Type, &value);
    return value;
}

static void copyProperty(CFMutableDictionaryRef out, CFStringRef outKey, IOHIDServiceClientRef service,
                         CFStringRef key, CFTypeID type) {
    CFTypeRef v = IOHIDServiceClientCopyProperty(service, key);
    if (!v) return;
    if (CFGetTypeID(v) == type) CFDictionarySetValue(out, outKey, v);
    CFRelease(v);
}

static void setBool(CFMutableDictionaryRef out, CFStringRef key, bool value) {
    CFDictionarySetValue(out, key, value ? kCFBooleanTrue : kCFBooleanFalse);
}

CFArrayRef KLCopyKeyboards(void) {
    CFMutableArrayRef list = CFArrayCreateMutable(kCFAllocatorDefault, 0, &kCFTypeArrayCallBacks);
    refreshServices();
    if (!gServices) return list;
    for (CFIndex i = 0; i < CFArrayGetCount(gServices); i++) {
        IOHIDServiceClientRef service = (IOHIDServiceClientRef)CFArrayGetValueAtIndex(gServices, i);
        if (!IOHIDServiceClientConformsTo(service, 0x01, 0x06)) continue;   // Generic Desktop / Keyboard

        CFMutableDictionaryRef d = CFDictionaryCreateMutable(kCFAllocatorDefault, 0, &kCFTypeDictionaryKeyCallBacks,
                                                             &kCFTypeDictionaryValueCallBacks);
        uint64_t rid = serviceID(service);
        CFNumberRef idNumber = CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt64Type, &rid);
        CFDictionarySetValue(d, CFSTR("id"), idNumber);
        CFRelease(idNumber);
        copyProperty(d, CFSTR("vendor"), service, CFSTR("VendorID"), CFNumberGetTypeID());
        copyProperty(d, CFSTR("product"), service, CFSTR("ProductID"), CFNumberGetTypeID());
        copyProperty(d, CFSTR("name"), service, CFSTR("Product"), CFStringGetTypeID());
        copyProperty(d, CFSTR("transport"), service, CFSTR("Transport"), CFStringGetTypeID());

        CFTypeRef builtIn = IOHIDServiceClientCopyProperty(service, CFSTR("Built-In"));
        setBool(d, CFSTR("builtIn"), builtIn && CFEqual(builtIn, kCFBooleanTrue));
        if (builtIn) CFRelease(builtIn);

        // Deux lectures : par le service d'événements, puis directement dans le registre IOKit.
        bool hasMap = false;
        CFTypeRef map = IOHIDServiceClientCopyProperty(service, KL_FN_MAP);
        io_registry_entry_t entry = rid ? IOServiceGetMatchingService(MACH_PORT_NULL, IORegistryEntryIDMatching(rid)) : 0;
        if (entry) {
            if (!map) map = IORegistryEntryCreateCFProperty(entry, KL_FN_MAP, kCFAllocatorDefault, 0);
            CFStringRef class = IOObjectCopyClass(entry);
            if (class) { CFDictionarySetValue(d, CFSTR("driver"), class); CFRelease(class); }
            IOObjectRelease(entry);
        }
        if (map) {
            hasMap = CFGetTypeID(map) == CFStringGetTypeID() && CFStringGetLength((CFStringRef)map) > 0;
            CFRelease(map);
        }
        setBool(d, CFSTR("fnMap"), hasMap);

        CFArrayAppendValue(list, d);
        CFRelease(d);
    }
    return list;
}

// MARK: - Table de touches

static uint64_t pairValue(CFDictionaryRef pair, CFStringRef key) {
    uint64_t value = 0;
    CFTypeRef n = CFDictionaryGetValue(pair, key);
    if (n && CFGetTypeID(n) == CFNumberGetTypeID()) CFNumberGetValue((CFNumberRef)n, kCFNumberSInt64Type, &value);
    return value;
}

static bool contains(const uint64_t *list, int count, uint64_t value) {
    for (int i = 0; i < count; i++) if (list[i] == value) return true;
    return false;
}

static void appendPair(CFMutableArrayRef array, uint64_t src, uint64_t dst) {
    CFNumberRef numbers[2] = {
        CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt64Type, &src),
        CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt64Type, &dst),
    };
    CFStringRef keys[2] = { KL_SRC, KL_DST };
    CFDictionaryRef pair = CFDictionaryCreate(kCFAllocatorDefault, (const void **)keys, (const void **)numbers, 2,
                                              &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    CFArrayAppendValue(array, pair);
    CFRelease(pair);
    CFRelease(numbers[0]);
    CFRelease(numbers[1]);
}

int KLSetMapping(uint64_t target, const uint64_t *pairs, int count, const uint64_t *managed, int managedCount) {
    if (!gServices) refreshServices();
    if (!gServices) return KLMappingFailed;
    for (CFIndex i = 0; i < CFArrayGetCount(gServices); i++) {
        IOHIDServiceClientRef service = (IOHIDServiceClientRef)CFArrayGetValueAtIndex(gServices, i);
        if (serviceID(service) != target) continue;

        CFMutableArrayRef map = CFArrayCreateMutable(kCFAllocatorDefault, 0, &kCFTypeArrayCallBacks);
        CFTypeRef existing = IOHIDServiceClientCopyProperty(service, KL_KEY_MAP);
        if (existing && CFGetTypeID(existing) == CFArrayGetTypeID()) {
            for (CFIndex k = 0; k < CFArrayGetCount((CFArrayRef)existing); k++) {
                CFTypeRef pair = CFArrayGetValueAtIndex((CFArrayRef)existing, k);
                if (CFGetTypeID(pair) != CFDictionaryGetTypeID()) continue;
                if (!contains(managed, managedCount, pairValue((CFDictionaryRef)pair, KL_SRC))) CFArrayAppendValue(map, pair);
            }
        }
        if (existing) CFRelease(existing);
        for (int k = 0; k < count; k++) appendPair(map, pairs[2 * k], pairs[2 * k + 1]);

        int result = KLMappingFailed;
        if (IOHIDServiceClientSetProperty(service, KL_KEY_MAP, map)) {
            result = KLMappingUnverified;
            CFTypeRef back = IOHIDServiceClientCopyProperty(service, KL_KEY_MAP);
            if (back && CFGetTypeID(back) == CFArrayGetTypeID()) {
                int found = 0;
                for (CFIndex k = 0; k < CFArrayGetCount((CFArrayRef)back); k++) {
                    CFTypeRef pair = CFArrayGetValueAtIndex((CFArrayRef)back, k);
                    if (CFGetTypeID(pair) != CFDictionaryGetTypeID()) continue;
                    uint64_t src = pairValue((CFDictionaryRef)pair, KL_SRC);
                    uint64_t dst = pairValue((CFDictionaryRef)pair, KL_DST);
                    for (int m = 0; m < count; m++) if (pairs[2 * m] == src && pairs[2 * m + 1] == dst) { found++; break; }
                }
                result = found == count ? KLMappingVerified : KLMappingFailed;
            }
            if (back) CFRelease(back);
        }
        CFRelease(map);
        return result;
    }
    return KLMappingFailed;
}

// MARK: - Branchements

static KLChangeCallback gOnChange = NULL;

static void devicesChanged(void *context, io_iterator_t iterator) {
    (void)context;
    io_object_t object;
    while ((object = IOIteratorNext(iterator))) IOObjectRelease(object);   // vider réarme la notification
    if (gOnChange) gOnChange();
}

void KLWatchDevices(KLChangeCallback callback) {
    static IONotificationPortRef port = NULL;
    static io_iterator_t added = 0, removed = 0;
    if (port) { gOnChange = callback; return; }
    port = IONotificationPortCreate(MACH_PORT_NULL);
    if (!port) return;
    CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port), kCFRunLoopCommonModes);
    // gOnChange est encore vide : les périphériques déjà présents ne déclenchent rien.
    if (IOServiceAddMatchingNotification(port, kIOFirstMatchNotification, IOServiceMatching("IOHIDDevice"),
                                         devicesChanged, NULL, &added) == KERN_SUCCESS) devicesChanged(NULL, added);
    if (IOServiceAddMatchingNotification(port, kIOTerminatedNotification, IOServiceMatching("IOHIDDevice"),
                                         devicesChanged, NULL, &removed) == KERN_SUCCESS) devicesChanged(NULL, removed);
    gOnChange = callback;
}

// MARK: - Touche Fn

static IOHIDManagerRef gFnManager = NULL;
static KLFnCallback gOnFn = NULL;
static uint32_t gFnDown = 0;   // un bit par façon de signaler Fn : le clavier peut en utiliser plusieurs à la fois

// Fn et Globe, selon les modèles : mêmes codes que le pilote Linux hid-apple, plus la touche Globe standard.
static const struct { int page, usage; } kFnUsages[] = {
    { 0x00FF, 0x0003 }, { 0xFF00, 0x0003 }, { 0xFF01, 0x0003 }, { 0x000C, 0x029D },
};
#define KL_FN_COUNT ((int)(sizeof(kFnUsages) / sizeof(kFnUsages[0])))

int KLInputAccess(void) { return (int)IOHIDCheckAccess(kIOHIDRequestTypeListenEvent); }
void KLRequestInputAccess(void) { IOHIDRequestAccess(kIOHIDRequestTypeListenEvent); }

static CFDictionaryRef matchCreate(CFStringRef keyA, int a, CFStringRef keyB, int b) {
    CFNumberRef numbers[2] = {
        CFNumberCreate(kCFAllocatorDefault, kCFNumberIntType, &a), CFNumberCreate(kCFAllocatorDefault, kCFNumberIntType, &b),
    };
    CFStringRef keys[2] = { keyA, keyB };
    CFDictionaryRef d = CFDictionaryCreate(kCFAllocatorDefault, (const void **)keys, (const void **)numbers, 2,
                                           &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    CFRelease(numbers[0]);
    CFRelease(numbers[1]);
    return d;
}

static void fnValue(void *context, IOReturn result, void *sender, IOHIDValueRef value) {
    (void)context; (void)result; (void)sender;
    IOHIDElementRef element = IOHIDValueGetElement(value);
    int page = (int)IOHIDElementGetUsagePage(element), usage = (int)IOHIDElementGetUsage(element);
    uint32_t before = gFnDown;
    for (int i = 0; i < KL_FN_COUNT; i++) {
        if (kFnUsages[i].page != page || kFnUsages[i].usage != usage) continue;
        if (IOHIDValueGetIntegerValue(value)) gFnDown |= 1u << i; else gFnDown &= ~(1u << i);
    }
    if ((before != 0) != (gFnDown != 0) && gOnFn) gOnFn(gFnDown != 0);
}

int KLFnStart(const uint32_t *ids, int deviceCount, KLFnCallback callback) {
    KLFnStop();
    gOnFn = callback;
    gFnManager = IOHIDManagerCreate(kCFAllocatorDefault, kIOHIDOptionsTypeNone);

    CFMutableArrayRef devices = CFArrayCreateMutable(kCFAllocatorDefault, 0, &kCFTypeArrayCallBacks);
    for (int i = 0; i < deviceCount; i++) {
        CFDictionaryRef d = matchCreate(CFSTR(kIOHIDVendorIDKey), (int)ids[2 * i], CFSTR(kIOHIDProductIDKey), (int)ids[2 * i + 1]);
        CFArrayAppendValue(devices, d);
        CFRelease(d);
    }
    IOHIDManagerSetDeviceMatchingMultiple(gFnManager, devices);
    CFRelease(devices);

    // Filtre posé avant l'ouverture : macOS ne transmet à KeyLink aucune autre touche que Fn.
    CFMutableArrayRef elements = CFArrayCreateMutable(kCFAllocatorDefault, 0, &kCFTypeArrayCallBacks);
    for (int i = 0; i < KL_FN_COUNT; i++) {
        CFDictionaryRef d = matchCreate(CFSTR(kIOHIDElementUsagePageKey), kFnUsages[i].page,
                                        CFSTR(kIOHIDElementUsageKey), kFnUsages[i].usage);
        CFArrayAppendValue(elements, d);
        CFRelease(d);
    }
    IOHIDManagerSetInputValueMatchingMultiple(gFnManager, elements);
    CFRelease(elements);

    IOHIDManagerRegisterInputValueCallback(gFnManager, fnValue, NULL);
    IOHIDManagerScheduleWithRunLoop(gFnManager, CFRunLoopGetMain(), kCFRunLoopCommonModes);
    return (int)IOHIDManagerOpen(gFnManager, kIOHIDOptionsTypeNone);
}

void KLFnStop(void) {
    if (gFnManager) {
        IOHIDManagerUnscheduleFromRunLoop(gFnManager, CFRunLoopGetMain(), kCFRunLoopCommonModes);
        IOHIDManagerClose(gFnManager, kIOHIDOptionsTypeNone);
        CFRelease(gFnManager);
        gFnManager = NULL;
    }
    gFnDown = 0;
    gOnFn = NULL;
}
