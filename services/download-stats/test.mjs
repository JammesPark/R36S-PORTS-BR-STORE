import test from "node:test";
import assert from "node:assert/strict";
import app from "./src/worker.mjs";

function db() {
  const events = new Set();
  const totals = new Map();
  return {
    prepare(sql) {
      let args = [];
      return {
        bind(...a) { args = a; return this; },
        async run() {
          assert.match(sql, /INSERT OR IGNORE/);
          const [event, catalog, port] = args;
          if (!events.has(event)) {
            events.add(event);
            const key = catalog + "/" + port;
            totals.set(key, (totals.get(key) || 0) + 1);
          }
          return { success: true };
        },
        async all() {
          let rows = [...totals].map(([key, downloads]) => {
            const [catalog, port_id] = key.split("/");
            return { catalog, port_id, downloads };
          });
          if (args.length) rows = rows.filter(x => x.catalog === args[0]);
          rows.sort((a, b) => b.downloads - a.downloads || a.catalog.localeCompare(b.catalog));
          return { results: rows.slice(0, 5) };
        },
        async first() {
          if (/COUNT\(\*\)/.test(sql)) return { total: totals.size };
          return { downloads: totals.get(args[0] + "/" + args[1]) || 0 };
        }
      };
    },
    async batch(stmts) {
      for (const s of stmts) await s.run();
      return [];
    }
  };
}
const env = { DB: db() };
const id = i => i.toString(16).padStart(32, "0");
async function post(events) {
  return app.fetch(new Request("https://stats.test/v1/events", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ events })
  }), env);
}
async function get(path) {
  return app.fetch(new Request("https://stats.test" + path), env);
}

test("1 download mais reenviar confirmacao conta somente 1", async () => {
  const e = { event_id: id(1), catalog: "r36sbr", port_id: "nfsu" };
  assert.equal((await post([e])).status, 200);
  assert.equal((await post([e])).status, 200);
  assert.equal((await (await get("/v1/count?catalog=r36sbr&port_id=nfsu")).json()).downloads, 1);
});

test("download repetido de mesmo jogo soma +1 com ID novo", async () => {
  assert.equal((await post([{ event_id: id(2), catalog: "r36sbr", port_id: "nfsu" }])).status, 200);
  assert.equal((await (await get("/v1/count?catalog=r36sbr&port_id=nfsu")).json()).downloads, 2);
});

test("dois catalogos independentes e ranking combinado", async () => {
  await post([{ event_id: id(3), catalog: "lira", port_id: "nfsu" }]);
  const data = await (await get("/v1/top?catalog=all")).json();
  assert.equal(data.ranking[0].downloads, 2);
  assert.equal(data.ranking[0].catalog, "r36sbr");
  assert.equal(data.ranking[1].catalog, "lira");
  const own = await (await get("/v1/top?catalog=lira")).json();
  assert.equal(own.ranking.length, 1);
});

test("dados invalidos nao viram contagem", async () => {
  assert.equal((await post([{ event_id: "invalid", catalog: "lira", port_id: "game" }])).status, 400);
  assert.equal((await post([{ event_id: id(4), catalog: "other", port_id: "game" }])).status, 400);
  assert.equal((await post(Array.from({ length: 11 }, (_, i) => ({
    event_id: id(10 + i), catalog: "r36sbr", port_id: "game"
  })))).status, 400);
});

test("health e API de jogo sem downloads", async () => {
  assert.equal((await (await get("/health")).json()).ok, true);
  assert.equal((await (await get("/v1/count?catalog=lira&port_id=none")).json()).downloads, 0);
});
