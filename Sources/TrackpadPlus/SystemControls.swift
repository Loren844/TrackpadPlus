import AppKit
import AudioToolbox
import CoreAudio

/// Volume et sourdine de la sortie audio par défaut (CoreAudio).
enum Volume {
    private static func address(_ selector: AudioObjectPropertySelector,
                                _ scope: AudioObjectPropertyScope = kAudioDevicePropertyScopeOutput) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static var device: AudioDeviceID? {
        var a = address(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal)
        var id = AudioDeviceID(0), size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &size, &id)
        return status == noErr && id != kAudioObjectUnknown ? id : nil
    }

    private static func read<T: BitwiseCopyable>(_ selector: AudioObjectPropertySelector, _ initial: T) -> T? {
        guard let device else { return nil }
        var a = address(selector), value = initial, size = UInt32(MemoryLayout<T>.size)
        guard AudioObjectHasProperty(device, &a) else { return nil }
        return AudioObjectGetPropertyData(device, &a, 0, nil, &size, &value) == noErr ? value : nil
    }

    @discardableResult
    private static func write<T: BitwiseCopyable>(_ selector: AudioObjectPropertySelector, _ newValue: T) -> Bool {
        guard let device else { return false }
        var a = address(selector), value = newValue, settable = DarwinBoolean(false)
        guard AudioObjectIsPropertySettable(device, &a, &settable) == noErr, settable.boolValue else { return false }
        return AudioObjectSetPropertyData(device, &a, 0, nil, UInt32(MemoryLayout<T>.size), &value) == noErr
    }

    /// nil si la sortie ne se règle pas par logiciel (certains écrans HDMI).
    static var level: Float? { read(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, Float(0)) }

    @discardableResult
    static func set(_ level: Float) -> Bool {
        write(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, min(max(level, 0), 1))
    }

    static var isMuted: Bool { read(kAudioDevicePropertyMute, UInt32(0)) == 1 }

    @discardableResult
    static func setMuted(_ muted: Bool) -> Bool { write(kAudioDevicePropertyMute, UInt32(muted ? 1 : 0)) }
}

/// Luminosité de l'écran intégré (framework privé DisplayServices).
enum Brightness {
    private typealias Getter = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Setter = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private static let library = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)
    private static let getter: Getter? = symbol("DisplayServicesGetBrightness")
    private static let setter: Setter? = symbol("DisplayServicesSetBrightness")

    private static func symbol<T>(_ name: String) -> T? {
        guard let library, let pointer = dlsym(library, name) else { return nil }
        return unsafeBitCast(pointer, to: T.self)
    }

    private static var display: CGDirectDisplayID {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16), count: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &count)
        return ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }

    static var level: Float? {
        var value: Float = 0
        guard let getter, getter(display, &value) == 0 else { return nil }
        return value
    }

    @discardableResult
    static func set(_ level: Float) -> Bool {
        guard let setter else { return false }
        return setter(display, min(max(level, 0), 1)) == 0
    }
}

enum Media {
    /// Simule la touche lecture/pause du clavier. Demande l'autorisation Accessibilité.
    static func playPause() {
        let playKey = 16 // NX_KEYTYPE_PLAY
        for down in [true, false] {
            let state = down ? 0xA : 0xB
            NSEvent.otherEvent(with: .systemDefined, location: .zero,
                               modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)),
                               timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
                               data1: (playKey << 16) | (state << 8), data2: -1)?
                .cgEvent?.post(tap: .cghidEventTap)
        }
    }
}
