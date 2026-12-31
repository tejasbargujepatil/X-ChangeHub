import { audioInterview } from "../functions/_shared/audio_interview.ts";
import assert from "node:assert/strict";
Deno.test("audio disabled by default, rejects video, releases failed grants, keeps keys private", async () => {
  const old = fetch;
  const keys = ["XCH_AUDIO_INTERVIEW", "OPENAI_API_KEY"];
  const saved = keys.map((k) => Deno.env.get(k));
  const body = {
    consent: true,
    sdp: "v=0\r\nm=audio 9",
    round: "HR",
    role: "student",
    company: "test",
    experience: "1",
    designation: "tester",
    resume: "",
  };
  try {
    Deno.env.delete(keys[0]);
    assert.equal((await audioInterview("a", body)).status, 503);
    Deno.env.set(keys[0], "true");
    Deno.env.set(keys[1], "private");
    assert.equal(
      (await audioInterview("a", { ...body, sdp: "v=0\nm=video 9" })).status,
      400,
    );
    assert.equal(
      (await audioInterview("a", { ...body, consent: false })).status,
      400,
    );
    let released = 0, fail = true;
    globalThis.fetch = async (url, opts) => {
      if (String(url).endsWith("audio_interview_admit")) {
        if (JSON.parse(String(opts?.body)).release_ticket) released++;
        return Response.json({ ticket: "ticket" });
      }
      const session = JSON.parse(
        String((opts?.body as FormData).get("session")),
      );
      assert(session.audio.input.turn_detection.interrupt_response);
      return fail
        ? new Response("", { status: 500 })
        : new Response("v=0\r\nm=audio 9");
    };
    assert.equal((await audioInterview("a", body)).status, 502);
    assert.equal(released, 1);
    fail = false;
    assert.deepEqual(await (await audioInterview("a", body)).json(), {
      sdp: body.sdp,
    });
  } finally {
    globalThis.fetch = old;
    keys.forEach((k, i) =>
      saved[i] === undefined ? Deno.env.delete(k) : Deno.env.set(k, saved[i]!)
    );
  }
});
