const PROTOCOL = 8;
const TTL_MS = 30_000;
const MAX_ROOMS = 50;
const MAX_ROOMS_PER_IP = 3;

function response(status, body = null) {
  return new Response(body === null ? null : JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}

function publicIPv4(value) {
  if (!/^\d{1,3}(\.\d{1,3}){3}$/.test(value ?? "")) return false;
  const [a, b, c, d] = value.split(".").map(Number);
  return a > 0 && a < 224 && b <= 255 && c <= 255 && d <= 255 &&
    ![10, 127].includes(a) && !(a === 169 && b === 254) &&
    !(a === 172 && b >= 16 && b <= 31) && !(a === 192 && b === 168) &&
    !(a === 100 && b >= 64 && b <= 127);
}

async function hashToken(value) {
  const bytes = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(bytes), n => n.toString(16).padStart(2, "0")).join("");
}

async function readMetadata(request) {
  if (!request.body) return null;
  const reader = request.body.getReader();
  const decoder = new TextDecoder();
  let text = "";
  let size = 0;
  try {
    for (;;) {
      const { value, done } = await reader.read();
      if (done) break;
      size += value.byteLength;
      if (size > 1024) {
        await reader.cancel();
        return null;
      }
      text += decoder.decode(value, { stream: true });
    }
    return JSON.parse(text + decoder.decode());
  } catch {
    return null;
  }
}

export default {
  fetch(request, env) {
    return env.DIRECTORY.getByName("nightshift-v2").fetch(request);
  },
};

export class ServerDirectory {
  constructor(ctx) {
    this.sql = ctx.storage.sql;
    this.sql.exec(`
      CREATE TABLE IF NOT EXISTS rooms (
        id TEXT PRIMARY KEY,
        owner TEXT NOT NULL,
        address TEXT NOT NULL,
        metadata TEXT NOT NULL,
        expires INTEGER NOT NULL
      );
      CREATE INDEX IF NOT EXISTS rooms_expiry ON rooms(expires);
    `);
  }

  async fetch(request) {
    const { pathname } = new URL(request.url);
    const { method } = request;
    if (pathname === "/rooms" && method === "GET") {
      const rows = this.sql.exec("SELECT address, metadata FROM rooms WHERE expires > ? ORDER BY expires DESC LIMIT ?",
        Date.now(), MAX_ROOMS).toArray();
      return response(200, rows.map(row => ({ ...JSON.parse(row.metadata), address: row.address })));
    }
    const id = /^\/rooms\/([0-9a-f]{32})$/.exec(pathname)?.[1];
    if (!id || !["PUT", "DELETE"].includes(method)) return response(404);
    const token = /^Bearer ([0-9a-f]{64})$/.exec(request.headers.get("Authorization") ?? "")?.[1];
    if (!token) return response(401);
    const owner = await hashToken(token);
    if (method === "DELETE") {
      this.sql.exec("DELETE FROM rooms WHERE id = ? AND owner = ?", id, owner);
      return response(204);
    }
    const address = request.headers.get("CF-Connecting-IP");
    if (!publicIPv4(address)) return response(422);
    const data = await readMetadata(request);
    if (!data || data.id !== id || ![2, 3, PROTOCOL].includes(data.protocol) ||
        typeof data.name !== "string" || !data.name.trim() || [...data.name].length > 32 ||
        /[\u0000-\u001f\u007f]/.test(data.name) || !Number.isInteger(data.players) || data.players < 1 ||
        data.players > (data.protocol === PROTOCOL ? 4 : 2) ||
        (data.protocol === PROTOCOL && (!Number.isInteger(data.port) || data.port < 1 || data.port > 65535)) ||
        !["private", "driving", "endless"].every(key => typeof data[key] === "boolean")) return response(400);

    const now = Date.now();
    const existing = this.sql.exec("SELECT owner, address, expires FROM rooms WHERE id = ?", id).toArray()[0];
    if (existing && existing.expires > now && existing.owner !== owner) return response(403);
    if (!existing || existing.expires <= now || existing.address !== address) {
      this.sql.exec("DELETE FROM rooms WHERE expires <= ?", now);
      const { total, from_ip: fromIP } = this.sql.exec(
        "SELECT count(*) AS total, count(CASE WHEN address = ? THEN 1 END) AS from_ip FROM rooms", address).one();
      if (fromIP >= MAX_ROOMS_PER_IP || (!existing && total >= MAX_ROOMS)) return response(429);
    }
    const metadata = JSON.stringify({ id, protocol: data.protocol, name: data.name.trim(), players: data.players, port: data.port ?? 27888,
      private: data.private, driving: data.driving, miami: data.miami === true, endless: data.endless });
    this.sql.exec(`INSERT INTO rooms (id, owner, address, metadata, expires) VALUES (?, ?, ?, ?, ?)
      ON CONFLICT (id) DO UPDATE SET owner = excluded.owner, address = excluded.address,
      metadata = excluded.metadata, expires = excluded.expires`, id, owner, address, metadata, now + TTL_MS);
    return response(204);
  }
}
