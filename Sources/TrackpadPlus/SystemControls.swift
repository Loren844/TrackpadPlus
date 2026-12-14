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

    private static func read<T: BitwiseCopyable>(_ selector: AudioObjectPropertySelector, _ initial: T,
                                _ scope: AudioObjectPropertyScope = kAudioDevicePropertyScopeOutput) -> T? {
        guard let device else { return nil }
        var a = address(selector, scope), value = initial, size = UInt32(MemoryLayout<T>.size)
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

    static var isBluetooth: Bool {
        let transport = read(kAudioDevicePropertyTransportType, UInt32(0), kAudioObjectPropertyScopeGlobal)
        return transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE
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
    /// Depuis macOS 15.4, seuls les programmes d'Apple peuvent lire l'état de lecture :
    /// on passe donc par osascript.
    private static let query = """
    ObjC.import('Foundation');
    $.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/MediaRemote.framework/').load;
    const path = $.NSClassFromString('MRNowPlayingRequest').localNowPlayingPlayerPath;
    let id = null;
    if (!path.isNil() && !path.client.isNil()) id = ObjC.unwrap(path.client.bundleIdentifier);
    id ? 'player' : 'none';
    """

    /// Indique si une app a un média en cours ou en pause. nil si macOS ne répond pas.
    static func hasPlayer() -> Bool? {
        let process = Process(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-l", "JavaScript", "-e", query]
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        DispatchQueue.global().asyncAfter(deadline: .now() + 2) { if process.isRunning { process.terminate() } }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        switch String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) {
        case "player": return true
        case "none": return false
        default: return nil
        }
    }

    /// Lecture/pause, sauf si rien n'est en cours : macOS ouvrirait alors Musique.
    /// `completion` reçoit faux si rien n'a été envoyé.
    static func playPauseIfPossible(completion: @escaping (Bool) -> Void) {
        DispatchQueue.global(qos: .userInteractive).async {
            let send = hasPlayer() ?? true
            DispatchQueue.main.async {
                if send { playPause() }
                completion(send)
            }
        }
    }

    /// Simule la touche lecture/pause du clavier. Demande l'autorisation Accessibilité.
    private static func playPause() {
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
