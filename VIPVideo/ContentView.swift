import SwiftUI

struct ContentView: View {
    @EnvironmentObject var sm: SourceManager
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            HomeView()
                .tabItem { Label("推荐", systemImage: "house.fill") }
                .tag(0)
            CategoryView()
                .tabItem { Label("分类", systemImage: "square.grid.2x2.fill") }
                .tag(1)
            NavigationStack {
                ShortDramaView(initialKeyword: "短剧")
            }
                .tabItem { Label("短剧", systemImage: "play.tv.fill") }
                .tag(2)
            SearchView()
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }
                .tag(3)
            SourceManagerView()
                .tabItem { Label("源管理", systemImage: "server.rack") }
                .tag(4)
        }
        .tint(.pink)
    }
}

