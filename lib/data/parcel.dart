// 아침 택배 (supabase/migrations/20261214000000_morning_parcel.sql).
//
// 하루 한 상자가 문 앞에 온다. 며칠 안 와도 쌓이지 않고, 놓친 날을 세지 않는다.
// 상자 내용은 서버가 정한다. 앱은 언제 상자를 보여 줄지만 정한다.

/// 지금 문 앞 상태
enum ParcelView {
  /// 보여 줄 것이 없다 (서버에 붙지 않음, 새벽 [ParcelRules.readyHour]시 전)
  none,

  /// 가입한 날: "내일 아침, 첫 택배가 와요"
  firstDay,

  /// 상자가 와 있다
  ready,

  /// 오늘 상자는 열었다
  opened,
}

class ParcelRules {
  ParcelRules._();

  /// 기기 시각으로 이 시가 지나야 그날 상자가 온다 (자정에 바로 오면 '아침' 택배 같지 않다)
  static const readyHour = 5;

  /// [days]: 기록이 있는 날들 (yyyy-MM-dd). 가장 이른 날이 오늘이면 가입한 날로 본다.
  /// [heldDay]: 서버가 "아직 이르다"고 답한 날 (기기 날짜와 서버의 가입일이 어긋날 때).
  static ParcelView viewOf({
    required DateTime now,
    required String todayKey,
    required String? parcelDay,
    required Iterable<String> days,
    String? heldDay,
  }) {
    if (parcelDay == todayKey) return ParcelView.opened;
    final first = days.isEmpty ? todayKey : days.reduce((a, b) => a.compareTo(b) <= 0 ? a : b);
    if (first.compareTo(todayKey) >= 0 || heldDay == todayKey) return ParcelView.firstDay;
    if (now.hour < readyHour) return ParcelView.none;
    return ParcelView.ready;
  }
}
