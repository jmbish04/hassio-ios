// cards.schema.ts
// Shared “rich chat” contract for server (Workers) and docs.
// Versioned, tagged-union design. Validate on ingress/egress.

import { z } from "zod";

/** Increment when you add breaking fields/variants */
export const CARDS_SCHEMA_VERSION = 1;

/* ---------- Core Types ---------- */

export const ActionButton = z.object({
  title: z.string().min(1),
  action: z.string().min(1),          // e.g. "ha.service", "patrol.start"
  payload: z.record(z.string()).optional(),
});

export const ImageCard = z.object({
  type: z.literal("image"),
  url: z.string().url(),
  caption: z.string().optional(),
});

export const ChartCard = z.object({
  type: z.literal("chart"),
  title: z.string().min(1),
  labels: z.array(z.string()),
  series: z.array(z.number()),
  unit: z.string().optional(),        // e.g. "kWh"
});

export const ActionsCard = z.object({
  type: z.literal("actions"),
  title: z.string().min(1),
  buttons: z.array(ActionButton).min(1),
});

export const TableCard = z.object({
  type: z.literal("table"),
  rows: z.array(z.record(z.string())), // array of {key:value}
  title: z.string().optional(),
});

export const Card = z.discriminatedUnion("type", [
  ImageCard, ChartCard, ActionsCard, TableCard,
]);

export type TActionButton = z.infer<typeof ActionButton>;
export type TImageCard    = z.infer<typeof ImageCard>;
export type TChartCard    = z.infer<typeof ChartCard>;
export type TActionsCard  = z.infer<typeof ActionsCard>;
export type TTableCard    = z.infer<typeof TableCard>;
export type TCard         = z.infer<typeof Card>;

/* ---------- Chat Turn Envelope ---------- */

export const ChatTurn = z.object({
  id: z.string().uuid(),
  role: z.enum(["user", "assistant", "system"]),
  content: z.string(),                // markdown/text
  cards: z.array(Card).optional(),
});

export type TChatTurn = z.infer<typeof ChatTurn>;

export const ChatEnvelope = z.object({
  schema: z.literal("cards.richchat"),
  version: z.literal(CARDS_SCHEMA_VERSION),
  turn: ChatTurn,
});

export type TChatEnvelope = z.infer<typeof ChatEnvelope>;

/* ---------- Helpers ---------- */

export function toEnvelope(turn: TChatTurn): TChatEnvelope {
  return { schema: "cards.richchat", version: CARDS_SCHEMA_VERSION, turn };
}

export function parseEnvelope(input: unknown): TChatEnvelope {
  const parsed = ChatEnvelope.safeParse(input);
  if (!parsed.success) {
    // Attach minimal error info
    throw new Error("Invalid ChatEnvelope: " + JSON.stringify(parsed.error.issues.slice(0, 3)));
  }
  return parsed.data;
}
