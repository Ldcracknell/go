import { createReadStream, existsSync } from "node:fs";
import { stat } from "node:fs/promises";
import { createServer } from "node:http";
import path from "node:path";
import { pipeline } from "node:stream";
import { fileURLToPath } from "node:url";

// Serves the app to this computer only. Any static server would do, except that KataGo needs threads
// and browsers only allow those on pages with the two Cross-Origin headers below.

const WEB = path.dirname(fileURLToPath(import.meta.url));

// What the page may load, and where it is. The networks are shared with the mobile apps.
const ROOTS = {
  "index.html": path.join(WEB, "index.html"),
  "style.css": path.join(WEB, "style.css"),
  "icon.svg": path.join(WEB, "icon.svg"),
  js: path.join(WEB, "js"),
  engine: path.join(WEB, "engine"),
  models: path.join(WEB, "../GoBeginner/Resources"),
};

const TYPES = {
  ".css": "text/css",
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript",
  ".mjs": "text/javascript",
  ".svg": "image/svg+xml",
  ".wasm": "application/wasm",
};

function resolve(url) {
  const pathname = decodeURIComponent(new URL(url, "http://localhost").pathname);
  const [top, ...rest] = pathname === "/" ? ["index.html"] : pathname.slice(1).split("/");
  if (!Object.hasOwn(ROOTS, top) || rest.some((part) => part === ".." || /[\\\0]/.test(part))) return null;
  return path.join(ROOTS[top], ...rest);
}

export function createAppServer() {
  return createServer(async (request, response) => {
    const headers = {
      "Cache-Control": "no-cache",
      "Cross-Origin-Embedder-Policy": "require-corp",
      "Cross-Origin-Opener-Policy": "same-origin",
    };
    try {
      const file = resolve(request.url);
      const info = file && (await stat(file));
      if (!info?.isFile()) throw new Error("Not found");
      const isModel = file.startsWith(`${ROOTS.models}${path.sep}`);
      response.writeHead(200, {
        ...headers,
        "Cache-Control": isModel ? "public, max-age=31536000, immutable" : "no-cache",
        "Content-Length": info.size,
        "Content-Type": TYPES[path.extname(file)] ?? "application/octet-stream",
      });
      if (request.method === "HEAD") response.end();
      else pipeline(createReadStream(file), response, () => {});
    } catch {
      response.writeHead(404, headers).end("Not found");
    }
  });
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  if (!existsSync(path.join(WEB, "engine/katago.wasm"))) {
    console.warn("KataGo has not been built yet, so only two-player games will work. Run: npm run build");
  }
  const port = Number(process.env.PORT || 8000);
  createAppServer()
    .on("error", (error) => {
      const reason = error.code === "EADDRINUSE" ? `Port ${port} is in use. Try: PORT=8001 npm start` : error.message;
      console.error(reason);
      process.exitCode = 1;
    })
    .listen(port, "127.0.0.1", () => console.log(`Go is running at http://localhost:${port}`));
}
