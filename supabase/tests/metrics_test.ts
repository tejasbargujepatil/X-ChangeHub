import { metrics, render } from "../functions/metrics/index.ts";
Deno.test("only allowlisted aggregate fields reach Prometheus", async () => {
  if ((await metrics(new Request("https://example.org"))).status !== 403) {
    throw Error("open endpoint");
  }
  const out = render({
    database_bytes: 123,
    connections: 2,
    services: [{ service: "Learning", requests: 5, email: "private" }],
  });
  if (
    out.includes("private") ||
    !out.includes('xch_requests_5m{service="Learning"} 5')
  ) throw Error("metrics");
});
