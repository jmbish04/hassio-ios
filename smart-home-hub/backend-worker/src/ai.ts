export async function chatCompletions(request: Request, env: Env): Promise<Response> {
  const body = await request.json().catch(() => ({}));
  const { model = env.DEFAULT_MODEL, messages = [], stream = false } = body;

  // Minimal adapter to Workers AI chat-like models
  const resp = await env.AI.run(model as any, { messages });

  if (stream) {
    const enc = new TextEncoder();
    const rs = new ReadableStream({
      start(c) {
        c.enqueue(enc.encode(`data: ${JSON.stringify({ id:"cmpl-0", choices:[{delta:{content: resp.response}}] })}\n\n`));
        c.enqueue(enc.encode("data: [DONE]\n\n")); c.close();
      }
    });
    return new Response(rs, { headers: { "content-type": "text/event-stream", "cache-control": "no-store" } });
  }

  return Response.json({
    id: "cmpl-0",
    object: "chat.completion",
    choices: [{ index: 0, message: { role: "assistant", content: resp.response }, finish_reason: "stop" }]
  });
}
