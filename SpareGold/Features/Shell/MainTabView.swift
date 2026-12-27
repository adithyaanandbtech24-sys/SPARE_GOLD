import SwiftUI

public struct MainTabView: View {
    @Bindable var vm: AppViewModel

    public init(vm: AppViewModel) {
        self.vm = vm
    }

    public var body: some View {
        TabView(selection: $vm.selectedTab) {
            NavigationStack {
                HomeDashboardView(vm: vm)
            }
            .tabItem {
                Label("Home", systemImage: "house.fill")
            }
            .tag(AppTab.home)

            NavigationStack {
                ActivityFeedView(vm: vm)
            }
            .tabItem {
                Label("Activity", systemImage: "list.bullet.rectangle.portrait")
            }
            .tag(AppTab.activity)

            NavigationStack {
                PendingGoldView(vm: vm)
            }
            .tabItem {
                Label("Pending Gold", systemImage: "sparkles")
            }
            .tag(AppTab.pendingGold)

            NavigationStack {
                PortfolioView(vm: vm)
            }
            .tabItem {
                Label("Portfolio", systemImage: "chart.pie.fill")
            }
            .tag(AppTab.portfolio)

            NavigationStack {
                ProfileSettingsView(vm: vm)
            }
            .tabItem {
                Label("Profile", systemImage: "person.crop.circle")
            }
            .tag(AppTab.profile)
        }
        .tint(SGColor.primary)
    }
}
