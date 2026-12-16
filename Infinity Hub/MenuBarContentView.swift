import AppKit
import SwiftUI

struct MenuBarContentView: View {
    @ObservedObject var battery: BatteryViewModel
    @ObservedObject var loginItem: LoginItemController
    #if !DEBUG
    @ObservedObject var updater = AppUpdater.shared
    #endif

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 8) {
                if battery.deviceGroups.isEmpty {
                    emptyState
                } else {
                    ForEach(battery.deviceGroups) { group in
                        deviceGroupCard(group)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 8)

            if hasNotices {
                notices
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
            }

            footer
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
        }
        .frame(width: 300)
        .onAppear {
            loginItem.refreshStatus()
            battery.refresh(showActivity: false)
        }
    }

    // MARK: - Battery cards

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "computermouse")
                .font(.system(size: 20, weight: .medium))

            Text("No devices connected")
                .font(.caption)
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .padding(.top, 24)
        .padding(.bottom, 2)
        .background(cardBackground.opacity(0))
    }

    @ViewBuilder
    private func deviceGroupCard(
        _ group: AccessoryDisplayGroup
    ) -> some View {
        if group.items.count > 1 {
            groupedBatteryCard(
                title: group.title,
                items: group.items
            )
        } else if let state = group.items.first {
            batteryCard(state: state)
        }
    }

    private func batteryCard(
        state: AccessoryDisplayState
    ) -> some View {
        batteryRow(state)
            .background {
                cardBackground
            }
    }

    private func groupedBatteryCard(
        title: String?,
        items: [AccessoryDisplayState]
    ) -> some View {
        VStack(spacing: 0) {
            if let title {
                Text(title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 12)
                    .padding(.trailing, 16)
                    .padding(.top, 10)
//                    .padding(.bottom, 20)
            }

            ForEach(items) { state in
                if state.id != items.first?.id {
                    Divider()
//                        .padding(.horizontal, 12)
                        .padding(.vertical, 2)
                        .opacity(0.7)
                }
                batteryRow(state)
            }
        }
        .background {
            cardBackground
        }
    }

    private func batteryRow(
        _ state: AccessoryDisplayState
    ) -> some View {
        let contentOpacity = state.isRetained ? keptContentOpacity : 1

        return HStack(spacing: 8) {
            Image(systemName: state.kind.symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(state.isPresent ? Color.primary : Color.secondary)
                .frame(width: 30, height: 30)
                .opacity(contentOpacity)

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(state.name)
                            .font(.subheadline.weight(.semibold))

                        if let detail = state.detail {
                            Text("·")
                                .foregroundStyle(.secondary)
                            Text(detail)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .font(.subheadline)

                    Spacer()

                    if let level = state.level {
                        HStack(spacing: 2) {
                            if showsCharge(state) {
                                Image(systemName: "bolt.fill")
                                    .font(.caption2)
                            }
                            Text("\(level)%")
                                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                .monospacedDigit()
                        }
                        .foregroundStyle(batteryColor(state))
                    }
                }
                .opacity(contentOpacity)

                if state.level != nil {
                    levelBar(state: state)
                        .opacity(contentOpacity)
                }

                if state.isRetained, let lastReadAt = state.lastReadAt {
                    KeptReadingAge(lastReadAt: lastReadAt)
                }
            }
            .padding(.bottom, 2)
        }
        .padding(.vertical, 14)
        .padding(.leading, 8)
        .padding(.trailing, 20)
    }

    /// Kept readings stay legible but recede behind live ones.
    private let keptContentOpacity = 0.5

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(.quaternary.opacity(0.5))
    }

    private func levelBar(state: AccessoryDisplayState) -> some View {
        GeometryReader { proxy in
            let fraction = Double(state.level ?? 0) / 100
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.quaternary.opacity(0.8))
                Capsule()
                    .fill(barStyle(state))
                    .frame(width: max(4, proxy.size.width * fraction))
                    .opacity(state.level == nil ? 0 : 1)
            }
        }
        .frame(height: 5)
        .animation(.easeOut(duration: 0.3), value: state.level)
    }

    private func barStyle(_ state: AccessoryDisplayState) -> LinearGradient {
        let color = batteryColor(state)
        return LinearGradient(
            colors: [color.opacity(0.65), color],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    // MARK: - Notices

    private var hasNotices: Bool {
        battery.message != nil
            || loginItem.requiresApproval
            || loginItem.errorMessage != nil
    }

    private var notices: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let message = battery.message {
                Label(message, systemImage: "info.circle")
                    .foregroundStyle(.secondary)
            }

            if loginItem.requiresApproval {
                Label(
                    "Approve Infinity Hub in System Settings → Login Items.",
                    systemImage: "exclamationmark.triangle"
                )
                .foregroundStyle(.orange)
            }

            if let errorMessage = loginItem.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }
        }
        .font(.caption)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            Menu {
                Toggle(
                    "Start at Login",
                    isOn: Binding(
                        get: { loginItem.isEnabled },
                        set: { loginItem.setEnabled($0) }
                    )
                )

                #if !DEBUG
                Button("Check for Updates…") {
                    updater.checkForUpdates()
                }
                .disabled(!updater.canCheckForUpdates)
                #endif

                Divider()

                Button("Quit Infinity Hub") {
                    NSApplication.shared.terminate(nil)
                }
                .keyboardShortcut("q")
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .background(.quaternary.opacity(0.6), in: Circle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()

            Spacer()

            Button {
                battery.refresh()
            } label: {
                Group {
                    if battery.isRefreshing {
                        ProgressView()
                            .controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12, weight: .semibold))
                    }
                }
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .background(.quaternary.opacity(0.6), in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(battery.isRefreshing)
            .help("Refresh battery levels")
        }
    }

    // MARK: - Color

    private func showsCharge(_ state: AccessoryDisplayState) -> Bool {
        !state.isRetained && (state.isCharging || state.isCharged)
    }

    private func batteryColor(_ state: AccessoryDisplayState) -> Color {
        guard state.isPresent, let level = state.level else {
            return .secondary
        }
        if showsCharge(state) {
            return .green
        }
        if level <= 10 {
            return .red
        }
        if level <= 25 {
            return .orange
        }
        return .primary
    }
}

// MARK: - Kept reading age

/// Shows how long ago a kept reading was taken, refreshed once a minute
/// while the panel is visible. Rendering only; it never triggers a poll.
private struct KeptReadingAge: View {
    let lastReadAt: Date

    var body: some View {
        TimelineView(.periodic(from: lastReadAt, by: 60)) { context in
            let age = context.date.timeIntervalSince(lastReadAt)
            Text(Self.text(age: age, width: .abbreviated))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .accessibilityLabel(Self.text(age: age, width: .wide))
        }
    }

    /// "Updated just now", "Updated 12 min ago", "Updated 3 hr ago".
    /// Ages are truncated, so a reading never looks newer than it is,
    /// and stay within the 24-hour retention window (at most "23 hr").
    static func text(
        age: TimeInterval,
        width: Duration.UnitsFormatStyle.UnitWidth
    ) -> String {
        guard age >= 60 else {
            return String(localized: "Updated just now")
        }
        let elapsed = Duration.seconds(age).formatted(
            .units(
                allowed: [.hours, .minutes],
                width: width,
                maximumUnitCount: 1,
                fractionalPart: .hide(rounded: .towardZero)
            )
        )
        return String(localized: "Updated \(elapsed) ago")
    }
}

#if DEBUG
@MainActor
private struct MenuBarContentPreview: View {
    @StateObject private var battery: BatteryViewModel
    @StateObject private var loginItem: LoginItemController
    private let colorScheme: ColorScheme

    init(
        deviceGroups: [AccessoryDisplayGroup],
        colorScheme: ColorScheme = .dark
    ) {
        self.colorScheme = colorScheme
        _battery = StateObject(
            wrappedValue: BatteryViewModel(
                previewDeviceGroups: deviceGroups
            )
        )
        _loginItem = StateObject(
            wrappedValue: LoginItemController(
                previewIsEnabled: false
            )
        )
    }

    var body: some View {
        MenuBarContentView(
            battery: battery,
            loginItem: loginItem
        )
        .background(.regularMaterial)
        .clipShape(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .padding(24)
        .background(colorScheme == .dark ? Color.black : Color(white: 0.85))
        .environment(\.colorScheme, colorScheme)
    }
}

/// Light and dark side by side, for states whose dimming needs checking in both.
@MainActor
private struct MenuBarAppearancesPreview: View {
    let deviceGroups: [AccessoryDisplayGroup]

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            MenuBarContentPreview(deviceGroups: deviceGroups, colorScheme: .light)
            MenuBarContentPreview(deviceGroups: deviceGroups, colorScheme: .dark)
        }
    }
}

private enum MenuBarPreviewData {
    static let singlePaired = [
        AccessoryDisplayGroup(
            id: "preview.single.receiver",
            title: nil,
            items: [
                mouse(
                    id: "preview.single.mouse",
                    name: "Mouse",
                    level: 93,
                    connection: "2.4 GHz"
                ),
                receiver(
                    id: "preview.single.receiver",
                    name: "Receiver",
                    level: 100
                ),
            ]
        ),
    ]

    static let bluetoothAndReceiver = [
        AccessoryDisplayGroup(
            id: "preview.bluetooth.mouse",
            title: nil,
            items: [
                mouse(
                    id: "preview.bluetooth.mouse",
                    name: "AM Infinity .97",
                    level: 90,
                    connection: "Bluetooth"
                ),
            ]
        ),
        AccessoryDisplayGroup(
            id: "preview.bluetooth.receiver",
            title: nil,
            items: [
                receiver(
                    id: "preview.bluetooth.receiver",
                    name: "AM Infinity .97 Receiver",
                    level: 100
                ),
            ]
        ),
    ]

    static let twoReceivers = [
        AccessoryDisplayGroup(
            id: "preview.97.receiver",
            title: "AM Infinity .97",
            items: [
                mouse(
                    id: "preview.97.mouse",
                    name: "Mouse",
                    level: 90,
                    connection: "2.4 GHz"
                ),
                receiver(
                    id: "preview.97.receiver",
                    name: "Receiver",
                    level: 100,
                    isCharged: true
                ),
            ]
        ),
        AccessoryDisplayGroup(
            id: "preview.8k.receiver",
            title: "AM Infinity",
            items: [
                mouse(
                    id: "preview.8k.mouse",
                    name: "Mouse",
                    level: 80,
                    connection: "2.4 GHz"
                ),
                receiver(
                    id: "preview.8k.receiver",
                    name: "Receiver",
                    level: 100
                ),
            ]
        ),
    ]

    static let bluetoothAnd8K = [
        AccessoryDisplayGroup(
            id: "preview.mixed.bluetooth",
            title: nil,
            items: [
                mouse(
                    id: "preview.mixed.bluetooth",
                    name: "AM Infinity .97",
                    level: 90,
                    connection: "Bluetooth"
                ),
            ]
        ),
        AccessoryDisplayGroup(
            id: "preview.mixed.8k",
            title: "AM Infinity",
            items: [
                mouse(
                    id: "preview.mixed.8k.mouse",
                    name: "Mouse",
                    level: 80,
                    connection: "2.4 GHz"
                ),
                receiver(
                    id: "preview.mixed.8k.receiver",
                    name: "Receiver",
                    level: 100
                ),
            ]
        ),
    ]

    static let keptMouse = [
        AccessoryDisplayGroup(
            id: "preview.kept.receiver",
            title: nil,
            items: [
                mouse(
                    id: "preview.kept.mouse",
                    name: "Mouse",
                    level: 64,
                    connection: "2.4 GHz",
                    keptFor: 12 * 60 + 20
                ),
                receiver(
                    id: "preview.kept.receiver",
                    name: "Receiver",
                    level: 100
                ),
            ]
        ),
    ]

    static let keptPair = [
        AccessoryDisplayGroup(
            id: "preview.kept97.receiver",
            title: "AM Infinity .97",
            items: [
                mouse(
                    id: "preview.kept97.mouse",
                    name: "Mouse",
                    level: 18,
                    connection: "2.4 GHz",
                    keptFor: 3 * 3600 + 40 * 60
                ),
                receiver(
                    id: "preview.kept97.receiver",
                    name: "Receiver",
                    level: 82,
                    keptFor: 45 * 60
                ),
            ]
        ),
        AccessoryDisplayGroup(
            id: "preview.kept8k.receiver",
            title: "AM Infinity",
            items: [
                mouse(
                    id: "preview.kept8k.mouse",
                    name: "Mouse",
                    level: 80,
                    connection: "2.4 GHz"
                ),
                receiver(
                    id: "preview.kept8k.receiver",
                    name: "Receiver",
                    level: 100,
                    isCharged: true
                ),
            ]
        ),
    ]

    static let keptBluetooth = [
        AccessoryDisplayGroup(
            id: "preview.keptbt.mouse",
            title: nil,
            items: [
                mouse(
                    id: "preview.keptbt.mouse",
                    name: "AM Infinity .97",
                    level: 90,
                    connection: "Bluetooth",
                    keptFor: 25
                ),
            ]
        ),
    ]

    static let empty: [AccessoryDisplayGroup] = []

    private static func mouse(
        id: String,
        name: String,
        level: Int,
        connection: String,
        keptFor age: TimeInterval? = nil
    ) -> AccessoryDisplayState {
        AccessoryDisplayState(
            id: id,
            kind: .mouse,
            name: name,
            level: level,
            isPresent: true,
            isCharging: false,
            isCharged: false,
            detail: connection,
            lastReadAt: age.map { Date().addingTimeInterval(-$0) } ?? Date(),
            isRetained: age != nil
        )
    }

    private static func receiver(
        id: String,
        name: String,
        level: Int,
        isCharged: Bool = false,
        keptFor age: TimeInterval? = nil
    ) -> AccessoryDisplayState {
        AccessoryDisplayState(
            id: id,
            kind: .receiver,
            name: name,
            level: level,
            isPresent: true,
            isCharging: false,
            isCharged: isCharged,
            detail: nil,
            lastReadAt: age.map { Date().addingTimeInterval(-$0) } ?? Date(),
            isRetained: age != nil
        )
    }
}

#Preview("Single Paired · 2.4 GHz") {
    MenuBarContentPreview(
        deviceGroups: MenuBarPreviewData.singlePaired
    )
}

#Preview("Bluetooth + Receiver") {
    MenuBarContentPreview(
        deviceGroups: MenuBarPreviewData.bluetoothAndReceiver
    )
}

#Preview("Two Receivers") {
    MenuBarContentPreview(
        deviceGroups: MenuBarPreviewData.twoReceivers
    )
}

#Preview("Bluetooth + 8K") {
    MenuBarContentPreview(
        deviceGroups: MenuBarPreviewData.bluetoothAnd8K
    )
}

#Preview("Kept Mouse · 2.4 GHz") {
    MenuBarAppearancesPreview(
        deviceGroups: MenuBarPreviewData.keptMouse
    )
}

#Preview("Kept Pair · Two Receivers") {
    MenuBarAppearancesPreview(
        deviceGroups: MenuBarPreviewData.keptPair
    )
}

#Preview("Kept Bluetooth Mouse") {
    MenuBarAppearancesPreview(
        deviceGroups: MenuBarPreviewData.keptBluetooth
    )
}

#Preview("Empty State") {
    MenuBarContentPreview(
        deviceGroups: MenuBarPreviewData.empty
    )
}
#endif
