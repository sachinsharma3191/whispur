import CoreAudio
import XCTest
@testable import Whispur

/// Ducking against fake output devices; the Mac's volume is never touched.
@MainActor
final class SystemAudioMuterTests: XCTestCase {
    private final class FakeDevices {
        var current: AudioDeviceID = 1
        var connected: Set<AudioDeviceID> = [1]
        var volumes: [AudioDeviceID: Float32] = [1: 0.8]
        var failsWrites = false

        var hardware: SystemAudioMuter.Hardware {
            SystemAudioMuter.Hardware(
                defaultOutputDevice: { self.current },
                settableVolumes: { [.init(element: 0, previousVolume: self.volumes[$0] ?? 0)] },
                setVolume: { device, _, volume in
                    guard self.connected.contains(device), !self.failsWrites else { return false }
                    self.volumes[device] = volume
                    return true
                },
                isConnected: { self.connected.contains($0) }
            )
        }
    }

    func testDuckingStillWorksAfterTheDuckedDeviceIsDisconnected() {
        let devices = FakeDevices()
        let muter = SystemAudioMuter(hardware: devices.hardware)
        muter.mute(reductionPercent: 100)
        XCTAssertEqual(devices.volumes[1], 0)

        // Headphones go away mid-recording; the speakers take over.
        devices.connected = [2]
        devices.current = 2
        devices.volumes[2] = 0.5
        muter.restore()
        XCTAssertFalse(muter.isActive)

        muter.mute(reductionPercent: 100)
        XCTAssertEqual(devices.volumes[2], 0)
        muter.restore()
        XCTAssertEqual(devices.volumes[2], 0.5)
    }

    func testAFailedRestoreOnAConnectedDeviceIsRetried() {
        let devices = FakeDevices()
        let muter = SystemAudioMuter(hardware: devices.hardware)
        muter.mute(reductionPercent: 100)

        devices.failsWrites = true
        muter.restore()
        XCTAssertTrue(muter.isActive)

        devices.failsWrites = false
        muter.restore()
        XCTAssertFalse(muter.isActive)
        XCTAssertEqual(devices.volumes[1], 0.8)
    }

    func testADeviceThatDoesNotExistIsNotConnected() {
        // Read-only CoreAudio query.
        XCTAssertFalse(SystemAudioMuter.Hardware.system.isConnected(AudioDeviceID(0x00FF_FFFF)))
    }
}
