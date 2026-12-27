import { syncMember } from "./sync.ts";
import { observe } from "../_shared/operations.ts";
import { suspension } from "../_shared/study.ts";
import { api, cors, identity, reply } from "../_shared/firebase.ts";
export async function handler(req: Request) {
  const start = performance.now();
  if (req.method === "OPTIONS") return new Response(null, { headers: cors });
  if (req.method !== "POST") return reply(405);
  const session = await identity(req);
  if (!session) return reply(401);
  const text = await req.text();
  if (text.length > 16000) return reply(413);
  let command;
  try {
    command = JSON.parse(text);
  } catch {
    return reply(400);
  }
  const manage = [
    "syncMember",
    "removeMember",
    "restoreMember",
    "restrictMember",
    "deleteMaterial",
  ].includes(command?.action);
  const review = ["cases", "clip", "decide", "challenge", "publishChallenge"]
    .includes(command?.action);
  if (
    !manage && !review &&
    ![
      "operations",
      "acknowledge",
      "resolve",
      "policy",
      "resetTokens",
      "access",
      "campus",
      "dashboard",
      "thread",
      "grant",
      "revoke",
      "reply",
      "save",
    ]
      .includes(
        command?.action,
      )
  ) return reply(400);
  if (command.action === "save" && command.url) {
    try {
      const u = new URL(command.url);
      if (u.protocol !== "https:" || u.username || u.password) {
        return reply(400);
      }
    } catch {
      return reply(400);
    }
  }
  return observe("Admin", start, async () => {
    try {
      if (command.action === "access") {
        const gate = await api("/rest/v1/rpc/startup_access", "POST", {
          p_uid: session.uid,
          p_email: session.email,
          p_verified: session.verified,
        });
        if (
          gate.access === "admin" &&
          Deno.env.get("XCH_ADMIN_REQUIRE_TOTP") === "true" && !session.totp
        ) return reply(200, { access: "mfa" });
        return reply(200, gate);
      }
      const [link] = await api(
        "/rest/v1/identity_map?select=user_id&firebase_uid=eq." + session.uid,
      );
      if (link) {
        const until = await suspension(link.user_id);
        if (until) {
          return command.action === "access"
            ? reply(200, { access: "suspended", until })
            : reply(403);
        }
      }
      if (["acknowledge", "resolve", "policy"].includes(command.action)) {
        if (!session.verified || !link) return reply(403);
        if (command.action === "policy") {
          if (
            !Number.isSafeInteger(command.revision) ||
            ![
              "ai",
              "checkout",
              "dailyLimit",
              "spend_cents",
              "free_day",
              "free_week",
              "paid_session",
              "paid_week",
            ].includes(command.target)
          ) return reply(400);
          if (
            !["ai", "checkout"].includes(command.target)
              ? (!Number.isSafeInteger(command.limit) || command.limit < 0 ||
                command.limit > 1000000000 ||
                (!["dailyLimit", "spend_cents"].includes(command.target) &&
                  (command.limit < 1 || command.limit > 1000000)))
              : typeof command.enabled !== "boolean"
          ) return reply(400);
        } else if (
          typeof command.target !== "string" ||
          !/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(command.target)
        ) return reply(400);
      }
      if (Deno.env.get("XCH_ADMIN_REQUIRE_TOTP") === "true" && !session.totp) {
        return reply(403);
      }
      const reset = command.action === "resetTokens";
      if (reset && (!link || !session.verified)) return reply(403);
      if (
        reset &&
        (!["session", "both"].includes(command.scope) ||
          typeof command.id !== "string" ||
          !/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(command.id))
      ) return reply(400);
      const result = await api(
        manage
          ? "/rest/v1/rpc/staff_manage"
          : ["operations", "acknowledge", "resolve", "policy"].includes(
              command.action,
            )
          ? "/rest/v1/rpc/ops_control"
          : reset
          ? "/rest/v1/rpc/reset_mentor_usage"
          : "/rest/v1/rpc/staff_console",
        "POST",
        {
          p_uid: session.uid,
          p_email: session.email,
          p_verified: session.verified,
          p_command: review || command.action === "campus" ? { action: "access" } : command,
        },
      );
      if (command.action !== "access" && result.access !== "admin") {
        return reply(403);
      }
      if (command.action === "campus") {
        if (!link || !session.verified) return reply(403);
        if (command.title !== undefined) {
          if (typeof command.title !== "string" ||
            !/^[^\x00-\x1f]{3,80}$/u.test(command.title.trim())) return reply(400);
          await api("/rest/v1/campuses", "POST", { title: command.title.trim() });
        }
        return reply(200, { sites: await api("/rest/v1/campuses?select=title,code&order=title") });
      }
      if (command.action === "operations") {
        result.prepaid = await api("/rest/v1/rpc/prepaid_summary", "POST", {})
          .catch(() => null);
      }
      if (command.action === "dashboard" && result.users?.length) {
        const controls = await api(
          "/rest/v1/member_controls?member=in.(" + result.users.map((u: any) =>
            u.id
          ).join(",") + ")",
        );
        for (const u of result.users) {
          const control = controls.find((r: any) => r.member === u.id);
          if (control?.removed) u.removed = true;
          if (Date.parse(control?.restricted_until) > Date.now()) {
            u.restricted = control.restricted_until;
          }
        }
      }
      if (manage && command.action !== "deleteMaterial") {
        try {
          await syncMember(command.id);
        } catch {
          return reply(200, { access: "admin", syncPending: true });
        }
      }
      if (review) {
        if (!link || result.access !== "admin") return reply(403);
        return reply(
          200,
          await api("/rest/v1/rpc/review_tools", "POST", {
            actor_id: link.user_id,
            cmd: command,
          }),
        );
      }
      return reply(200, result);
    } catch {
      return reply(503);
    }
  });
}
if (import.meta.main) Deno.serve(handler);
