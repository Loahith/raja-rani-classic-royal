export class TimerService {
  private readonly timers = new Map<string, NodeJS.Timeout>();

  startTimer(roomCode: string, durationSeconds: number, onTimeout: () => void): {
    startedAt: number;
    deadlineAt: number;
  } {
    this.clearTimer(roomCode);
    const startedAt = Date.now();
    const deadlineAt = startedAt + durationSeconds * 1000;

    const handle = setTimeout(() => {
      this.timers.delete(roomCode);
      onTimeout();
    }, durationSeconds * 1000);
    handle.unref?.();

    this.timers.set(roomCode, handle);
    return { startedAt, deadlineAt };
  }

  clearTimer(roomCode: string): void {
    const existing = this.timers.get(roomCode);
    if (existing) {
      clearTimeout(existing);
      this.timers.delete(roomCode);
    }
  }

  clearAll(): void {
    for (const handle of this.timers.values()) {
      clearTimeout(handle);
    }
    this.timers.clear();
  }
}
