import SwiftUI

@main
struct TiangongHelperApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .tint(Color(red: 0.44, green: 0.14, blue: 0.42))
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        TabView {
            WeekView()
                .tabItem { Label("课表", systemImage: "calendar") }
            TodayView()
                .tabItem { Label("今天", systemImage: "sun.max") }
            QuickLinksView()
                .tabItem { Label("校园", systemImage: "square.grid.2x2") }
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
    }
}
