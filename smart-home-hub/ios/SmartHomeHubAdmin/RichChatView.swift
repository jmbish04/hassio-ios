import SwiftUI
import Charts

struct RichChatView: View {
  @State var turns: [ChatTurn] = []
  @State var input: String = ""
  let api: APIClient
  let ws: WebSocketService

  var body: some View {
    VStack {
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 12) {
          ForEach(turns) { turn in
            bubble(turn)
          }
        }.padding()
      }
      HStack {
        TextField("Ask the hub…", text: $input)
        Button("Send") { send() }
      }.padding()
    }.navigationTitle("Chat")
  }

  @ViewBuilder
  func bubble(_ t: ChatTurn) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(t.content)
        .padding(10)
        .background(t.role == "user" ? Color.blue.opacity(0.1) : Color.gray.opacity(0.1))
        .cornerRadius(8)

      if let cards = t.cards {
        ForEach(Array(cards.enumerated()), id: \.offset) { _, card in
          CardRenderer(card: card) { action, payload in
            Task { _ = try? await api.postAction(action: action, payload: payload) }
          }
        }
      }
    }
  }

  func send() {
    let user = ChatTurn(id: UUID().uuidString, role: "user", content: input, cards: nil)
    turns.append(user); let prompt = input; input = ""
    Task {
      // Call OpenAI-compat; backend may respond with cards in a custom envelope
      if let resp = try? await api.richChat(prompt: prompt) {
        turns.append(resp)
      }
    }
  }
}
