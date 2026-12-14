// Déclarations du framework privé MultitouchSupport (non documenté par Apple).
#pragma once
#include <CoreFoundation/CoreFoundation.h>
#include <stdint.h>

typedef struct { float x, y; } TPPoint;

typedef struct {
    int32_t frame;
    double timestamp;
    int32_t identifier;
    int32_t state;          // 4 = le doigt se pose, 5 = en contact
    int32_t fingerID;
    int32_t handID;
    TPPoint position;       // normalisée 0...1, origine en bas à gauche
    TPPoint velocity;
    float size;
    int32_t pressure;
    float angle;
    float majorAxis;
    float minorAxis;
    TPPoint absolutePosition;
    TPPoint absoluteVelocity;
    int32_t reserved[2];
    float density;
} TPTouch;

_Static_assert(sizeof(TPTouch) == 96, "disposition de TPTouch inattendue");

typedef void *TPDeviceRef;
typedef int (*TPContactCallback)(TPDeviceRef device, const TPTouch *touches, int count,
                                 double timestamp, int frame);

/// Faux si le framework ou une de ses fonctions est introuvable.
bool TPLoad(void);
CFArrayRef TPCopyDevices(void) CF_RETURNS_RETAINED;
/// Dimensions de la surface, en centièmes de millimètre.
bool TPGetSurface(TPDeviceRef device, int *width, int *height);
void TPStart(TPDeviceRef device, TPContactCallback callback);
void TPStop(TPDeviceRef device, TPContactCallback callback);
