import SwiftUI

@main
struct RootwalkApp: App {
    @State private var store = GameStore()
    @State private var health = HealthSteps()
    @State private var gameCenter = GameCenter()
    @State private var reminders = Reminders()
    @State private var plus = PlusStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(health)
                .environment(gameCenter)
                .environment(reminders)
                .environment(plus)
                .preferredColorScheme(.dark)
        }
    }
}
