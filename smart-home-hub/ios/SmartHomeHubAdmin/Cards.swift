// Cards.swift
// Swift mirror of the TypeScript schema. Codable + tagged union.
// Non-breaking additions: add new cases and CodingKeys.

import Foundation

public struct ChatEnvelope: Codable {
    public let schema: String
    public let version: Int
    public let turn: ChatTurn

    public var isCompatible: Bool { schema == "cards.richchat" && version == 1 }
}

public struct ChatTurn: Codable, Identifiable {
    public let id: String
    public let role: Role
    public let content: String
    public let cards: [Card]?

    public enum Role: String, Codable { case user, assistant, system }
}

public enum Card: Codable, Equatable {
    case image(url: String, caption: String?)
    case chart(title: String, labels: [String], series: [Double], unit: String?)
    case actions(title: String, buttons: [ActionButton])
    case table(title: String?, rows: [[String:String]])

    private enum CodingKeys: String, CodingKey { case type }
    private enum Kind: String, Codable { case image, chart, actions, table }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try container.decode(Kind.self, forKey: .type)
        switch kind {
        case .image:
            let c = try ImageCard(from: decoder)
            self = .image(url: c.url, caption: c.caption)
        case .chart:
            let c = try ChartCard(from: decoder)
            self = .chart(title: c.title, labels: c.labels, series: c.series, unit: c.unit)
        case .actions:
            let c = try ActionsCard(from: decoder)
            self = .actions(title: c.title, buttons: c.buttons)
        case .table:
            let c = try TableCard(from: decoder)
            self = .table(title: c.title, rows: c.rows)
        }
    }

    public func encode(to encoder: Encoder) throws {
        switch self {
        case .image(let url, let caption):
            try ImageCard(type: .image, url: url, caption: caption).encode(to: encoder)
        case .chart(let title, let labels, let series, let unit):
            try ChartCard(type: .chart, title: title, labels: labels, series: series, unit: unit).encode(to: encoder)
        case .actions(let title, let buttons):
            try ActionsCard(type: .actions, title: title, buttons: buttons).encode(to: encoder)
        case .table(let title, let rows):
            try TableCard(type: .table, title: title, rows: rows).encode(to: encoder)
        }
    }
}

/* ---------- Leaf structs used by enum coding ---------- */

private struct ImageCard: Codable {
    let type: Card.Kind
    let url: String
    let caption: String?
}

public struct ActionButton: Codable, Equatable {
    public let title: String
    public let action: String
    public let payload: [String:String]?
}

private struct ActionsCard: Codable {
    let type: Card.Kind
    let title: String
    let buttons: [ActionButton]
}

private struct ChartCard: Codable {
    let type: Card.Kind
    let title: String
    let labels: [String]
    let series: [Double]
    let unit: String?
}

private struct TableCard: Codable {
    let type: Card.Kind
    let title: String?
    let rows: [[String:String]]
}

/* ---------- Helpers ---------- */

public enum CardsDecode {
    public static func parseEnvelope(_ data: Data) throws -> ChatEnvelope {
        let env = try JSONDecoder().decode(ChatEnvelope.self, from: data)
        // Soft-version gate: accept future-compatible minor bumps here if desired
        guard env.schema == "cards.richchat", env.version == 1 else {
            // Not fatal: you could throw or log and continue
            // throw NSError(domain: "Cards", code: 1, userInfo: [NSLocalizedDescriptionKey:"Schema mismatch"])
            return env
        }
        return env
    }
}
