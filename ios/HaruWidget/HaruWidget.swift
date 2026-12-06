import SwiftUI
import WidgetKit

// 바탕화면 위젯: 오늘 달성률과 미니미. 값은 앱이 lib/data/home_widgets.dart 에서 App Group 으로 넘긴다.

private let appGroup = "group.com.harusari.app"

private extension Color {
  static let paper = Color(red: 0xF7 / 255, green: 0xF0 / 255, blue: 0xE6 / 255)
  static let ink = Color(red: 0x3B / 255, green: 0x31 / 255, blue: 0x29 / 255)
  static let muted = Color(red: 0x7B / 255, green: 0x72 / 255, blue: 0x66 / 255)
  static let sunset = Color(red: 0xE0 / 255, green: 0x8A / 255, blue: 0x5B / 255)
  static let sunsetInk = Color(red: 0xA8 / 255, green: 0x55 / 255, blue: 0x2B / 255)
  static let sunsetSoft = Color(red: 0xF8 / 255, green: 0xDC / 255, blue: 0xCB / 255)
  // 크리스마스 기간
  static let pine = Color(red: 0x2F / 255, green: 0x4B / 255, blue: 0x3C / 255)
  static let pineSoft = Color(red: 0x4A / 255, green: 0x6B / 255, blue: 0x59 / 255)
  static let frost = Color(red: 0xCF / 255, green: 0xE0 / 255, blue: 0xD3 / 255)
  static let cream = Color(red: 0xFF / 255, green: 0xF8 / 255, blue: 0xEE / 255)
  static let gold = Color(red: 0xF4 / 255, green: 0xC9 / 255, blue: 0x5D / 255)
  static let berry = Color(red: 0xE5 / 255, green: 0x53 / 255, blue: 0x4B / 255)
}

struct DayEntry: TimelineEntry {
  let date: Date
  let signedIn: Bool
  let fresh: Bool  // 저장된 값이 오늘 것인지 (자정을 넘기면 새 하루로 보여 준다)
  let name: String
  let done: Int
  let total: Int
  let line: String
  let minimi: UIImage?
  let xmas: Bool  // 크리스마스 상점 기간 (앱이 넘긴 시각 사이)
  let xmasDaysLeft: Int  // 마감일(1월 10일)까지 남은 날. 당일이면 0

  var percent: Int { total == 0 ? 0 : done * 100 / total }
  var title: String { signedIn ? "\(name)의 오늘" : "하루살이" }
  var message: String {
    if !signedIn { return "앱에서 오늘을 시작해요" }
    return fresh ? line : "새 하루가 시작됐어요"
  }
  var shopLine: String { xmasDaysLeft <= 0 ? "크리스마스 상점 오늘 마감" : "크리스마스 상점 D-\(xmasDaysLeft)" }
  var showsProgress: Bool { signedIn && fresh && total > 0 }

  static func read(at date: Date) -> DayEntry {
    let d = UserDefaults(suiteName: appGroup)
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.locale = Locale(identifier: "ko_KR")
    let fresh = d?.string(forKey: "date") == f.string(from: date)
    let image = d?.string(forKey: "minimi").flatMap { UIImage(contentsOfFile: $0) }
    let (start, end) = xmasWindow()
    let xmas = start.map { date >= $0 } == true && end.map { date < $0 } == true
    // 끝 시각(1월 11일 0시, 한국)까지 남은 시간을 올림한 날 수 - 1 = 1월 10일까지 남은 날
    let left = end.map { Int(ceil($0.timeIntervalSince(date) / 86_400)) - 1 } ?? 0
    return DayEntry(
      date: date,
      signedIn: d?.bool(forKey: "signedIn") ?? false,
      fresh: fresh,
      name: d?.string(forKey: "name") ?? "나",
      done: fresh ? (d?.integer(forKey: "done") ?? 0) : 0,
      total: fresh ? (d?.integer(forKey: "total") ?? 0) : 0,
      line: d?.string(forKey: "line") ?? "",
      minimi: image,
      xmas: xmas,
      xmasDaysLeft: left)
  }

  /// 앱이 넘긴 크리스마스 기간 (밀리초). 없으면 nil
  static func xmasWindow() -> (Date?, Date?) {
    let d = UserDefaults(suiteName: appGroup)
    func at(_ k: String) -> Date? {
      guard let ms = d?.object(forKey: k) as? NSNumber else { return nil }
      return Date(timeIntervalSince1970: ms.doubleValue / 1000)
    }
    return (at("xmasStart"), at("xmasEnd"))
  }

  static let preview = DayEntry(
    date: Date(), signedIn: true, fresh: true, name: "하루", done: 2, total: 3, line: "1개 남았어요", minimi: nil,
    xmas: false, xmasDaysLeft: 0)
}

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> DayEntry { .preview }

  func getSnapshot(in context: Context, completion: @escaping (DayEntry) -> Void) {
    completion(context.isPreview ? .preview : .read(at: Date()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<DayEntry>) -> Void) {
    // 지금 한 장, 자정에 "새 하루" 한 장. 그 사이에는 앱이 값을 바꿀 때마다 다시 그린다
    let now = Date()
    let midnight = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400))
    // 크리스마스 기간이 시작·끝나는 순간에도 한 장씩 (한국 밖 시간대면 자정과 다르다)
    let (start, end) = DayEntry.xmasWindow()
    let edges = [start, end].compactMap { $0 }.filter { $0 > now && $0 < midnight }
    let times = ([now, midnight] + edges).sorted()
    completion(Timeline(entries: times.map { .read(at: $0) }, policy: .after(midnight)))
  }
}

struct ProgressBar: View {
  let value: Double
  var xmas = false
  var body: some View {
    GeometryReader { g in
      ZStack(alignment: .leading) {
        Capsule().fill(xmas ? Color.pineSoft : Color.sunsetSoft)
        Capsule().fill(xmas ? Color.berry : Color.sunset).frame(width: max(8, g.size.width * value))
      }
    }
    .frame(height: 8)
  }
}

struct MinimiImage: View {
  let image: UIImage?
  var body: some View {
    if let image {
      Image(uiImage: image).interpolation(.none).resizable().scaledToFit()
    } else {
      // 위젯 고르기 미리보기·앱을 아직 안 열었을 때: 기본 미니미
      Image(uiImage: UIImage(named: "minimi_default") ?? UIImage()).interpolation(.none).resizable().scaledToFit()
    }
  }
}

/// 픽셀 눈송이 (늘 같은 자리. 위젯은 움직이지 않는다)
struct Snow: View {
  var body: some View {
    Canvas { ctx, size in
      var seed: UInt32 = 7
      func next() -> CGFloat {
        seed = seed &* 1_103_515_245 &+ 12_345
        return CGFloat((seed >> 8) & 0xFFFF) / 65_535
      }
      for _ in 0..<26 {
        let x = next() * size.width, y = next() * size.height
        let big = next() > 0.7
        let a = big ? 0.5 : 0.28  // 글자 뒤에서도 읽히게 옅게
        let u: CGFloat = 2
        if big {  // 십자 모양
          for (dx, dy) in [(0, -1), (-1, 0), (0, 0), (1, 0), (0, 1)] {
            ctx.fill(Path(CGRect(x: x + CGFloat(dx) * u, y: y + CGFloat(dy) * u, width: u, height: u)), with: .color(.white.opacity(a)))
          }
        } else {
          ctx.fill(Path(CGRect(x: x, y: y, width: u, height: u)), with: .color(.white.opacity(a)))
        }
      }
    }
  }
}

struct XmasTree: View {
  var body: some View {
    Image(uiImage: UIImage(named: "xmas_tree") ?? UIImage()).interpolation(.none).resizable().scaledToFit()
  }
}

struct HaruWidgetView: View {
  @Environment(\.widgetFamily) var family
  let entry: DayEntry

  var body: some View {
    Group {
      if family == .systemSmall { small } else { medium }
    }
    .widgetBackground(entry.xmas ? AnyView(ZStack { Color.pine; Snow() }) : AnyView(Color.paper))
  }

  private var muted: Color { entry.xmas ? .frost : .muted }
  private var ink: Color { entry.xmas ? .cream : .ink }

  /// 미니미 (크리스마스엔 옆에 트리). 미니미 크기는 평소와 같게 두고 트리만 옆에 붙인다
  private var figure: some View {
    GeometryReader { g in
      let h = family == .systemSmall ? g.size.height : min(g.size.height, 111)
      HStack(alignment: .bottom, spacing: 4) {
        MinimiImage(image: entry.minimi).frame(width: h / 1.5, height: h)
        if entry.xmas { XmasTree().frame(width: h * 0.8 * 64 / 136, height: h * 0.8) }
      }
      .frame(width: g.size.width, height: g.size.height)
    }
  }

  private var header: some View {
    HStack(alignment: .firstTextBaseline) {
      Text(entry.title).font(.system(size: 12, weight: .medium)).foregroundColor(muted).lineLimit(1)
      Spacer(minLength: 4)
      if entry.showsProgress {
        Text("\(entry.percent)%").font(.system(size: 20, weight: .heavy)).foregroundColor(entry.xmas ? .gold : .sunsetInk)
      }
    }
  }

  private var small: some View {
    VStack(alignment: .leading, spacing: 6) {
      header
      figure.frame(maxWidth: .infinity, maxHeight: .infinity)
      if entry.showsProgress { ProgressBar(value: Double(entry.percent) / 100, xmas: entry.xmas) }
      Text(entry.message).font(.system(size: 12, weight: .bold)).foregroundColor(ink).lineLimit(1)
        .minimumScaleFactor(0.8)
    }
  }

  private var medium: some View {
    HStack(spacing: 14) {
      figure.frame(width: entry.xmas ? 116 : 74)
      VStack(alignment: .leading, spacing: 8) {
        header
        if entry.showsProgress { ProgressBar(value: Double(entry.percent) / 100, xmas: entry.xmas) }
        Text(entry.message).font(.system(size: 16, weight: .bold)).foregroundColor(ink).lineLimit(2)
        if entry.xmas {
          Text(entry.shopLine).font(.system(size: 12, weight: .bold)).foregroundColor(.gold)
        } else if entry.showsProgress {
          Text("\(entry.done) / \(entry.total) 완료").font(.system(size: 12)).foregroundColor(muted)
        }
      }
    }
  }
}

private extension View {
  /// iOS 17 부터는 배경을 따로 알려 줘야 여백까지 칠해진다
  @ViewBuilder func widgetBackground(_ bg: some View) -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      containerBackground(for: .widget) { bg }
    } else {
      padding().background(bg)
    }
  }
}

@main
struct HaruWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "HaruWidget", provider: Provider()) { entry in
      HaruWidgetView(entry: entry)
    }
    .configurationDisplayName("하루살이")
    .description("오늘 달성률과 내 미니미")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}
