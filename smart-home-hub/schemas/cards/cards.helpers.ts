import { toEnvelope, TCard, TChatTurn } from "./cards.schema";

// ----- Convenience card builders -----
export function imageCard(url: string, caption?: string): TCard {
  return { type: "image", url, caption } as const;
}
export function chartCard(title: string, labels: string[], series: number[], unit?: string): TCard {
  return { type: "chart", title, labels, series, unit } as const;
}
export function actionsCard(
  title: string,
  buttons: { title: string; action: string; payload?: Record<string,string> }[]
): TCard {
  return { type: "actions", title, buttons } as const;
}
export function tableCard(rows: Record<string,string>[], title?: string): TCard {
  return { type: "table", rows, title } as const;
}

// ----- Common compositions -----
export function cameraSnapshotTurn(caption: string, signedUrl: string): ReturnType<typeof toEnvelope> {
  const turn: TChatTurn = {
    id: crypto.randomUUID(),
    role: "assistant",
    content: caption,
    cards: [
      imageCard(signedUrl, caption),
      actionsCard("Follow-ups", [
        { title: "Open Garage", action: "ha.service", payload: { domain:"cover", service:"open_cover", entity_id:"cover.garage" } },
        { title: "Run Patrol", action: "patrol.start", payload: { area:"driveway" } }
      ])
    ]
  };
  return toEnvelope(turn);
}

export function energyChartTurn(title: string, labels: string[], data: number[], unit = "kWh") {
  const turn: TChatTurn = {
    id: crypto.randomUUID(),
    role: "assistant",
    content: "Energy usage summary.",
    cards: [
      chartCard(title, labels, data, unit),
      actionsCard("Explore", [
        { title: "Day", action: "energy.range", payload: { range:"1d" } },
        { title: "Week", action: "energy.range", payload: { range:"7d" } },
        { title: "Month", action: "energy.range", payload: { range:"30d" } }
      ])
    ]
  };
  return toEnvelope(turn);
}
