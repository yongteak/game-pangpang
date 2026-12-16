/**
 * 사람 고정(락인): 보이는 모든 사람을 따로 추적하고, 1P/2P 자리는 그중 한 명에게만 연결합니다.
 * iOS의 PlayerLock.swift와 같은 규칙이며 tests/player_lock_scenarios.json으로 함께 검증합니다.
 * 거리와 크기 단위는 몸통 길이입니다.
 */

// zone: own은 자기 자리 안, side는 어느 자리든 안쪽, any는 화면 어디서나 자리를 얻습니다.
// takeover: 이미 주인이 있는 자리를 만세로 넘겨받을 수 있는 조건
const PHASES = {
  menu: { zone: "any", autoFill: true, takeover: "handsDown", releaseAfter: 1.2 },
  ready: { zone: "own", autoFill: true, takeover: "handsDown", releaseAfter: 1.2 },
  play: { zone: "side", autoFill: false, takeover: "never", releaseAfter: Infinity },
  pause: { zone: "side", autoFill: false, takeover: "gone", releaseAfter: Infinity },
};

const ZONES = {
  1: [[0.2, 0.8]],
  2: [
    [0.08, 0.5],
    [0.5, 0.92],
  ],
};
const ZONE_EXIT_MARGIN = 0.05;

const CLAIM_HOLD_S = 0.6;
const GONE_AFTER_S = 0.5;
const BYSTANDER_TTL_S = 1.0;

const GATE_BASE = 0.6;
const GATE_GROWTH_PER_S = 4;
const GATE_MAX = 2.5;
const SIZE_WEIGHT = 0.5;
const RETURN_MAX_SIZE_LOG = 0.35;
const HELD_BONUS = 0.35;
const PREDICT_MAX_S = 0.3;

const inZone = (track, [lo, hi], margin) => track.x >= lo - margin && track.x <= hi + margin;
const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));

export class PlayerLock {
  constructor() {
    this.tracks = [];
    this.slots = [null, null];
    this.nextId = 1;
    this.lastTime = null;
    this.phase = null;
  }

  /** 자리 주인이 한 명 이상이고 모두 지금 보이는지 */
  get partyPresent() {
    const held = this.slots.filter(Boolean);
    return held.length > 0 && held.every((t) => t.body);
  }

  /** 보호자가 직접 이어하기를 누르면 떠난 사람의 자리를 비웁니다. */
  releaseGone() {
    this.slots = this.slots.map((t) => (t && this.lastTime - t.lastSeen > GONE_AFTER_S ? null : t));
  }

  /** 자리 주인과 얼마나 가까운지. 겹친 사람 중 주인을 남기는 데 씁니다. */
  affinity(body, now, aspect) {
    return Math.min(...this.slots.map((t) => (t ? this.cost(t, body, now, aspect) : Infinity)));
  }

  cost(track, body, now, aspect) {
    const gap = now - track.lastSeen;
    const lead = Math.min(gap, PREDICT_MAX_S);
    const dx = (body.x - track.x - track.vx * lead) * aspect;
    const dy = body.y - track.y - track.vy * lead;
    const dist = Math.hypot(dx, dy) / track.size;
    const sizeLog = Math.abs(Math.log(body.size / track.size));
    const gate = Math.min(GATE_BASE + GATE_GROWTH_PER_S * gap, GATE_MAX);
    if (dist > gate) return Infinity;
    if (gap > GONE_AFTER_S && (body.overlapped || sizeLog > RETURN_MAX_SIZE_LOG)) return Infinity;
    return dist + SIZE_WEIGHT * sizeLog;
  }

  /**
   * @param bodies [{ x, y, size, handsUp, overlapped }] 화면 비율 0~1 좌표의 어깨 중심과 몸통 길이
   * @returns [{ slotId, trackId, body }] 지금 보이는 자리 주인만
   */
  assign(bodies, now, { phase, players, aspect }) {
    const policy = PHASES[phase];
    const dt = this.lastTime === null ? 0 : clamp(now - this.lastTime, 0, 0.1);
    this.lastTime = now;
    for (let i = players; i < this.slots.length; i++) this.slots[i] = null;

    // 단계가 바뀌기 전부터 들고 있던 손은 만세로 치지 않습니다.
    if (phase !== this.phase) {
      this.phase = phase;
      for (const t of this.tracks) {
        t.mustLower = t.upTime > 0;
        t.upTime = 0;
      }
    }

    this.matchTracks(bodies, now, dt, aspect);
    this.releaseSlots(policy, players, now);
    this.tracks = this.tracks.filter((t) => this.slots.includes(t) || now - t.lastSeen <= BYSTANDER_TTL_S);
    const zones = ZONES[players];
    for (let i = 0; i < players; i++) this.claimSlot(i, policy, policy.zone === "any" ? [[0, 1]] : [zones[i]], now);
    if (policy.zone === "side") {
      for (let i = 0; i < players; i++) this.claimSlot(i, policy, zones, now);
    }

    return this.slots.flatMap((t, slotId) => (t?.body ? [{ slotId, trackId: t.id, body: t.body }] : []));
  }

  matchTracks(bodies, now, dt, aspect) {
    const pairs = [];
    for (const track of this.tracks) {
      track.body = null;
      const bonus = this.slots.includes(track) ? HELD_BONUS : 0;
      for (const body of bodies) {
        const cost = this.cost(track, body, now, aspect);
        if (cost < Infinity) pairs.push({ track, body, cost: cost - bonus });
      }
    }
    pairs.sort((a, b) => a.cost - b.cost);

    const taken = new Set();
    for (const { track, body } of pairs) {
      if (track.body || taken.has(body)) continue;
      taken.add(body);
      this.follow(track, body, now, dt);
    }
    for (const body of bodies) {
      if (taken.has(body)) continue;
      const { x, y, size } = body;
      this.tracks.push({ id: this.nextId++, x, y, size, vx: 0, vy: 0, lastSeen: now, upTime: 0, mustLower: false, body });
    }
  }

  follow(track, body, now, dt) {
    const gap = now - track.lastSeen;
    if (gap > PREDICT_MAX_S) {
      track.vx = 0;
      track.vy = 0;
    } else if (gap > 0) {
      track.vx += ((body.x - track.x) / gap - track.vx) * 0.4;
      track.vy += ((body.y - track.y) / gap - track.vy) * 0.4;
    }
    track.x = body.x;
    track.y = body.y;
    track.size += (body.size - track.size) * 0.15;
    track.lastSeen = now;
    if (!body.handsUp) track.mustLower = false;
    const raised = body.handsUp && !track.mustLower;
    track.upTime = raised ? Math.min(track.upTime + dt, 1) : Math.max(0, track.upTime - dt * 3);
    track.body = body;
  }

  releaseSlots(policy, players, now) {
    for (let i = 0; i < players; i++) {
      const t = this.slots[i];
      if (!t) continue;
      const leftZone = policy.zone === "own" && !inZone(t, ZONES[players][i], ZONE_EXIT_MARGIN);
      if (leftZone || now - t.lastSeen > policy.releaseAfter) this.slots[i] = null;
    }
  }

  claimSlot(i, policy, zones, now) {
    const holder = this.slots[i];
    if (holder && !this.canTakeOver(holder, policy, now)) return;

    const free = this.tracks.filter(
      (t) =>
        t.body && !t.body.overlapped && !this.slots.includes(t) && zones.some((z) => inZone(t, z, 0))
    );
    const raised = free.filter((t) => t.upTime >= CLAIM_HOLD_S);
    const pool = raised.length || holder || !policy.autoFill ? raised : free;
    if (pool.length) this.slots[i] = pool.reduce((a, b) => (b.size > a.size ? b : a));
  }

  canTakeOver(holder, policy, now) {
    if (policy.takeover === "never") return false;
    if (now - holder.lastSeen > GONE_AFTER_S) return true;
    return policy.takeover === "handsDown" && Boolean(holder.body) && !holder.body.handsUp && holder.upTime <= 0;
  }
}
