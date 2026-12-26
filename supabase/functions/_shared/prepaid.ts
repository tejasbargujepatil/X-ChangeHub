import { api, reply } from "./firebase.ts";
import { importPKCS8, SignJWT } from "npm:jose@6.1.3";
const env = (key: string) => Deno.env.get("XCH_" + key) ?? "";
const key = env("WEB_KEY_ID"), secret = env("WEB_KEY_SECRET");
const play = env("PLAY_CREDENTIAL");
export const channels = {
  play: env("PLAY_SALES") === "true" && !!play,
  web: env("WEB_SALES") === "true" && key.startsWith("rzp_live_") && !!secret,
};
async function google() {
  const c = JSON.parse(atob(play));
  const endpoint = "https://oauth2.googleapis.com/token";
  const assertion = await new SignJWT({
    scope: "https://www.googleapis.com/auth/androidpublisher",
  })
    .setIssuer(c.client_email).setAudience(endpoint).setProtectedHeader({
      alg: "RS256",
      kid: c.private_key_id,
    }).setIssuedAt().setExpirationTime("10m").sign(
      await importPKCS8(c.private_key, "RS256"),
    );
  const r = await fetch(endpoint, {
    method: "POST",
    redirect: "error",
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
    signal: AbortSignal.timeout(5000),
  });
  if (!r.ok) throw Error("OAuth unavailable");
  const result = await r.json();
  return "Bearer " + result.access_token;
}
async function provider(url: string, Authorization: string, body?: object) {
  const response = await fetch(url, {
    headers: { Authorization, "Content-Type": "application/json" },
    redirect: "error",
    signal: AbortSignal.timeout(8000),
    method: body ? "POST" : "GET",
    body: JSON.stringify(body),
  });
  if (!response.ok) throw Error("Purchase unavailable");
  return url.endsWith(":consume") ? {} : response.json();
}
export function validPlay(p: any, user: string) {
  return p.purchaseState === 0 && p.obfuscatedExternalAccountId === user &&
    p.purchaseType == null && (p.quantity ?? 1) === 1 &&
    p.regionCode === "IN" &&
    typeof p.orderId === "string" && p.orderId.startsWith("GPA.");
}
export function paidOrder(p: any, id: string) {
  return p.id === id && p.status === "paid" && p.amount === 29900 &&
    p.amount_paid === 29900 && p.currency === "INR";
}
export async function prepaid(user: string, b: any) {
  const grant = (channel: string, receipt: string) =>
    api("/rest/v1/rpc/apply_prepaid", "POST", {
      actor: user,
      channel,
      receipt,
    });
  if (b.op === "play" && play) {
    if (typeof b.token !== "string" || !/^[-\w.]{10,2048}$/.test(b.token)) {
      return reply(400);
    }
    const auth = await google();
    const url =
      "https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.xchangehub.xchangehub/purchases/products/premium_30_days/tokens/" +
      b.token;
    const p = await provider(url, auth);
    if (!validPlay(p, user) || !await grant("play", p.orderId)) {
      return reply(403);
    }
    if (p.consumptionState === 0) await provider(url + ":consume", auth, {});
    return reply(200, { active: true });
  }
  if (!key.startsWith("rzp_live_") || !secret) return reply(503);
  const auth = "Basic " + btoa(key + ":" + secret),
    url = "https://api.razorpay.com/v1/orders";
  if (b.op === "sync") {
    const orders = await api(
      "/rest/v1/prepaid_orders?user_id=eq." + user +
        "&order=created_at.desc&limit=5",
    );
    for (const { id } of orders) {
      if ((await api("/rest/v1/prepaid_receipts?id=eq." + id)).length) continue;
      if (paidOrder(await provider(url + "/" + id, auth), id)) {
        await grant("razorpay", id);
      }
    }
    return reply(200, { synced: true });
  }
  if (
    b.op !== "order" || !channels.web ||
    !await api("/rest/v1/rpc/ops_checkout", "POST", {})
  ) return reply(503);
  if (
    !(await api(
      "/rest/v1/plans?id=eq.premium&active=eq.true&days=eq.30&amount_paise=eq.29900",
    )).length
  ) return reply(409);
  const recent = await api(
    "/rest/v1/prepaid_orders?user_id=eq." + user +
      "&order=created_at.desc&limit=1",
  );
  if (recent.length && Date.now() - Date.parse(recent[0].created_at) < 600000) {
    const old = await provider(url + "/" + recent[0].id, auth);
    if (paidOrder(old, recent[0].id)) return reply(409);
    return reply(200, { id: recent[0].id, key });
  }
  const order = await provider(url, auth, {
    amount: 29900,
    currency: "INR",
    receipt: crypto.randomUUID(),
  });
  if (!/^order_[a-zA-Z0-9]+$/.test(order.id)) return reply(503);
  await api("/rest/v1/prepaid_orders", "POST", { id: order.id, user_id: user });
  return reply(200, { id: order.id, key });
}
