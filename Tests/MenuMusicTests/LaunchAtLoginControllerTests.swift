import Testing
@testable import MenuMusic

@MainActor
private final class FakeLaunchAtLoginService: LaunchAtLoginServicing {
    var status: LaunchAtLoginStatus = .disabled
    var requestedValues: [Bool] = []

    func setEnabled(_ enabled: Bool) {
        requestedValues.append(enabled)
        status = enabled ? .enabled : .disabled
    }

    func openSettings() {}
}

@Test @MainActor func launchAtLoginControllerReflectsServiceState() {
    let service = FakeLaunchAtLoginService()
    let controller = LaunchAtLoginController(service: service)

    #expect(controller.status == .disabled)
    #expect(controller.isOn == false)

    controller.setEnabled(true)

    #expect(service.requestedValues == [true])
    #expect(controller.status == .enabled)
    #expect(controller.isOn)
}

@Test @MainActor func launchAtLoginRequiresApprovalStillAppearsOn() {
    let service = FakeLaunchAtLoginService()
    service.status = .requiresApproval
    let controller = LaunchAtLoginController(service: service)

    #expect(controller.isOn)
    #expect(controller.status.label == "Requires Approval")
}
