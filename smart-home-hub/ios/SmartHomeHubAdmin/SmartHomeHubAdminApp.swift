import SwiftUI

@main
struct SmartHomeHubAdminApp: App {
  @StateObject var ws = WebSocketService()
  var body: some Scene {
    WindowGroup {
      ContentView()
        .environmentObject(ws)
    }
  }
}
