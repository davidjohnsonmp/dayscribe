import SwiftUI

@main
struct DayScribeApp: App {
    @StateObject private var model = DayScribeModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 1_050, minHeight: 700)
        }
        .windowStyle(.automatic)
    }
}
