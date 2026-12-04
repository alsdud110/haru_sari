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

  var percent: Int { total == 0 ? 0 : done * 100 / total }
  var title: String { signedIn ? "\(name)의 오늘" : "하루살이" }
  var message: String {
    if !signedIn { return "앱에서 오늘을 시작해요" }
    return fresh ? line : "새 하루가 시작됐어요"
  }
  var showsProgress: Bool { signedIn && fresh && total > 0 }

  static func read(at date: Date) -> DayEntry {
    let d = UserDefaults(suiteName: appGroup)
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.locale = Locale(identifier: "ko_KR")
    let fresh = d?.string(forKey: "date") == f.string(from: date)
    let image = d?.string(forKey: "minimi").flatMap { UIImage(contentsOfFile: $0) }
    return DayEntry(
      date: date,
      signedIn: d?.bool(forKey: "signedIn") ?? false,
      fresh: fresh,
      name: d?.string(forKey: "name") ?? "나",
      done: fresh ? (d?.integer(forKey: "done") ?? 0) : 0,
      total: fresh ? (d?.integer(forKey: "total") ?? 0) : 0,
      line: d?.string(forKey: "line") ?? "",
      minimi: image)
  }

  static let preview = DayEntry(
    date: Date(), signedIn: true, fresh: true, name: "하루", done: 2, total: 3, line: "1개 남았어요", minimi: nil)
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
    completion(Timeline(entries: [.read(at: now), .read(at: midnight)], policy: .after(midnight)))
  }
}

struct ProgressBar: View {
  let value: Double
  var body: some View {
    GeometryReader { g in
      ZStack(alignment: .leading) {
        Capsule().fill(Color.sunsetSoft)
        Capsule().fill(Color.sunset).frame(width: max(8, g.size.width * value))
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

struct HaruWidgetView: View {
  @Environment(\.widgetFamily) var family
  let entry: DayEntry

  var body: some View {
    Group {
      if family == .systemSmall { small } else { medium }
    }
    .widgetBackground(Color.paper)
  }

  private var header: some View {
    HStack(alignment: .firstTextBaseline) {
      Text(entry.title).font(.system(size: 12, weight: .medium)).foregroundColor(.muted).lineLimit(1)
      Spacer(minLength: 4)
      if entry.showsProgress {
        Text("\(entry.percent)%").font(.system(size: 20, weight: .heavy)).foregroundColor(.sunsetInk)
      }
    }
  }

  private var small: some View {
    VStack(alignment: .leading, spacing: 6) {
      header
      MinimiImage(image: entry.minimi).frame(maxWidth: .infinity, maxHeight: .infinity)
      if entry.showsProgress { ProgressBar(value: Double(entry.percent) / 100) }
      Text(entry.message).font(.system(size: 12, weight: .bold)).foregroundColor(.ink).lineLimit(1)
        .minimumScaleFactor(0.8)
    }
  }

  private var medium: some View {
    HStack(spacing: 14) {
      MinimiImage(image: entry.minimi).frame(width: 74)
      VStack(alignment: .leading, spacing: 8) {
        header
        if entry.showsProgress { ProgressBar(value: Double(entry.percent) / 100) }
        Text(entry.message).font(.system(size: 16, weight: .bold)).foregroundColor(.ink).lineLimit(2)
        if entry.showsProgress {
          Text("\(entry.done) / \(entry.total) 완료").font(.system(size: 12)).foregroundColor(.muted)
        }
      }
    }
  }
}

private extension View {
  /// iOS 17 부터는 배경을 따로 알려 줘야 여백까지 칠해진다
  @ViewBuilder func widgetBackground(_ color: Color) -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      containerBackground(for: .widget) { color }
    } else {
      padding().background(color)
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
