import SwiftUI

public struct NotificationCentreView: View {
    @Bindable var vm: AppViewModel
    @Environment(\.dismiss) private var dismiss

    public init(vm: AppViewModel) {
        self.vm = vm
    }

    public var body: some View {
        Group {
            if vm.notifications.isEmpty {
                VStack(spacing: SGSpacing.md) {
                    Spacer()
                    Image(systemName: "bell.slash")
                        .font(.system(size: 40))
                        .foregroundStyle(SGColor.textTertiary)
                    Text("All caught up — no notifications")
                        .font(SGFont.sectionTitle)
                        .foregroundStyle(SGColor.textPrimary)
                    Text("Activity alerts for new allocations, limits, refunds, and mock orders will appear here.")
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, SGSpacing.xl)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(SGColor.primaryBackground)
            } else {
                List {
                    ForEach(vm.notifications) { item in
                        Button {
                            Task { await vm.markNotificationRead(id: item.id) }
                        } label: {
                            VStack(alignment: .leading, spacing: SGSpacing.xs) {
                                HStack {
                                    if !item.isRead {
                                        Circle()
                                            .fill(SGColor.accent)
                                            .frame(width: 8, height: 8)
                                    }
                                    Text(item.title)
                                        .font(SGFont.cardTitle)
                                        .foregroundStyle(SGColor.textPrimary)
                                    Spacer()
                                    SGStatusBadge(
                                        item.isRead ? "Read" : "Unread",
                                        tone: item.isRead ? .neutral : .gold,
                                        compact: true
                                    )
                                }

                                Text(item.message)
                                    .font(SGFont.callout)
                                    .foregroundStyle(SGColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)

                                HStack {
                                    Text(item.eventType.rawValue)
                                        .font(SGFont.captionMedium)
                                        .foregroundStyle(SGColor.primary)
                                    Spacer()
                                    Text(item.timestamp.formatted(date: .abbreviated, time: .shortened))
                                        .font(SGFont.caption)
                                        .foregroundStyle(SGColor.textTertiary)
                                }
                            }
                            .padding(.vertical, SGSpacing.xxs)
                        }
                        .listRowBackground(item.isRead ? SGColor.surfaceCard : SGColor.accentSoft.opacity(0.35))
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(SGColor.primaryBackground)
            }
        }
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Done") { dismiss() }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                if !vm.notifications.isEmpty {
                    Button("Mark All Read") {
                        Task { await vm.markAllNotificationsRead() }
                    }
                    Button("Clear All") {
                        Task { await vm.clearAllNotifications() }
                    }
                }
            }
        }
    }
}

public struct NotificationPreferencesView: View {
    @Bindable var vm: AppViewModel

    public init(vm: AppViewModel) {
        self.vm = vm
    }

    public var body: some View {
        ScrollView {
            SGCard(style: .elevated) {
                VStack(alignment: .leading, spacing: SGSpacing.sm) {
                    Text("Event Alerts")
                        .font(SGFont.sectionTitle)
                        .foregroundStyle(SGColor.textPrimary)

                    ForEach(NotificationEventType.allCases) { event in
                        HStack {
                            Text(event.rawValue)
                                .font(SGFont.body)
                                .foregroundStyle(SGColor.textPrimary)
                            Spacer()
                            Toggle(
                                event.rawValue,
                                isOn: Binding(
                                    get: { vm.notificationPreferences.isEnabled(event) },
                                    set: { enabled in
                                        Task { await vm.setNotificationEvent(event, enabled: enabled) }
                                    }
                                )
                            )
                            .labelsHidden()
                            .tint(SGColor.primary)
                        }
                        if event != NotificationEventType.allCases.last {
                            Divider()
                        }
                    }
                }
            }
            .padding(SGSpacing.md)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .navigationTitle("Notification Preferences")
        .navigationBarTitleDisplayMode(.inline)
    }
}
