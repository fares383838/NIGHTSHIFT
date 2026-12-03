import assert from "node:assert/strict";
import { DatabaseSync } from "node:sqlite";
import { ServerDirectory } from "./worker.mjs";

const db = new DatabaseSync(":memory:");
const sql = {
  exec(query, ...args) {
    const stmt = db.prepare(query);
    if (!query.trimStart().startsWith("SELECT")) {
      stmt.run(...args);
      return;
    }
    return { toArray: () => stmt.all(...args), one: () => stmt.get(...args) };
  },
};
const service = new ServerDirectory({ storage: { sql } });
const id = "a".repeat(32);
const token = "b".repeat(64);
const impostor = "c".repeat(64);
const room = { id, name: "Baie de Yokohama", protocol: 8, port: 34000, miami: true, endless: true,
  players: 1, private: true, driving: false };
const url = "https://test.example/rooms";
const request = (method, token = "", metadata = undefined, address = "8.8.8.8") => service.fetch(
  new Request(method === "GET" ? url : `${url}/${id}`, {
    method,
    headers: { Authorization: `Bearer ${token}`, "CF-Connecting-IP": address },
    body: metadata ? JSON.stringify(metadata) : undefined,
  }),
);
const list = async () => (await request("GET")).json();

assert.equal((await request("PUT", token, room, "192.168.1.1")).status, 422);
assert.equal((await request("PUT", "", room)).status, 401);
assert.equal((await request("PUT", token, { ...room, code: "1234" })).status, 204);
assert.deepEqual(await list(), [{ ...room, address: "8.8.8.8" }]);
assert.equal((await request("PUT", impostor, room)).status, 403);
assert.equal((await request("DELETE", impostor)).status, 204);
assert.equal((await list()).length, 1);
assert.equal((await request("PUT", token, { ...room, players: 2, driving: true })).status, 204);
assert.equal((await list())[0].players, 2);
assert.equal((await list())[0].driving, true);
assert.equal((await request("PUT", token, { ...room, players: 4 })).status, 204);
assert.equal((await list())[0].port, 34000);
assert.equal((await request("PUT", token, { ...room, players: 5 })).status, 400);
assert.equal((await request("PUT", token, { ...room, port: 0 })).status, 400);
db.exec("UPDATE rooms SET expires = 0");
assert.deepEqual(await list(), []);
assert.equal((await request("PUT", token, room)).status, 204);
assert.equal((await request("DELETE", token)).status, 204);
assert.deepEqual(await list(), []);
console.log("WORKER_DIRECTORY_QA_OK");
