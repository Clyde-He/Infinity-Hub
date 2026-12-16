#if !DEBUG
import AppKit
import Combine
import Sparkle

@MainActor
final class AppUpdater: NSObject, ObservableObject, SPUUpdaterDelegate,
    @preconcurrency SPUStandardUserDriverDelegate {
    static let shared = AppUpdater()

    @Published private(set) var canCheckForUpdates = false

    private var controller: SPUStandardUpdaterController!

    private override init() {
        super.init()
        controller = SPUStandardUpdaterController(
            startingUpdater: false,
            updaterDelegate: self,
            userDriverDelegate: self
        )
        controller.updater.publisher(for: \.canCheckForUpdates)
            .assign(to: &$canCheckForUpdates)
    }

    func start() {
        controller.startUpdater()
    }

    func checkForUpdates() {
        UpdateWindowActivation.promote()
        controller.checkForUpdates(nil)
    }

    // Infinity Hub runs as a menu bar app, so scheduled update alerts would otherwise open behind other apps.
    var supportsGentleScheduledUpdateReminders: Bool {
        true
    }

    func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool,
        forUpdate update: SUAppcastItem,
        state: SPUUserUpdateState
    ) {
        if handleShowingUpdate && !state.userInitiated {
            UpdateWindowActivation.promote()
        }
    }

    func standardUserDriverWillFinishUpdateSession() {
        UpdateWindowActivation.restoreMenuBarOnlyIfNoWindowIsVisible()
    }
}

/// Infinity Hub is an `LSUIElement` app whose only UI is the menu bar panel.
/// Sparkle's windows need a regular activation policy to come to the front;
/// once they close, the app returns to menu-bar-only.
@MainActor
private enum UpdateWindowActivation {
    static func promote() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    static func restoreMenuBarOnlyIfNoWindowIsVisible() {
        DispatchQueue.main.async {
            // The menu bar panel cannot become main, so only Sparkle windows count here.
            let hasVisibleWindow = NSApp.windows.contains { window in
                window.isMiniaturized || (window.isVisible && window.canBecomeMain)
            }

            if !hasVisibleWindow {
                NSApp.setActivationPolicy(.accessory)
            }
        }
    }
}
#endif
