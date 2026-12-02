/// 크리스마스 한정 판매·출석 기간. 날짜는 한국 시간으로 정한다 (기기 시간대와 상관없이 같은 순간에 열리고 닫힌다).
/// 서버(supabase/migrations/20261201000000_xmas_season.sql)도 같은 기간을 지킨다. 바꾸면 둘 다 바꾼다.
class XmasSeason {
  /// 2026-12-10 00:00 (한국)
  static final start = DateTime.utc(2026, 12, 9, 15);

  /// 2027-01-11 00:00 (한국). 이 순간부터 판매가 끝난다 → 1월 10일까지 판다.
  static final end = DateTime.utc(2027, 1, 10, 15);

  /// 출석 보상 (기간 중 하루 한 번, 루틴을 하나라도 체크한 날)
  static const bonusCoins = 20;

  /// 마감 알림을 띄우는 남은 날 수
  static const lastCallDays = 3;

  static bool isOn(DateTime now) => !now.isBefore(start) && now.isBefore(end);

  /// 마감일(1월 10일)까지 남은 날. 1월 10일 당일이면 0.
  static int daysLeft(DateTime now) {
    final k = now.toUtc().add(const Duration(hours: 9));
    return DateTime.utc(2027, 1, 10).difference(DateTime.utc(k.year, k.month, k.day)).inDays;
  }

  /// 시작(12월 10일)까지 남은 날. 12월 10일 당일이면 0.
  static int daysToStart(DateTime now) {
    final k = now.toUtc().add(const Duration(hours: 9));
    return DateTime.utc(2026, 12, 10).difference(DateTime.utc(k.year, k.month, k.day)).inDays;
  }

  /// 사전 알림: 12/3~12/4 는 'xmas_soon7', 12/5~12/6 은 'xmas_soon5', 12/7~12/9 는 'xmas_soon3'. 그 밖엔 null.
  static String? soonNotice(DateTime now) {
    if (!now.isBefore(start)) return null;
    final d = daysToStart(now);
    return d <= 3 ? 'xmas_soon3' : d <= 5 ? 'xmas_soon5' : d <= 7 ? 'xmas_soon7' : null;
  }

  static bool isLastCall(DateTime now) => isOn(now) && daysLeft(now) <= lastCallDays;

  /// 상점 띠·팝업에 쓰는 남은 기간 글
  static String dDay(DateTime now) {
    final d = daysLeft(now);
    return d <= 0 ? '오늘 마감' : 'D-$d';
  }
}
