import SwiftUI

@main
struct RootwalkApp: App {
    @State private var store = GameStore()
    @State private var health = HealthSteps()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(health)
                .preferredColorScheme(.dark)
        }
    }
}
