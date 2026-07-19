import Combine
import Foundation

@MainActor
final class LaunchAtLoginController: ObservableObject {
    @Published private(set) var status: LaunchAtLoginStatus
    @Published private(set) var errorMessage: String?

    private let service: any LaunchAtLoginServicing

    init() {
        let service = LaunchAtLoginService()
        self.service = service
        status = service.status
    }

    init(service: any LaunchAtLoginServicing) {
        self.service = service
        status = service.status
    }

    var isOn: Bool { status.isOn }

    func setEnabled(_ enabled: Bool) {
        do {
            try service.setEnabled(enabled)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
    }

    func refresh() {
        status = service.status
    }

    func openSettings() {
        service.openSettings()
    }
}
