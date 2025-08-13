import Foundation

struct ChatMessage: Codable { let role: String; let content: String }

struct APIClient {
  let baseURL: String
  let apiKey: String

  func chatCompletions(messages: [ChatMessage], stream: Bool) async throws -> String {
    guard let url = URL(string: "\(baseURL)/v1/chat/completions") else { throw URLError(.badURL) }
    var req = URLRequest(url: url); req.httpMethod = "POST"
    req.addValue("application/json", forHTTPHeaderField: "Content-Type")
    req.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

    let body: [String:Any] = ["model":"@cf/meta/llama-3.1-8b-instruct","messages":messages.map{["role":$0.role,"content":$0.content]}, "stream": stream]
    req.httpBody = try JSONSerialization.data(withJSONObject: body)

    let (data, _) = try await URLSession.shared.data(for: req)
    // For non-streaming stub, parse minimal content
    if let obj = try? JSONSerialization.jsonObject(with: data) as? [String:Any],
       let choices = obj["choices"] as? [[String:Any]],
       let msg = choices.first?["message"] as? [String:Any],
       let content = msg["content"] as? String {
      return content
    }
    return String(data: data, encoding: .utf8) ?? ""
  }
}

extension APIClient {
  func richChat(prompt: String) async throws -> ChatTurn {
    // Query a helper route you add: /chat/rich (wraps /v1 + server-side tool logic)
    var req = URLRequest(url: URL(string: "\(baseURL)/chat/rich")!)
    req.httpMethod = "POST"
    req.addValue("application/json", forHTTPHeaderField: "Content-Type")
    req.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
    req.httpBody = try JSONSerialization.data(withJSONObject: ["prompt": prompt])

    let (data, _) = try await URLSession.shared.data(for: req)
    let envelope = try CardsDecode.parseEnvelope(data)
    return envelope.turn
  }

  func postAction(action: String, payload: [String:String]) async throws -> Bool {
    var req = URLRequest(url: URL(string: "\(baseURL)/chat/action")!)
    req.httpMethod = "POST"
    req.addValue("application/json", forHTTPHeaderField: "Content-Type")
    req.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
    req.httpBody = try JSONSerialization.data(withJSONObject: ["action": action, "payload": payload])
    let (_, resp) = try await URLSession.shared.data(for: req)
    return (resp as? HTTPURLResponse)?.statusCode == 200
  }
}

extension APIClient {
  func registerDevice(token: String) async throws {
    var req = URLRequest(url: URL(string: "\(baseURL)/devices/register")!)
    req.httpMethod = "POST"
    req.addValue("application/json", forHTTPHeaderField: "Content-Type")
    req.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
    req.httpBody = try JSONSerialization.data(withJSONObject: ["token": token, "platform":"ios", "topics":["home","alerts"]])
    _ = try await URLSession.shared.data(for: req)
  }

  func sendSignal(state: String) async throws {
    var req = URLRequest(url: URL(string: "\(baseURL)/signals/phone")!)
    req.httpMethod = "POST"
    req.addValue("application/json", forHTTPHeaderField: "Content-Type")
    req.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
    req.httpBody = try JSONSerialization.data(withJSONObject: ["state": state])
    let (_, response) = try await URLSession.shared.data(for: req)
    guard (response as? HTTPURLResponse)?.statusCode == 200 else {
        throw URLError(.badServerResponse)
    }
  }
}
