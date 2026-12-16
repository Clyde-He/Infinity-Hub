import AppKit
import Foundation
import ServiceManagement

enum AccessoryDisplayKind: Equatable {
    case mouse
    case receiver

    var symbol: String {
        switch self {
        case .mouse:
            return "computermouse.fill"
        case .receiver:
            return "cable.connector"
        }
    }
}

struct AccessoryDisplayState: Identifiable {
    let id: String
    let kind: AccessoryDisplayKind
    let name: String
    let level: Int?
    let isPresent: Bool
    let isCharging: Bool
    let isCharged: Bool
    let detail: String?
    let lastReadAt: Date?
    let isRetained: Bool

    init(
        id: String,
        kind: AccessoryDisplayKind,
        name: String,
        level: Int?,
        isPresent: Bool,
        isCharging: Bool,
        isCharged: Bool,
        detail: String?,
        lastReadAt: Date? = nil,
        isRetained: Bool = false
    ) {
        self.id = id
        self.kind = kind
        self.name = name
        self.level = level
        self.isPresent = isPresent
        self.isCharging = isCharging
        self.isCharged = isCharged
        self.detail = detail
        self.lastReadAt = lastReadAt
        self.isRetained = isRetained
    }
}

struct AccessoryDisplayGroup: Identifiable {
    let id: String
    let title: String?
    let items: [AccessoryDisplayState]
}

@MainActor
final class BatteryViewModel: ObservableObject {
    @Published private(set) var deviceGroups: [AccessoryDisplayGroup] = []
    @Published private(set) var message: String?
    @Published private(set) var isRefreshing = false

    private lazy var service = InfinityHubService()
    private let worker = DispatchQueue(
        label: "design.specos.infinityhub.poller",
        qos: .utility
    )
    private var scheduledRefresh: DispatchWorkItem?
    private var isPolling = false
    private var isStopped = false

    private var accessories: [AccessoryDisplayState] {
        deviceGroups.flatMap(\.items)
    }

    var menuBarSymbol: String {
        if let mouse = accessories.first(where: {
            $0.kind == .mouse && $0.isPresent
        }), let level = mouse.level {
            return batterySymbol(for: level)
        }
        if let receiver = accessories.first(where: {
            $0.kind == .receiver && $0.isPresent
        }), let level = receiver.level {
            return batterySymbol(for: level)
        }
        return "computermouse"
    }

    var menuBarAccessibilityLabel: String {
        if let mouse = accessories.first(where: {
            $0.kind == .mouse && $0.isPresent
        }), let level = mouse.level {
            return "Infinity Hub, \(mouse.name) \(level) percent"
        }
        if let receiver = accessories.first(where: {
            $0.kind == .receiver && $0.isPresent
        }), let level = receiver.level {
            return "Infinity Hub, \(receiver.name) \(level) percent"
        }
        return "Infinity Hub, not connected"
    }

    private func batterySymbol(for level: Int) -> String {
        switch level {
        case 88...:
            return "battery.100percent"
        case 63...:
            return "battery.75percent"
        case 38...:
            return "battery.50percent"
        case 13...:
            return "battery.25percent"
        default:
            return "battery.0percent"
        }
    }

    init() {
        refresh(showActivity: false)
    }

    #if DEBUG
    init(
        previewDeviceGroups: [AccessoryDisplayGroup],
        message: String? = nil,
        isRefreshing: Bool = false
    ) {
        deviceGroups = previewDeviceGroups
        self.message = message
        self.isRefreshing = isRefreshing
        isStopped = true
    }
    #endif

    func refresh(showActivity: Bool = true) {
        guard !isStopped, !isPolling else { return }
        scheduledRefresh?.cancel()
        scheduledRefresh = nil
        isPolling = true
        if showActivity {
            isRefreshing = true
        }

        let service = service
        worker.async { [weak self] in
            guard let self else { return }
            let snapshot = service.poll()
            DispatchQueue.main.async { [weak self] in
                self?.apply(snapshot)
            }
        }
    }

    func stop() {
        guard !isStopped else { return }
        isStopped = true
        scheduledRefresh?.cancel()
        scheduledRefresh = nil
        worker.sync {
            service.stop()
        }
    }

    private func apply(_ result: AMBatteryPollResult) {
        guard !isStopped else { return }
        isPolling = false
        isRefreshing = false
        message = result.message

        let groups = result.groups.sorted {
            if $0.model.rawValue != $1.model.rawValue {
                return $0.model.rawValue < $1.model.rawValue
            }
            if ($0.mouse != nil) != ($1.mouse != nil) {
                return $0.mouse != nil
            }
            return $0.id < $1.id
        }
        deviceGroups = displayGroups(for: groups)

        let pollInterval = result.needsMouseRetry
            ? amInfinityInitialRetryInterval
            : amInfinityPollInterval
        let timeUntilExpiry = result.nextRetentionExpiry?.timeIntervalSinceNow
            ?? pollInterval
        scheduleNext(after: max(0, min(pollInterval, timeUntilExpiry)))
    }

    private func displayGroups(
        for groups: [AMBatteryGroupReadings]
    ) -> [AccessoryDisplayGroup] {
        groups.map { group in
            let isCombined = group.mouse != nil && group.receiver != nil
            var items: [AccessoryDisplayState] = []

            if let mouse = group.mouse {
                items.append(
                    displayState(
                        id: "\(group.id).mouse",
                        kind: .mouse,
                        name: isCombined ? "Mouse" : group.model.compactMouseName,
                        reading: mouse,
                        connection: group.mouseConnection
                    )
                )
            }

            if let receiver = group.receiver {
                items.append(
                    displayState(
                        id: "\(group.id).receiver",
                        kind: .receiver,
                        name: isCombined ? "Receiver" : group.model.compactReceiverName,
                        reading: receiver
                    )
                )
            }

            return AccessoryDisplayGroup(
                id: group.id,
                title: isCombined && groups.count > 1 ? group.model.compactMouseName : nil,
                items: items
            )
        }
    }

    private func scheduleNext(after delay: TimeInterval) {
        let work = DispatchWorkItem { [weak self] in
            self?.refresh(showActivity: false)
        }
        scheduledRefresh = work
        DispatchQueue.main.asyncAfter(
            deadline: .now() + delay,
            execute: work
        )
    }

    private func displayState(
        id: String,
        kind: AccessoryDisplayKind,
        name: String,
        reading: AMBatteryReading,
        connection: AMMouseConnection? = nil
    ) -> AccessoryDisplayState {
        return AccessoryDisplayState(
            id: id,
            kind: kind,
            name: name,
            level: reading.level,
            isPresent: true,
            isCharging: reading.isCharging,
            isCharged: reading.isCharged,
            detail: connection?.label,
            lastReadAt: reading.lastReadAt,
            isRetained: reading.isRetained
        )
    }
}

@MainActor
final class LoginItemController: ObservableObject {
    @Published private(set) var isEnabled = false
    @Published private(set) var requiresApproval = false
    @Published private(set) var errorMessage: String?

    private let usesSystemStatus: Bool

    init() {
        usesSystemStatus = true
        refreshStatus()
    }

    #if DEBUG
    init(
        previewIsEnabled: Bool,
        previewRequiresApproval: Bool = false,
        previewErrorMessage: String? = nil
    ) {
        usesSystemStatus = false
        isEnabled = previewIsEnabled
        requiresApproval = previewRequiresApproval
        errorMessage = previewErrorMessage
    }
    #endif

    func refreshStatus() {
        guard usesSystemStatus else { return }
        let status = SMAppService.mainApp.status
        isEnabled = status == .enabled
        requiresApproval = status == .requiresApproval
    }

    func setEnabled(_ enabled: Bool) {
        guard usesSystemStatus else {
            isEnabled = enabled
            return
        }
        errorMessage = nil

        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            errorMessage = error.localizedDescription
        }

        refreshStatus()
    }
}
