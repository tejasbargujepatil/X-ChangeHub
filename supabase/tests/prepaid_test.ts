import { paidOrder, validPlay } from "../functions/_shared/prepaid.ts";
Deno.test("Play requires a paid single-unit purchase bound to the member", () => {
  const p = {
    purchaseState: 0,
    orderId: "GPA.123456",
    regionCode: "IN",
    obfuscatedExternalAccountId: "account",
  };
  if (!validPlay(p, "account") || validPlay(p, "other")) {
    throw Error("account binding");
  }
  for (
    const patch of [
      { purchaseState: 2 },
      { purchaseState: 1 },
      { purchaseType: 0 },
      { purchaseType: 1 },
      { quantity: 2 },
      { regionCode: "US" },
    ]
  ) {
    if (validPlay({ ...p, ...patch }, "account")) {
      throw Error("invalid purchase");
    }
  }
});
Deno.test("Razorpay requires a fully paid INR order", () => {
  const p = {
    id: "order_123",
    status: "paid",
    amount: 29900,
    amount_paid: 29900,
    currency: "INR",
  };
  if (!paidOrder(p, p.id) || paidOrder(p, "order_other")) {
    throw Error("order binding");
  }
  for (
    const patch of [{ status: "attempted" }, { amount_paid: 299 }, {
      amount: 100,
    }, { currency: "USD" }]
  ) {
    if (paidOrder({ ...p, ...patch }, p.id)) throw Error("invalid order");
  }
});
