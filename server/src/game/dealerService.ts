export function nextDealerIndex(currentDealerIndex: number, playerCount: number): number {
  if (playerCount <= 0) return 0;
  return (currentDealerIndex + 1) % playerCount;
}
