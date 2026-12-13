/// totalWords mới = max(0, current + delta) — không bao giờ âm.
int applyTotalWordsDelta(int current, int delta) {
  final next = current + delta;
  return next < 0 ? 0 : next;
}

/// Delta thay đổi totalWords khi chuyển trạng thái isActive:
/// true→false = −1, false→true = +1, không đổi = 0.
int totalWordsDelta({required bool wasActive, required bool willBeActive}) {
  if (wasActive == willBeActive) return 0;
  return wasActive ? -1 : 1;
}
