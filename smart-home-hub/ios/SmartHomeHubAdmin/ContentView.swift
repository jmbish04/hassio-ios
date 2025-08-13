import SwiftUI

struct ContentView: View {
    @EnvironmentObject var ws: WebSocketService
    @State private var showingSettings = false

    // These will be loaded from SecureStore via the SettingsView
    @State private var baseURL = SecureStore.get("baseURL")
    @State private var apiKey = SecureStore.get("apiKey")
    @AppStorage("room") var room: String = "home"

    var body: some View {
        NavigationView {
            TabView {
                consoleTab
                    .tabItem {
                        Label("Console", systemImage: "terminal")
                    }

                chatTab
                    .tabItem {
                        Label("Chat", systemImage: "message")
                    }
            }
            .navigationTitle("Smart Home Hub")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingSettings = true }) {
                        Image(systemName: "gear")
                    }
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
            .onOpenURL { url in
                handleIncomingURL(url)
            }
        }
    }

    private func handleIncomingURL(_ url: URL) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: true),
              components.scheme == "smarthomehub",
              components.host == "signal",
              let queryItems = components.queryItems else {
            return
        }

        if let stateItem = queryItems.first(where: { $0.name == "state" }),
           let state = stateItem.value {

            print("Received signal via URL: \(state)")
            Task {
                let api = APIClient(baseURL: SecureStore.get("baseURL"), apiKey: SecureStore.get("apiKey"))
                do {
                    try await api.sendSignal(state: state)
                    print("Successfully sent signal to backend.")
                } catch {
                    print("Error sending signal to backend: \(error.localizedDescription)")
                }
            }
        }
    }

    var consoleTab: some View {
        VStack(spacing: 12) {
            HStack {
                TextField("Base URL (from settings)", text: $baseURL)
                    .disabled(true)
                TextField("Room", text: $room)
                    .disabled(true)

                Button(ws.isConnected ? "Disconnect" : "Connect") {
                    if ws.isConnected {
                        ws.disconnect()
                    } else {
                        // Re-fetch from secure store on connect
                        let currentBaseURL = SecureStore.get("baseURL")
                        let currentApiKey = SecureStore.get("apiKey")
                        self.baseURL = currentBaseURL
                        self.apiKey = currentApiKey
                        ws.connect(baseURL: currentBaseURL, apiKey: currentApiKey, room: room)
                    }
                }
            }
            .padding(.horizontal)

            List(ws.messages, id: \.self) {
                Text($0).font(.footnote).monospaced()
            }
        }
    }

    var chatTab: some View {
        RichChatView(
            api: APIClient(baseURL: SecureStore.get("baseURL"), apiKey: SecureStore.get("apiKey")),
            ws: ws
        )
    }
}
