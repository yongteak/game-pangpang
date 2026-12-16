import { readFileSync } from "node:fs";
import test from "node:test";
import assert from "node:assert/strict";
import { PlayerLock } from "../src/playerLock.js";

const scenarios = JSON.parse(readFileSync(new URL("./player_lock_scenarios.json", import.meta.url)));
const FRAME = 1 / 30;

for (const { name, players, steps } of scenarios) {
  test(name, () => {
    const lock = new PlayerLock();
    let now = 0;
    for (const [n, step] of steps.entries()) {
      if (step.releaseGone) lock.releaseGone();
      const frames = Math.max(1, Math.round(step.sec / FRAME));
      let result = [];
      for (let f = 1; f <= frames; f++) {
        now += FRAME;
        const bodies = step.people.map((p) => ({
          who: p.who,
          x: p.x + ((p.toX ?? p.x) - p.x) * (f / frames),
          y: p.y ?? 0.45,
          size: p.size ?? 0.22,
          handsUp: Boolean(p.up),
          overlapped: Boolean(p.overlapped),
        }));
        result = lock.assign(bodies, now, { phase: step.phase, players, aspect: 16 / 9 });
      }
      const got = step.expect.map((_, i) => result.find((r) => r.slotId === i)?.body.who ?? null);
      assert.deepEqual(got, step.expect, `step ${n + 1}`);
      if ("present" in step) assert.equal(lock.partyPresent, step.present, `step ${n + 1} present`);
    }
  });
}
