import SwiftUI

struct SettingsView: View {
  @AppStorage("room") var room: String = "home"
  @State private var baseURL = SecureStore.get("baseURL")
  @State private var apiKey  = SecureStore.get("apiKey")

  var body: some View {
    Form {
      TextField("Base URL", text: $baseURL).textInputAutocapitalization(.never)
      SecureField("API Key", text: $apiKey)
      TextField("Room", text: $room)
      Button("Save") {
        SecureStore.set(baseURL, for: "baseURL")
        SecureStore.set(apiKey,  for: "apiKey")
      }
    }.navigationTitle("Settings")
  }
}
