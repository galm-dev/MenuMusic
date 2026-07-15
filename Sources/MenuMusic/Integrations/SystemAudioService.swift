import CoreAudio
import Foundation

actor SystemAudioService {
    func snapshot() -> SystemAudioSnapshot {
        guard let device = defaultOutputDevice() else { return .unavailable }
        let volumeAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        let muteAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )

        var readableVolumeAddress = volumeAddress
        let canRead = AudioObjectHasProperty(device, &readableVolumeAddress)
        let canSet = isSettable(volumeAddress, on: device)
        let canMute = isSettable(muteAddress, on: device)

        return SystemAudioSnapshot(
            deviceName: deviceName(device) ?? "Mac output",
            volume: readFloat(volumeAddress, from: device) ?? 0,
            isMuted: (readUInt32(muteAddress, from: device) ?? 0) != 0,
            canReadVolume: canRead,
            canSetVolume: canSet,
            canMute: canMute
        )
    }

    func setVolume(_ value: Double) throws {
        guard let device = defaultOutputDevice() else { throw SystemAudioError.outputUnavailable }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var scalar = Float32(min(max(value, 0), 1))
        let status = AudioObjectSetPropertyData(
            device, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &scalar
        )
        if status != noErr { throw SystemAudioError.notWritable }
    }

    func setMuted(_ muted: Bool) throws {
        guard let device = defaultOutputDevice() else { throw SystemAudioError.outputUnavailable }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var value: UInt32 = muted ? 1 : 0
        let status = AudioObjectSetPropertyData(
            device, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value
        )
        if status != noErr { throw SystemAudioError.notWritable }
    }

    private func defaultOutputDevice() -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device
        )
        return status == noErr && device != kAudioObjectUnknown ? device : nil
    }

    private func deviceName(_ device: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var value: CFString = "" as CFString
        var size = UInt32(MemoryLayout<CFString>.size)
        let status = withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(device, &address, 0, nil, &size, $0)
        }
        return status == noErr ? value as String : nil
    }

    private func readFloat(_ original: AudioObjectPropertyAddress, from device: AudioDeviceID) -> Double? {
        var address = original
        var value = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value)
        return status == noErr ? Double(value) : nil
    }

    private func readUInt32(_ original: AudioObjectPropertyAddress, from device: AudioDeviceID) -> UInt32? {
        var address = original
        var value = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value)
        return status == noErr ? value : nil
    }

    private func isSettable(_ original: AudioObjectPropertyAddress, on device: AudioDeviceID) -> Bool {
        var address = original
        var settable = DarwinBoolean(false)
        return AudioObjectIsPropertySettable(device, &address, &settable) == noErr && settable.boolValue
    }

}

enum SystemAudioError: LocalizedError, Sendable {
    case notWritable
    case outputUnavailable

    var errorDescription: String? {
        switch self {
        case .notWritable: "Volume is controlled by this device."
        case .outputUnavailable: "No Mac audio output is available."
        }
    }
}
