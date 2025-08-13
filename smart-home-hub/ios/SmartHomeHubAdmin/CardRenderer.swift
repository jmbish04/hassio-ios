import SwiftUI
import Charts

struct CardRenderer: View {
  let card: Card
  let onAction: (_ action: String, _ payload: [String:String]) -> Void

  var body: some View {
    switch card {
    case .image(let url, let caption):
      VStack(alignment: .leading, spacing: 8) {
        AsyncImage(url: URL(string: url)) { img in
          img.resizable().scaledToFit()
        } placeholder: { ProgressView() }
        if let cap = caption, !cap.isEmpty {
          Text(cap).font(.caption).foregroundStyle(.secondary)
        }
      }

    case .chart(let title, let labels, let series, let unit):
      VStack(alignment: .leading, spacing: 8) {
        Text(title).font(.headline)
        Chart {
          ForEach(Array(series.enumerated()), id: \.offset) { idx, y in
            LineMark(x: .value("t", labels.indices.contains(idx) ? labels[idx] : "\(idx)"),
                     y: .value("v", y))
          }
        }
        .frame(height: 180)
        if let u = unit, !u.isEmpty { Text(u).font(.caption).foregroundStyle(.secondary) }
      }

    case .actions(let title, let buttons):
      VStack(alignment: .leading, spacing: 8) {
        Text(title).font(.headline)
        FlowLayout(spacing: 8) {
          ForEach(buttons, id: \.title) { b in
            Button(b.title) {
              onAction(b.action, b.payload ?? [:])
            }
            .buttonStyle(.borderedProminent)
          }
        }
      }

    case .table(let title, let rows):
      VStack(alignment: .leading, spacing: 8) {
        if let t = title, !t.isEmpty { Text(t).font(.headline) }
        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
          VStack(alignment: .leading, spacing: 4) {
            ForEach(row.sorted(by: { $0.key < $1.key }), id: \.key) { k, v in
              HStack {
                Text(k).font(.caption).bold()
                Spacer(minLength: 8)
                Text(v).font(.caption).foregroundStyle(.secondary)
              }
            }
            Divider()
          }
        }
      }
    }
  }
}

/* Lightweight “wrap to next line” layout for action buttons */
struct FlowLayout<Content: View>: View {
  let spacing: CGFloat
  @ViewBuilder let content: Content
  init(spacing: CGFloat = 8, @ViewBuilder content: () -> Content) {
    self.spacing = spacing; self.content = content()
  }
  var body: some View {
    _Flow(spacing: spacing, content: content)
  }
}
private struct _Flow<Content: View>: Layout {
  let spacing: CGFloat; let content: Content
  init(spacing: CGFloat, content: Content) { self.spacing = spacing; self.content = content }
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.width ?? 300
    var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0
    for s in subviews {
      let sz = s.sizeThatFits(.unspecified)
      if x + sz.width > width { x = 0; y += rowH + spacing; rowH = 0 }
      rowH = max(rowH, sz.height)
      x += sz.width + spacing
    }
    return CGSize(width: width, height: y + rowH)
  }
  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0
    for s in subviews {
      let sz = s.sizeThatFits(.unspecified)
      if x + sz.width > bounds.width { x = 0; y += rowH + spacing; rowH = 0 }
      s.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y), proposal: ProposedViewSize(sz))
      rowH = max(rowH, sz.height)
      x += sz.width + spacing
    }
  }
}
