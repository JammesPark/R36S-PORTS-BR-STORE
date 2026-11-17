// R36SPORTSBR STORE — API de downloads globais. GPL-3.0.
// D1: event_id PRIMARY KEY + SQL trigger = deduplicacao atomica.
const SOURCES = new Set(["lira", "r36sbr"]);
const PORT_ID = /^[a-z0-9][a-z0-9_.-]{0,119}$/i;
const EVENT_ID = /^[a-f0-9]{32}$/i;
const MAX_BATCH = 10;

function reply(data, status = 200, cache = "no-store") {
  return Response.json(data, {
    status,
    headers: { "Cache-Control": cache, "X-Content-Type-Options": "nosniff" }
  });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (!env.DB) return reply({ error: "database_not_configured" }, 503);
    try {
      if (request.method === "GET" && url.pathname === "/health") {
        await env.DB.prepare("SELECT COUNT(*) AS total FROM download_totals").first();
        return reply({ ok: true, version: 1 });
      }

      if (request.method === "POST" && url.pathname === "/v1/events") {
        if (Number(request.headers.get("content-length") || 0) > 8192) {
          return reply({ error: "payload_too_large" }, 413);
        }
        let body;
        try { body = await request.json(); }
        catch { return reply({ error: "invalid_json" }, 400); }
        if (!Array.isArray(body?.events) || body.events.length < 1 || body.events.length > MAX_BATCH) {
          return reply({ error: "invalid_batch" }, 400);
        }
        for (const e of body.events) {
          if (!e || typeof e !== "object"
              || typeof e.event_id !== "string" || !EVENT_ID.test(e.event_id)
              || !SOURCES.has(e.catalog)
              || typeof e.port_id !== "string" || !PORT_ID.test(e.port_id)) {
            return reply({ error: "invalid_event" }, 400);
          }
        }
        const inserts = body.events.map(e =>
          env.DB.prepare("INSERT OR IGNORE INTO download_events (event_id, catalog, port_id) VALUES (?, ?, ?)")
            .bind(e.event_id, e.catalog, e.port_id)
        );
        // Batch transacional: o SQL trigger so soma quando ocorreu INSERT.
        await env.DB.batch(inserts);
        // Confirma mesmo eventos ja recebidos, para liberar o retry local.
        return reply({ acknowledged: body.events.map(e => e.event_id) });
      }

      if (request.method === "GET" && url.pathname === "/v1/top") {
        const catalog = url.searchParams.get("catalog") || "all";
        if (catalog !== "all" && !SOURCES.has(catalog)) return reply({ error: "invalid_catalog" }, 400);
        const stmt = catalog === "all"
          ? env.DB.prepare("SELECT catalog, port_id, downloads FROM download_totals ORDER BY downloads DESC, catalog, port_id LIMIT 5")
          : env.DB.prepare("SELECT catalog, port_id, downloads FROM download_totals WHERE catalog = ? ORDER BY downloads DESC, port_id LIMIT 5").bind(catalog);
        const result = await stmt.all();
        return reply({ ranking: result.results || [], catalog }, 200, "public, max-age=30");
      }

      if (request.method === "GET" && url.pathname === "/v1/count") {
        const catalog = url.searchParams.get("catalog");
        const id = url.searchParams.get("port_id");
        if (!SOURCES.has(catalog) || !id || !PORT_ID.test(id)) {
          return reply({ error: "invalid_port" }, 400);
        }
        const row = await env.DB.prepare("SELECT downloads FROM download_totals WHERE catalog = ? AND port_id = ?")
          .bind(catalog, id).first();
        return reply({ catalog, port_id: id, downloads: Number(row?.downloads || 0) }, 200, "public, max-age=30");
      }

      return reply({ error: "not_found" }, 404);
    } catch (error) {
      console.error("D1 error:", String(error));
      return reply({ error: "temporarily_unavailable" }, 503);
    }
  }
};
