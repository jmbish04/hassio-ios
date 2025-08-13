import Foundation

final class WebSocketService: ObservableObject {
  @Published var messages: [String] = []
  private var task: URLSessionWebSocketTask?
  private var timer: Timer?
  private(set) var isConnected = false

  func connect(baseURL: String, apiKey: String, room: String) {
    disconnect()
    guard let url = URL(string: baseURL.replacingOccurrences(of: "https://", with: "wss://") + "/ws?room=\(room)") else { return }
    var req = URLRequest(url: url)
    req.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

    let session = URLSession(configuration: .default)
    let task = session.webSocketTask(with: req); self.task = task
    task.resume(); isConnected = true
    listen()
    timer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
      self?.send(json: ["type":"heartbeat"])
    }
  }

  func disconnect() {
    timer?.invalidate(); timer = nil
    task?.cancel(with: .goingAway, reason: nil); task = nil
    isConnected = false
  }

  private func listen() {
    task?.receive { [weak self] result in
      switch result {
      case .failure(let err):
        DispatchQueue.main.async { self?.messages.append("ERR: \(err.localizedDescription)") }
      case .success(let msg):
        var str = ""
        switch msg {
        case .string(let s): str = s
        case .data(let d): str = String(data:d, encoding:.utf8) ?? "<binary>"
        @unknown default: str = "<unknown>"
        }
        DispatchQueue.main.async { self?.messages.append(str) }
      }
      self?.listen()
    }
  }

  func send(json: [String:Any]) {
    guard let data = try? JSONSerialization.data(withJSONObject: json),
          let s = String(data: data, encoding: .utf8) else { return }
    task?.send(.string(s)) { _ in }
  }
}
