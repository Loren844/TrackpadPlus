#include "CMultitouch.h"
#include <dlfcn.h>

static CFArrayRef (*createList)(void);
static int (*getSurface)(TPDeviceRef, int *, int *);
static void (*registerCallback)(TPDeviceRef, TPContactCallback);
static void (*unregisterCallback)(TPDeviceRef, TPContactCallback);
static int (*start)(TPDeviceRef, int);
static int (*stop)(TPDeviceRef);

bool TPLoad(void) {
    static bool loaded = false;
    if (loaded) return true;
    void *h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY);
    if (!h) return false;
    createList = dlsym(h, "MTDeviceCreateList");
    getSurface = dlsym(h, "MTDeviceGetSensorSurfaceDimensions");
    registerCallback = dlsym(h, "MTRegisterContactFrameCallback");
    unregisterCallback = dlsym(h, "MTUnregisterContactFrameCallback");
    start = dlsym(h, "MTDeviceStart");
    stop = dlsym(h, "MTDeviceStop");
    loaded = createList && getSurface && registerCallback && unregisterCallback && start && stop;
    return loaded;
}

CFArrayRef TPCopyDevices(void) { return createList(); }

bool TPGetSurface(TPDeviceRef d, int *w, int *h) { return getSurface(d, w, h) == 0; }

void TPStart(TPDeviceRef d, TPContactCallback cb) {
    registerCallback(d, cb);
    start(d, 0);
}

void TPStop(TPDeviceRef d, TPContactCallback cb) {
    unregisterCallback(d, cb);
    stop(d);
}
