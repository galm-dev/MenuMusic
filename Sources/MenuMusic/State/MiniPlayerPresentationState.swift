import Combine
import Foundation

@MainActor
final class MiniPlayerPresentationState: ObservableObject {
    @Published var isExpanded: Bool {
        didSet {
            if persistsChanges { defaults.set(isExpanded, forKey: Keys.isExpanded) }
        }
    }

    @Published var isPinned: Bool {
        didSet {
            if persistsChanges { defaults.set(isPinned, forKey: Keys.isPinned) }
        }
    }

    private let defaults: UserDefaults
    private let persistsChanges: Bool

    init(
        defaults: UserDefaults = .standard,
        initialExpanded: Bool? = nil,
        initialPinned: Bool? = nil,
        persistsChanges: Bool = true
    ) {
        self.defaults = defaults
        self.persistsChanges = persistsChanges
        isExpanded = initialExpanded ?? defaults.bool(forKey: Keys.isExpanded)
        isPinned = initialPinned ?? defaults.bool(forKey: Keys.isPinned)
    }

    var expandedSize: CGSize {
        let width = defaults.double(forKey: Keys.expandedWidth)
        let height = defaults.double(forKey: Keys.expandedHeight)
        guard width > 0, height > 0 else { return CGSize(width: 380, height: 250) }
        return CGSize(width: width, height: height)
    }

    func saveExpandedSize(_ size: CGSize) {
        guard persistsChanges else { return }
        defaults.set(size.width, forKey: Keys.expandedWidth)
        defaults.set(size.height, forKey: Keys.expandedHeight)
    }

    private enum Keys {
        static let isExpanded = "miniPlayer.isExpanded"
        static let isPinned = "miniPlayer.isPinned"
        static let expandedWidth = "miniPlayer.expandedWidth"
        static let expandedHeight = "miniPlayer.expandedHeight"
    }
}
