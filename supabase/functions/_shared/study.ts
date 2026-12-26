import { api } from "./firebase.ts";
export const tools = (member_id: string, cmd: object) =>
  api("/rest/v1/rpc/study_tools", "POST", { member_id, cmd });
export async function suspension(id: string) {
  const [status, [limit]] = await Promise.all([
    tools(id, { action: "status" }),
    api("/rest/v1/member_controls?member=eq." + id),
  ]);
  if (limit?.removed) return "9999-12-31T00:00:00Z";
  return Date.parse(limit?.restricted_until) >
      Math.max(Date.now(), Date.parse(status.until) || 0)
    ? limit.restricted_until
    : status.until;
}
