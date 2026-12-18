import AppKit
import AudioToolbox
import Carbon
import CoreAudio
import CoreWLAN
import IOBluetooth
import IOKit.ps
import Network

// WinDock: system tray (Settings > Widgets > System tray). Small wrappers around the
// macOS 10.15 APIs for sound, network, Bluetooth, battery, keyboard input sources and
// removable volumes. Everything here is public API except the Bluetooth power
// functions, which are looked up with dlsym and simply missing if unavailable.

// MARK: - Sound (CoreAudio)

struct AudioOutputDevice {
    let id: AudioDeviceID
    let name: String
}

enum SystemAudio {
    private static let systemObject = AudioObjectID(kAudioObjectSystemObject)

    static func defaultOutputDevice() -> AudioDeviceID? {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMaster
        )
        let status = AudioObjectGetPropertyData(systemObject, &address, 0, nil, &size, &deviceID)
        guard status == noErr, deviceID != 0 else {
            return nil
        }
        return deviceID
    }

    static func setDefaultOutputDevice(_ deviceID: AudioDeviceID) {
        var newDevice = deviceID
        let size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMaster
        )
        _ = AudioObjectSetPropertyData(systemObject, &address, 0, nil, size, &newDevice)
    }

    /// Main volume of the default output, 0...1. Uses the device's virtual main volume and
    /// falls back to channel 1 for devices without one.
    static func volume() -> Float? {
        guard let device = defaultOutputDevice() else {
            return nil
        }
        for address in volumeAddresses() {
            var mutableAddress = address
            guard AudioObjectHasProperty(device, &mutableAddress) else {
                continue
            }
            var value = Float32(0)
            var size = UInt32(MemoryLayout<Float32>.size)
            if AudioObjectGetPropertyData(device, &mutableAddress, 0, nil, &size, &value) == noErr {
                return Float(value)
            }
        }
        return nil
    }

    static func setVolume(_ volume: Float) {
        guard let device = defaultOutputDevice() else {
            return
        }
        var value = Float32(min(1, max(0, volume)))
        let size = UInt32(MemoryLayout<Float32>.size)
        for address in volumeAddresses() {
            var mutableAddress = address
            guard AudioObjectHasProperty(device, &mutableAddress) else {
                continue
            }
            var settable = DarwinBoolean(false)
            guard AudioObjectIsPropertySettable(device, &mutableAddress, &settable) == noErr,
                  settable.boolValue else {
                continue
            }
            if AudioObjectSetPropertyData(device, &mutableAddress, 0, nil, size, &value) == noErr {
                if address.mElement == 1 {
                    // Channel fallback: set channel 2 too, so stereo stays balanced.
                    var right = AudioObjectPropertyAddress(
                        mSelector: kAudioDevicePropertyVolumeScalar,
                        mScope: kAudioDevicePropertyScopeOutput,
                        mElement: 2
                    )
                    if AudioObjectHasProperty(device, &right) {
                        _ = AudioObjectSetPropertyData(device, &right, 0, nil, size, &value)
                    }
                }
                return
            }
        }
    }

    static func isMuted() -> Bool {
        guard let device = defaultOutputDevice() else {
            return false
        }
        var address = muteAddress()
        guard AudioObjectHasProperty(device, &address) else {
            return false
        }
        var value = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else {
            return false
        }
        return value != 0
    }

    static func setMuted(_ muted: Bool) {
        guard let device = defaultOutputDevice() else {
            return
        }
        var address = muteAddress()
        guard AudioObjectHasProperty(device, &address) else {
            return
        }
        var value = UInt32(muted ? 1 : 0)
        _ = AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value)
    }

    static func outputDevices() -> [AudioOutputDevice] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMaster
        )
        var size = UInt32(0)
        guard AudioObjectGetPropertyDataSize(systemObject, &address, 0, nil, &size) == noErr, size > 0 else {
            return []
        }
        let count = Int(size) / MemoryLayout<AudioDeviceID>.size
        var deviceIDs = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(systemObject, &address, 0, nil, &size, &deviceIDs) == noErr else {
            return []
        }

        var devices: [AudioOutputDevice] = []
        for deviceID in deviceIDs where hasOutputStreams(deviceID) {
            devices.append(AudioOutputDevice(id: deviceID, name: deviceName(deviceID) ?? "Output \(deviceID)"))
        }
        return devices
    }

    private static func hasOutputStreams(_ deviceID: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMaster
        )
        var size = UInt32(0)
        guard AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &size) == noErr else {
            return false
        }
        return size > 0
    }

    private static func deviceName(_ deviceID: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMaster
        )
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &name) == noErr,
              let value = name else {
            return nil
        }
        return value.takeRetainedValue() as String
    }

    private static func volumeAddresses() -> [AudioObjectPropertyAddress] {
        [
            AudioObjectPropertyAddress(
                mSelector: kAudioHardwareServiceDeviceProperty_VirtualMasterVolume,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMaster
            ),
            AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyVolumeScalar,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMaster
            ),
            AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyVolumeScalar,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: 1
            )
        ]
    }

    private static func muteAddress() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMaster
        )
    }
}

// MARK: - Network (Network.framework + CoreWLAN)

enum NetworkKind {
    case wifi
    case ethernet
    case other
    case offline
}

final class SystemNetwork {
    static let shared = SystemNetwork()

    /// Posted on the main queue whenever the connection changes (one tray per display listens).
    static let didChangeNotification = Notification.Name("WinDock.SystemNetwork.didChange")
    private(set) var kind: NetworkKind = .offline
    private let monitor = NWPathMonitor()

    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let kind: NetworkKind
            if path.status != .satisfied {
                kind = .offline
            } else if path.usesInterfaceType(.wifi) {
                kind = .wifi
            } else if path.usesInterfaceType(.wiredEthernet) {
                kind = .ethernet
            } else {
                kind = .other
            }
            DispatchQueue.main.async {
                self?.kind = kind
                NotificationCenter.default.post(name: SystemNetwork.didChangeNotification, object: nil)
            }
        }
        monitor.start(queue: DispatchQueue(label: "WinDock.network"))
    }

    var wifiInterface: CWInterface? {
        CWWiFiClient.shared().interface()
    }

    var isWiFiPoweredOn: Bool {
        wifiInterface?.powerOn() ?? false
    }

    var wifiName: String? {
        wifiInterface?.ssid()
    }

    /// 0...3 bars from the RSSI of the current Wi-Fi network.
    var wifiBars: Int {
        guard let rssi = wifiInterface?.rssiValue(), rssi != 0 else {
            return 0
        }
        if rssi >= -60 { return 3 }
        if rssi >= -70 { return 2 }
        return 1
    }

    func setWiFiPower(_ on: Bool) {
        do {
            try wifiInterface?.setPower(on)
        } catch {
            NSSound.beep()
        }
    }
}

// MARK: - Bluetooth (IOBluetooth)

enum SystemBluetooth {
    private typealias GetPowerFunction = @convention(c) () -> Int32
    private typealias SetPowerFunction = @convention(c) (Int32) -> Void

    private static let getPowerFunction: GetPowerFunction? = {
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "IOBluetoothPreferenceGetControllerPowerState") else {
            return nil
        }
        return unsafeBitCast(symbol, to: GetPowerFunction.self)
    }()

    private static let setPowerFunction: SetPowerFunction? = {
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "IOBluetoothPreferenceSetControllerPowerState") else {
            return nil
        }
        return unsafeBitCast(symbol, to: SetPowerFunction.self)
    }()

    static var isAvailable: Bool {
        IOBluetoothHostController.default()?.addressAsString() != nil
    }

    static var isPoweredOn: Bool {
        guard isAvailable else {
            return false
        }
        guard let getPower = getPowerFunction else {
            return true   // unknown: assume on when a controller exists
        }
        return getPower() != 0
    }

    static var canTogglePower: Bool {
        setPowerFunction != nil && getPowerFunction != nil
    }

    static func setPower(_ on: Bool) {
        setPowerFunction?(on ? 1 : 0)
    }

    static func pairedDevices() -> [IOBluetoothDevice] {
        let devices = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []
        return devices.sorted { ($0.nameOrAddress ?? "") < ($1.nameOrAddress ?? "") }
    }

    static func connectedDeviceCount() -> Int {
        pairedDevices().filter { $0.isConnected() }.count
    }

    /// Connecting can take several seconds, so it runs off the main thread.
    static func toggleConnection(_ device: IOBluetoothDevice) {
        DispatchQueue.global(qos: .userInitiated).async {
            if device.isConnected() {
                _ = device.closeConnection()
            } else {
                _ = device.openConnection()
            }
        }
    }
}

// MARK: - Battery (IOKit power sources)

struct BatteryStatus {
    let percent: Int
    let isCharging: Bool
    let isOnACPower: Bool
}

enum SystemBattery {
    /// nil on Macs without a battery (iMac, Mac mini, Mac Pro).
    static func status() -> BatteryStatus? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() else {
            return nil
        }

        for source in list as NSArray {
            guard let unmanagedDescription = IOPSGetPowerSourceDescription(info, source as CFTypeRef) else {
                continue
            }
            let description = unmanagedDescription.takeUnretainedValue() as NSDictionary
            guard description["Type"] as? String == "InternalBattery" else {
                continue
            }
            let current = description["Current Capacity"] as? Int ?? 0
            let maximum = description["Max Capacity"] as? Int ?? 100
            let percent = maximum > 0 ? Int((Double(current) / Double(maximum) * 100).rounded()) : current
            return BatteryStatus(
                percent: min(100, max(0, percent)),
                isCharging: description["Is Charging"] as? Bool ?? false,
                isOnACPower: description["Power Source State"] as? String == "AC Power"
            )
        }
        return nil
    }
}

// MARK: - Keyboard input sources (Text Input Sources)

struct KeyboardInputSource {
    let source: TISInputSource
    let id: String
    let name: String
    let shortName: String
}

enum SystemInputSources {
    static func current() -> KeyboardInputSource? {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return nil
        }
        return describe(source)
    }

    static func selectable() -> [KeyboardInputSource] {
        let filter = [
            kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource as String,
            kTISPropertyInputSourceIsSelectCapable as String: true
        ] as [String: Any]
        guard let list = TISCreateInputSourceList(filter as CFDictionary, false)?.takeRetainedValue() else {
            return []
        }
        let sources = list as NSArray as! [TISInputSource]
        return sources.compactMap { describe($0) }
    }

    static func select(_ source: KeyboardInputSource) {
        _ = TISSelectInputSource(source.source)
    }

    private static func describe(_ source: TISInputSource) -> KeyboardInputSource? {
        guard let id = property(source, kTISPropertyInputSourceID) as? String else {
            return nil
        }
        let name = property(source, kTISPropertyLocalizedName) as? String ?? id
        let languages = property(source, kTISPropertyInputSourceLanguages) as? [String] ?? []
        let language = languages.first ?? name
        let shortName = String(language.prefix(2)).uppercased()
        return KeyboardInputSource(source: source, id: id, name: name, shortName: shortName)
    }

    private static func property(_ source: TISInputSource, _ key: CFString) -> AnyObject? {
        guard let pointer = TISGetInputSourceProperty(source, key) else {
            return nil
        }
        return Unmanaged<AnyObject>.fromOpaque(pointer).takeUnretainedValue()
    }
}

// MARK: - Removable volumes

struct RemovableVolume {
    let url: URL
    let name: String
}

enum SystemVolumes {
    static func removable() -> [RemovableVolume] {
        let keys: [URLResourceKey] = [.volumeIsEjectableKey, .volumeIsRemovableKey, .volumeLocalizedNameKey, .volumeIsRootFileSystemKey]
        let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: [.skipHiddenVolumes]
        ) ?? []

        return urls.compactMap { url -> RemovableVolume? in
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else {
                return nil
            }
            guard values.volumeIsRootFileSystem != true,
                  values.volumeIsEjectable == true || values.volumeIsRemovable == true else {
                return nil
            }
            return RemovableVolume(url: url, name: values.volumeLocalizedName ?? url.lastPathComponent)
        }
    }

    static func eject(_ volume: RemovableVolume, completion: @escaping (Bool) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            var succeeded = true
            do {
                try NSWorkspace.shared.unmountAndEjectDevice(at: volume.url)
            } catch {
                succeeded = false
            }
            DispatchQueue.main.async {
                completion(succeeded)
            }
        }
    }
}

// MARK: - Preference panes

enum SystemPreferencePane {
    static func open(_ name: String) {
        let url = URL(fileURLWithPath: "/System/Library/PreferencePanes/\(name).prefPane")
        NSWorkspace.shared.open(url)
    }
}
