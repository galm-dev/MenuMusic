import ServiceManagement

enum LaunchAtLoginStatus: Sendable, Equatable {
    case disabled
    case enabled
    case requiresApproval
    case unavailable

    var isOn: Bool { self == .enabled || self == .requiresApproval }

    var label: String {
        switch self {
        case .disabled: "Off"
        case .enabled: "On"
        case .requiresApproval: "Requires Approval"
        case .unavailable: "Unavailable"
        }
    }
}

@MainActor
protocol LaunchAtLoginServicing: AnyObject {
    var status: LaunchAtLoginStatus { get }
    func setEnabled(_ enabled: Bool) throws
    func openSettings()
}

@MainActor
final class LaunchAtLoginService: LaunchAtLoginServicing {
    private let service: SMAppService

    init(service: SMAppService = .mainApp) {
        self.service = service
    }

    var status: LaunchAtLoginStatus {
        switch service.status {
        case .notRegistered: .disabled
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        case .notFound: .unavailable
        @unknown default: .unavailable
        }
    }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try service.register()
        } else {
            try service.unregister()
        }
    }

    func openSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
