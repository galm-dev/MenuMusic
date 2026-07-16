import CoreAudio
import Foundation

actor SystemAudioService {
    func snapshot() -> SystemAudioSnapshot {
        guard let device = defaultOutputDevice() else { return .unavailable }
        let volumeAddresses = addresses(
            for: kAudioDevicePropertyVolumeScalar,
            on: device,
            requireSettable: false
        )
        let volumeValues = volumeAddresses.compactMap { readFloat($0, from: device) }
        let muteAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )

        let canRead = !volumeValues.isEmpty
        let canSet = !addresses(
            for: kAudioDevicePropertyVolumeScalar,
            on: device,
            requireSettable: true
        ).isEmpty
        let canMute = isSettable(muteAddress, on: device)

        return SystemAudioSnapshot(
            deviceName: deviceName(device) ?? "Mac output",
            volume: volumeValues.isEmpty ? 0 : volumeValues.reduce(0, +) / Double(volumeValues.count),
            isMuted: (readUInt32(muteAddress, from: device) ?? 0) != 0,
            canReadVolume: canRead,
            canSetVolume: canSet,
            canMute: canMute
        )
    }

    func setVolume(_ value: Double) throws {
        guard let device = defaultOutputDevice() else { throw SystemAudioError.outputUnavailable }
        let writableAddresses = addresses(
            for: kAudioDevicePropertyVolumeScalar,
            on: device,
            requireSettable: true
        )
        guard !writableAddresses.isEmpty else { throw SystemAudioError.notWritable }

        for originalAddress in writableAddresses {
            var address = originalAddress
            var scalar = Float32(min(max(value, 0), 1))
            let status = AudioObjectSetPropertyData(
                device, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &scalar
            )
            if status != noErr { throw SystemAudioError.notWritable }
        }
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

    private func addresses(
        for selector: AudioObjectPropertySelector,
        on device: AudioDeviceID,
        requireSettable: Bool
    ) -> [AudioObjectPropertyAddress] {
        let main = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if hasProperty(main, on: device), !requireSettable || isSettable(main, on: device) {
            return [main]
        }

        return outputChannelElements(on: device).compactMap { element in
            let address = AudioObjectPropertyAddress(
                mSelector: selector,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            guard hasProperty(address, on: device), !requireSettable || isSettable(address, on: device) else {
                return nil
            }
            return address
        }
    }

    private func outputChannelElements(on device: AudioDeviceID) -> [AudioObjectPropertyElement] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var size = UInt32(0)
        guard AudioObjectGetPropertyDataSize(device, &address, 0, nil, &size) == noErr, size > 0 else {
            return []
        }

        let storage = UnsafeMutableRawPointer.allocate(
            byteCount: Int(size),
            alignment: MemoryLayout<AudioBufferList>.alignment
        )
        defer { storage.deallocate() }
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, storage) == noErr else {
            return []
        }

        let list = storage.assumingMemoryBound(to: AudioBufferList.self)
        let channelCount = UnsafeMutableAudioBufferListPointer(list).reduce(0) {
            $0 + Int($1.mNumberChannels)
        }
        guard channelCount > 0 else { return [] }
        return (1...channelCount).map(AudioObjectPropertyElement.init)
    }

    private func hasProperty(_ original: AudioObjectPropertyAddress, on device: AudioDeviceID) -> Bool {
        var address = original
        return AudioObjectHasProperty(device, &address)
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
