import { interview } from "../functions/_shared/interview.ts";
import assert from "node:assert/strict";
Deno.test("mock interview rejects missing consent and confines resume to AI request", async () => {
  const old = globalThis.fetch;
  const key = Deno.env.get("JARVISLABS_API_KEY");
  Deno.env.set("JARVISLABS_API_KEY", "mock");
  const body = {
    op: "practice",
    consent: true,
    round: "Technical",
    company: "Company",
    experience: "2 years",
    designation: "Developer",
    role: "Lead",
    resume: "example qualifications",
    history: [],
  };
  let calls = 0;
  globalThis.fetch = (url, opts) => {
    calls++;
    const request = JSON.parse(String(opts?.body));
    if (String(url).endsWith("reserve_interview")) {
      assert(!JSON.stringify(request).includes(body.resume));
      return Promise.resolve(
        Response.json({ premium: false, left: 800, ticket: "private" }),
      );
    }
    if (JSON.parse(request.messages[1].content).history.length === 8) {
      for (const tag of ["WIN|", "GAP|", "FIX|", "DRILL|"]) {
        assert(request.messages[0].content.includes(tag));
      }
    }
    if (JSON.parse(request.messages[1].content).history.length === 0) {
      assert.match(
        request.messages[0].content,
        /implementation, testing and tradeoffs/,
      );
      assert.match(request.messages[0].content, /concrete scenario/);
    }
    assert.equal(request.max_tokens, 200);
    assert.equal(request.chat_template_kwargs.enable_thinking, false);
    assert.equal(JSON.parse(request.messages[1].content).resume, body.resume);
    return Promise.resolve(
      Response.json({
        choices: [{ message: { content: "How do you debug a timeout?" } }],
      }),
    );
  };
  try {
    for (
      const patch of [{ consent: false }, { history: ["invalid"] }, {
        resume: "x".repeat(5001),
      }, { round: "Other" }]
    ) {
      assert.equal(
        (await interview("student", { ...body, ...patch })).status,
        400,
      );
    }
    assert.equal(calls, 0);
    const output = await (await interview("student", body)).json();
    assert.equal(output.left, 800);
    assert.match(output.text, /timeout/);
    assert.equal(calls, 2);
    assert.equal(
      (await interview("student", { ...body, history: Array(8).fill("turn") }))
        .status,
      200,
    );
    assert.equal(calls, 4);
    assert(!("ticket" in output));
    let released = 0;
    globalThis.fetch = async (url, opts) => {
      if (String(url).endsWith("reserve_interview")) {
        return Response.json({ ticket: "failed" });
      }
      if (String(url).endsWith("release_interview")) {
        assert.deepEqual(JSON.parse(String(opts?.body)), {
          actor: "student",
          reservation: "failed",
        });
        released++;
        return Response.json({ released: true });
      }
      return Response.json({ choices: [{ message: { content: "" } }] });
    };
    assert.equal((await interview("student", body)).status, 502);
    assert.equal(released, 1);
  } finally {
    globalThis.fetch = old;
    if (key === undefined) Deno.env.delete("JARVISLABS_API_KEY");
    else Deno.env.set("JARVISLABS_API_KEY", key);
  }
});
