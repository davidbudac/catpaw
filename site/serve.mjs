// Shows the site: node serve.mjs [port] [address]. Compresses, and sends films in pieces, which Safari insists on.
import { createServer } from "node:http";
import { createReadStream } from "node:fs";
import { stat } from "node:fs/promises";
import { extname, join, sep } from "node:path";
import { createGzip } from "node:zlib";

const root = join(import.meta.dirname, "public"), [port = 8080, address = "127.0.0.1"] = process.argv.slice(2);
const types = { ".html": "text/html; charset=utf-8", ".css": "text/css", ".js": "text/javascript", ".wasm": "application/wasm", ".woff2": "font/woff2",
  ".svg": "image/svg+xml", ".jpg": "image/jpeg", ".mp4": "video/mp4", ".dmg": "application/x-apple-diskimage", ".txt": "text/plain; charset=utf-8" };

createServer(async (request, response) => {
  try {
    let path = join(root, decodeURIComponent(new URL(request.url, "http://site").pathname));
    if (path.endsWith(sep)) path += "index.html";
    const { size, mtime } = await stat(path), type = types[extname(path)];
    if (!path.startsWith(root + sep) || !type) throw new Error("not here");
    const headers = { "content-type": type, "cache-control": "no-cache", "last-modified": mtime.toUTCString() };
    if (request.headers["if-modified-since"] === headers["last-modified"]) return response.writeHead(304, headers).end();
    const piece = /^bytes=(\d*)-(\d*)$/.exec(request.headers.range ?? "");
    if (piece && (piece[1] || piece[2])) {
      const start = piece[1] ? +piece[1] : Math.max(size - piece[2], 0), end = piece[1] && piece[2] ? Math.min(+piece[2], size - 1) : size - 1;
      if (start > end) return response.writeHead(416, { "content-range": `bytes */${size}` }).end();
      response.writeHead(206, { ...headers, "accept-ranges": "bytes", "content-range": `bytes ${start}-${end}/${size}`, "content-length": end - start + 1 });
      return request.method === "HEAD" ? response.end() : createReadStream(path, { start, end }).pipe(response);
    }
    const isSmall = /html|css|java|wasm|svg|plain/.test(type) && /gzip/.test(request.headers["accept-encoding"] ?? "");
    response.writeHead(200, { ...headers, "accept-ranges": "bytes", vary: "accept-encoding", ...(isSmall ? { "content-encoding": "gzip" } : { "content-length": size }) });
    if (request.method === "HEAD") return response.end();
    if (isSmall) createReadStream(path).pipe(createGzip()).pipe(response);
    else createReadStream(path).pipe(response);
  } catch { response.writeHead(404, { "content-type": "text/plain" }).end("Nothing here. Maybe the cat took it."); }
}).listen(port, address, () => console.log(`http://${address}:${port}/`));
