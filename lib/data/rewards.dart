/// 보상 규칙 (manyfast 정책 PL-BBQESH).
/// 수치는 정책에서 바뀌면 여기만 고친다.
class RewardRules {
  /// 하루 보상을 받는 달성률 기준. (PL-BBQESH: 70% 이상)
  static const threshold = 0.7;
  static const baseXp = 20;
  static const baseCoins = 10;
  static const perfectBonusXp = 10;
  static const perfectBonusCoins = 5;
  static const levelUpCoins = 20;

  /// 다음 레벨까지 필요한 경험치. 2026-12-10 에 `레벨 × 50` → `20 + 레벨 × 25` 로 낮췄다 (Lv10까지 2250 → 1305).
  /// 서버 _add_xp (supabase/migrations/20261210000000_growth.sql) 와 같아야 한다.
  static int xpToNext(int level) => 20 + level * 25;
}

/// 광고 보상 규칙. 광고를 끝까지 보면 코인을 받는다 (경험치는 주지 않는다).
/// 서버(claim_ad_reward)도 같은 값으로 지급하고 하루 횟수를 지킨다.
class AdRules {
  /// 하루에 볼 수 있는 횟수
  static const perDay = 5;

  /// 한 번 볼 때 받는 코인. 다섯 번 다 보면 100코인이다 (2026-12-10 에 10 → 20).
  /// 서버 claim_ad_reward (supabase/migrations/20261210000000_growth.sql) 와 같아야 한다.
  static const coins = 20;
}

class DailyReward {
  const DailyReward({
    required this.xp,
    required this.coins,
    required this.perfect,
    required this.levelsGained,
    required this.newLevel,
  });
  final int xp;
  final int coins;
  final bool perfect;
  final int levelsGained;
  final int newLevel;

  bool get leveledUp => levelsGained > 0;
}

/// 달성률로 하루 보상을 계산한다. 기준 미달이면 null.
({int xp, int coins, bool perfect})? rewardFor(double rate) {
  if (rate < RewardRules.threshold) return null;
  final perfect = rate >= 1.0;
  return (
    xp: RewardRules.baseXp + (perfect ? RewardRules.perfectBonusXp : 0),
    coins: RewardRules.baseCoins + (perfect ? RewardRules.perfectBonusCoins : 0),
    perfect: perfect,
  );
}

/// 경험치를 더하고 레벨업을 처리한 결과.
({int level, int xp, int levelsGained}) addXp(int level, int xp, int gained) {
  var l = level;
  var x = xp + gained;
  var ups = 0;
  while (x >= RewardRules.xpToNext(l)) {
    x -= RewardRules.xpToNext(l);
    l++;
    ups++;
  }
  return (level: l, xp: x, levelsGained: ups);
}
