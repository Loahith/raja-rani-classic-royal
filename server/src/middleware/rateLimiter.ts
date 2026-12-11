export interface RateLimitRule {
  windowMs: number;
  maxRequests: number;
}

export class SlidingWindowRateLimiter {
  private readonly buckets = new Map<string, number[]>();

  checkAndConsume(key: string, rule: RateLimitRule, now: number = Date.now()): {
    allowed: boolean;
    retryAfterMs: number;
  } {
    const windowStart = now - rule.windowMs;
    const timestamps = this.buckets.get(key) ?? [];
    const recent = timestamps.filter((ts) => ts > windowStart);

    if (recent.length >= rule.maxRequests) {
      this.buckets.set(key, recent);
      const oldest = recent[0] ?? now;
      return {
        allowed: false,
        retryAfterMs: Math.max(0, oldest + rule.windowMs - now),
      };
    }

    recent.push(now);
    this.buckets.set(key, recent);
    return { allowed: true, retryAfterMs: 0 };
  }

  reset(key?: string): void {
    if (key) {
      this.buckets.delete(key);
    } else {
      this.buckets.clear();
    }
  }
}
