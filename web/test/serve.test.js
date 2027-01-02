import assert from "node:assert/strict";
import { request } from "node:http";
import test from "node:test";
import { createAppServer } from "../serve.mjs";

test("serves the app with the headers threads need, and nothing else", async (t) => {
  const server = createAppServer().listen(0, "127.0.0.1");
  await new Promise((resolve) => server.once("listening", resolve));
  t.after(() => server.close());

  // fetch() would tidy up the paths before sending them.
  const head = (path) =>
    new Promise((resolve, reject) => {
      const { port } = server.address();
      request({ port, path, method: "HEAD", host: "127.0.0.1", agent: false }, resolve).on("error", reject).end();
    });

  const page = await head("/");
  assert.equal(page.statusCode, 200);
  assert.equal(page.headers["cache-control"], "no-cache");
  assert.equal(page.headers["cross-origin-opener-policy"], "same-origin");
  assert.equal(page.headers["cross-origin-embedder-policy"], "require-corp");
  const model = await head("/models/b18c384nbt-humanv0.bin.gz");
  assert.equal(model.headers["cache-control"], "public, max-age=31536000, immutable");
  assert.equal(model.headers["content-length"], "99066230");
  assert.equal(model.headers["content-encoding"], undefined);

  for (const path of ["/serve.mjs", "/js", "/js/../serve.mjs", "/js/%2e%2e/serve.mjs", "/models/../../README.md", "/js/..%2fserve.mjs", "/%", "/js/%00", "/toString"]) {
    assert.equal((await head(path)).statusCode, 404, path);
  }
});
