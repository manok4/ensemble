import { createServer } from "node:http";
import { logRun } from "../scripts/run-log.js";
import { cartTotal, items } from "./cart.js";

const server = createServer((request, response) => {
  const found = request.method === "GET" && request.url === "/total";
  response.writeHead(found ? 200 : 404, { "content-type": "application/json" });
  response.end(JSON.stringify(found ? { total: cartTotal(items) } : { error: "not found" }));
});

server.listen(Number(process.env.PORT ?? 0), "127.0.0.1", () => {
  logRun("starts");
  console.log(`ready on http://127.0.0.1:${server.address().port}`);
});
