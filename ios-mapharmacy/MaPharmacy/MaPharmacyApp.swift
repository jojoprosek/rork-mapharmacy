import SwiftUI

@main
struct MaPharmacyApp: App {
    @State private var model = AppModel()
    @State private var location = LocationManager()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(location)
                .environment(\.locale, Locale(identifier: "fr_FR"))
                .tint(Theme.green)
                .preferredColorScheme(.light)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var app
    @AppStorage("seenIntro") private var seenIntro = false

    var body: some View {
        @Bindable var app = app
        ZStack {
            if seenIntro {
                MainTabs().transition(.opacity)
            } else {
                IntroView { signIn in
                    withAnimation(.smooth) { seenIntro = true }
                    if signIn { app.showLogin = true }
                }
                .transition(.opacity)
            }
        }
        .sheet(isPresented: $app.showLogin) { LoginView() }
        .alert("Oups", isPresented: Binding(get: { app.errorMessage != nil }, set: { if !$0 { app.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(app.errorMessage ?? "")
        }
        .task { await app.start() }
    }
}

struct MainTabs: View {
    @Environment(AppModel.self) private var app
    @Environment(LocationManager.self) private var location

    var body: some View {
        @Bindable var app = app
        TabView(selection: $app.tab) {
            HubView().tabItem { Label("Accueil", systemImage: "house.fill") }.tag(AppTab.home)
            MapScreen().tabItem { Label("Carte", systemImage: "map.fill") }.tag(AppTab.map)
            MessagesView().tabItem { Label("Messages", systemImage: "bubble.left.and.bubble.right.fill") }.tag(AppTab.messages)
            OrdersView().tabItem { Label("Commandes", systemImage: "bag.fill") }.tag(AppTab.orders)
            ProfileView().tabItem { Label("Profil", systemImage: "person.crop.circle.fill") }.tag(AppTab.profile)
        }
        .onAppear { location.start() }
        .fullScreenCover(item: $app.demoOrder) { TrackingView(order: $0) }
    }
}
