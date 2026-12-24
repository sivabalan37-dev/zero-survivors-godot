import test from "node:test";
import assert from "node:assert/strict";
import { verifyTotpCode } from "../src/index.js";

test("TOTP verification accepts the RFC 6238 SHA-1 test vector in six-digit form", async () => {
  // RFC 6238 test secret; at 59 seconds the 8-digit value is 94287082.
  assert.equal(await verifyTotpCode("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ", "287082", 59000), true);
});

test("TOTP verification rejects wrong, malformed, and short secrets", async () => {
  assert.equal(await verifyTotpCode("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ", "000000", 59000), false);
  assert.equal(await verifyTotpCode("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ", "28708x", 59000), false);
  assert.equal(await verifyTotpCode("ABC", "287082", 59000), false);
});
