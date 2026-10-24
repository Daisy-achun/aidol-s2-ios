import SwiftUI

enum AppRoute: Hashable {
    case weigh
    case notifications
    case compose
    case search
    case account
    case article(Int)
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Group {
            if !model.ready {
                boot
            } else if !model.loggedIn || !model.workspace.onboardingDone {
                LoginView()
            } else {
                MainShell()
            }
        }
        .preferredColorScheme(.light)
        .dynamicTypeSize(.xSmall ... .xLarge)
        .tint(Theme.brown)
    }

    private var boot: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 14) {
                WebImage(path: "/images/paimomo/cat-avatar.jpg")
                    .frame(width: 72, height: 72)
                    .clipShape(Circle())
                SkeletonBlock(height: 14).frame(width: 140)
                Text("正在唤醒窝知…")
                    .xmFont(14.4, .medium)
                    .foregroundStyle(Theme.muted)
            }
        }
    }
}

struct MainShell: View {
    @EnvironmentObject private var model: AppModel
    @State private var homePath = NavigationPath()
    @State private var companionPath = NavigationPath()
    @State private var healthPath = NavigationPath()
    @State private var discoverPath = NavigationPath()
    @State private var settingsPath = NavigationPath()

    var body: some View {
        TabView(selection: $model.selectedTab) {
            tab(.home, path: $homePath) { HomeView(path: $homePath) }
            tab(.companion, path: $companionPath) { CompanionView() }
            tab(.health, path: $healthPath) { HealthView(path: $healthPath) }
            tab(.discover, path: $discoverPath) { DiscoverView(path: $discoverPath) }
            tab(.me, path: $settingsPath) { SettingsView(path: $settingsPath) }
        }
        .background(AppBackground())
        .onChange(of: model.selectedTab) { _ in
            Haptics.tab()
        }
    }

    private func tab<Content: View>(_ item: AppTab, path: Binding<NavigationPath>, @ViewBuilder content: () -> Content) -> some View {
        NavigationStack(path: path) {
            content()
                .navigationDestination(for: AppRoute.self, destination: destination)
                .toolbar(.hidden, for: .navigationBar)
        }
        .tabItem {
            Label {
                Text(item.title)
            } icon: {
                Image(uiImage: TabGlyph.image(for: item))
            }
        }
        .tag(item)
    }

    @ViewBuilder
    private func destination(_ route: AppRoute) -> some View {
        switch route {
        case .weigh:
            WeighView()
                .toolbar(.hidden, for: .tabBar)
        case .notifications:
            NotificationsView()
        case .compose:
            ComposeView()
        case .search:
            SearchView()
        case .account:
            AccountView()
        case .article(let id):
            if let article = AppCatalog.articles.first(where: { $0.id == id }) {
                ArticleView(article: article)
            }
        }
    }
}
