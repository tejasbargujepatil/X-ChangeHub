import { api, project } from "../_shared/firebase.ts";
import { importPKCS8, SignJWT } from "npm:jose@6.1.3";
export async function syncMember(id: string) {
  const c = JSON.parse(atob(Deno.env.get("XCH_MODERATION_CREDENTIAL") ?? ""));
  if (c.project_id !== project) throw Error("Wrong project");
  const endpoint = "https://oauth2.googleapis.com/token";
  const assertion = await new SignJWT({
    scope: "https://www.googleapis.com/auth/datastore",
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
  if (!result.access_token) throw Error("OAuth failed");

  const [member] = await api(
    "/rest/v1/identity_map?select=firebase_uid&user_id=eq." + id,
  );
  if (!member) return;
  const url = "https://firestore.googleapis.com/v1/projects/" + project +
    "/databases/(default)/documents/memberControls/" +
    encodeURIComponent(member.firebase_uid);
  const headers = {
    Authorization: "Bearer " + result.access_token,
    "Content-Type": "application/json",
  };
  // Read current policy after the remote version so concurrent changes cannot overwrite a newer write.
  for (let i = 0; i < 3; i++) {
    const old = await fetch(url, {
      headers,
      signal: AbortSignal.timeout(4000),
    });
    if (!old.ok && old.status !== 404) throw Error("Mirror read failed");
    const condition = old.ok
      ? "updateTime=" + encodeURIComponent((await old.json()).updateTime)
      : "exists=false";
    const [policy] = await api("/rest/v1/member_controls?member=eq." + id);
    const until = policy?.removed
      ? "9999-12-31T00:00:00Z"
      : policy?.restricted_until ?? "1970-01-01T00:00:00Z";
    const write = await fetch(url + "?currentDocument." + condition, {
      method: "PATCH",
      headers,
      body: JSON.stringify({ fields: { until: { timestampValue: until } } }),
      signal: AbortSignal.timeout(4000),
    });
    if (write.ok) return;
  }
  throw Error("Mirror write failed");
}
