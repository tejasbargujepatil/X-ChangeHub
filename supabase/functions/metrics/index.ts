import { api } from "../_shared/firebase.ts";
export function render(snapshot: any) {
  const lines = [
    "xch_database_bytes " + Number(snapshot.database_bytes),
    "xch_connections " + Number(snapshot.connections),
  ];
  // Explicit zeroes distinguish idle services from a failed scrape.
  for (
    const service of [
      "Learning",
      "AI generation",
      "Video access",
      "Payments",
      "Support",
      "Profile",
      "Admin",
      "Payment webhook",
    ]
  ) {
    const row = snapshot.services.find((r: any) => r.service === service) ??
      { service };
    if (!/^[a-zA-Z ]{1,40}$/.test(row.service)) continue;
    for (
      const name of [
        "requests",
        "errors",
        "limited",
        "rejected",
        "elapsed_ms",
        "inputs",
        "outputs",
      ]
    ) {
      lines.push(
        "xch_" + name + '_5m{service="' + row.service + '"} ' +
          Number(row[name] ?? 0),
      );
    }
  }
  return lines.join("\n") + "\n";
}
export async function metrics(req: Request) {
  const token = Deno.env.get("XCH_METRICS_TOKEN");
  if (
    req.method !== "GET" || !token || token.length < 32 ||
    req.headers.get("Authorization") !== "Bearer " + token
  ) return new Response(null, { status: 403 });
  try {
    return new Response(
      render(await api("/rest/v1/rpc/monitor_snapshot", "POST", {})),
      {
        headers: {
          "Content-Type": "text/plain; version=0.0.4",
          "Cache-Control": "no-store",
        },
      },
    );
  } catch {
    return new Response(null, { status: 503 });
  }
}
if (import.meta.main) Deno.serve(metrics);
