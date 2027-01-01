// ودجت الشاشة الرئيسية (مقاس كبير) لتطبيق مصاحف القراءات العشر.
//
// يعرض: أكمل القراءة (مع شريط تقدّم الختمة)، الورد، الإجازة، آخر متن
// وبابه، والروايات المثبّتة، والتاريخ الهجري. كل قسم قابل للنقر ويفتح
// التطبيق على نفس المكان بالظبط عبر رابط mushaf://open.
// البيانات يقرأها من مخزن مجموعة التطبيقات المشتركة App Group الذي
// يكتب فيه التطبيق عبر حزمة home_widget.

import SwiftUI
import WidgetKit

private let widgetGroupId = "group.com.yousef.mushaf.trial"

private struct PinnedItem: Decodable {
  let id: String
  let title: String
  let page: Int
}

private struct MushafWidgetEntry: TimelineEntry {
  let date: Date
  let lastBookId: String?
  let lastBookTitle: String?
  let lastPage: Int?
  let lastTotal: Int?
  let wirdTitle: String?
  let wirdPage: Int?
  let wirdBookId: String?
  let ijazahTitle: String?
  let ijazahPage: Int?
  let ijazahBookId: String?
  let lastMatnTitle: String?
  let lastMatnPage: Int?
  let lastMatnId: String?
  let lastChapterTitle: String?
  let pinned: [PinnedItem]
}

private struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> MushafWidgetEntry {
    MushafWidgetEntry(
      date: Date(),
      lastBookId: "warsh",
      lastBookTitle: "ورش عن نافع",
      lastPage: 120,
      lastTotal: 604,
      wirdTitle: "ورش عن نافع",
      wirdPage: 120,
      wirdBookId: "warsh",
      ijazahTitle: nil,
      ijazahPage: nil,
      ijazahBookId: nil,
      lastMatnTitle: "متن الشاطبية",
      lastMatnPage: 16,
      lastMatnId: "shatibiyyah",
      lastChapterTitle: "باب الاستعاذة",
      pinned: [PinnedItem(id: "warsh", title: "ورش عن نافع", page: 120)]
    )
  }

  func getSnapshot(in context: Context, completion: @escaping (MushafWidgetEntry) -> Void) {
    completion(loadEntry())
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<MushafWidgetEntry>) -> Void) {
    let entry = loadEntry()
    let timeline = Timeline(
      entries: [entry],
      policy: .after(Date().addingTimeInterval(30 * 60))
    )
    completion(timeline)
  }

  private func loadEntry() -> MushafWidgetEntry {
    let data = UserDefaults(suiteName: widgetGroupId)
    var pinned: [PinnedItem] = []
    if let json = data?.string(forKey: "pinned_json"),
      let jsonData = json.data(using: .utf8)
    {
      pinned = (try? JSONDecoder().decode([PinnedItem].self, from: jsonData)) ?? []
    }
    return MushafWidgetEntry(
      date: Date(),
      lastBookId: data?.string(forKey: "last_book_id"),
      lastBookTitle: data?.string(forKey: "last_book_title"),
      lastPage: data?.object(forKey: "last_page") as? Int,
      lastTotal: data?.object(forKey: "last_total") as? Int,
      wirdTitle: data?.string(forKey: "wird_book_title"),
      wirdPage: data?.object(forKey: "wird_page") as? Int,
      wirdBookId: data?.string(forKey: "wird_book_id"),
      ijazahTitle: data?.string(forKey: "ijazah_book_title"),
      ijazahPage: data?.object(forKey: "ijazah_page") as? Int,
      ijazahBookId: data?.string(forKey: "ijazah_book_id"),
      lastMatnTitle: data?.string(forKey: "last_matn_title"),
      lastMatnPage: data?.object(forKey: "last_matn_page") as? Int,
      lastMatnId: data?.string(forKey: "last_matn_id"),
      lastChapterTitle: data?.string(forKey: "last_chapter_title"),
      pinned: pinned
    )
  }
}

private func hijriDateString(_ date: Date) -> String {
  let formatter = DateFormatter()
  formatter.calendar = Calendar(identifier: .islamicUmmAlQura)
  formatter.locale = Locale(identifier: "ar")
  formatter.dateFormat = "d MMMM yyyy"
  return formatter.string(from: date) + " هـ"
}

private func openURL(bookId: String, page: Int) -> URL {
  URL(string: "mushaf://open?book=\(bookId)&page=\(page)")!
}

private struct MushafWidgetView: View {
  var entry: MushafWidgetEntry

  var body: some View {
    VStack(alignment: .trailing, spacing: 10) {
      // الترويسة: اسم التطبيق + التاريخ الهجري.
      HStack {
        Text(hijriDateString(entry.date))
          .font(.caption)
          .foregroundColor(.secondary)
        Spacer()
        Text("مصاحف القراءات العشر")
          .font(.headline)
          .bold()
      }

      // أكمل القراءة مع شريط تقدّم الختمة.
      if let bookId = entry.lastBookId,
        let title = entry.lastBookTitle,
        let page = entry.lastPage, page > 0
      {
        Link(destination: openURL(bookId: bookId, page: page)) {
          VStack(alignment: .trailing, spacing: 4) {
            HStack {
              Text(title)
                .font(.subheadline)
              Spacer()
              Text("أكمل القراءة")
                .font(.subheadline)
                .bold()
            }
            if let total = entry.lastTotal, total > 0 {
              ProgressView(value: Double(page) / Double(total))
              Text("صفحة \(page) من \(total)")
                .font(.caption)
                .foregroundColor(.secondary)
            } else {
              Text("صفحة \(page)")
                .font(.caption)
                .foregroundColor(.secondary)
            }
          }
          .padding(10)
          .background(Color.green.opacity(0.15))
          .cornerRadius(12)
        }
      }

      // الورد والإجازة جنبًا إلى جنب.
      if entry.wirdTitle != nil || entry.ijazahTitle != nil {
        HStack(spacing: 8) {
          if let ijazahTitle = entry.ijazahTitle,
            let ijazahPage = entry.ijazahPage,
            let ijazahBookId = entry.ijazahBookId
          {
            Link(destination: openURL(bookId: ijazahBookId, page: ijazahPage)) {
              bookmarkCard(label: "الإجازة", title: ijazahTitle, page: ijazahPage)
            }
          }
          if let wirdTitle = entry.wirdTitle,
            let wirdPage = entry.wirdPage,
            let wirdBookId = entry.wirdBookId
          {
            Link(destination: openURL(bookId: wirdBookId, page: wirdPage)) {
              bookmarkCard(label: "الورد", title: wirdTitle, page: wirdPage)
            }
          }
        }
      }

      // آخر متن وبابه.
      if let matnTitle = entry.lastMatnTitle,
        let matnPage = entry.lastMatnPage,
        let matnId = entry.lastMatnId
      {
        Link(destination: openURL(bookId: matnId, page: matnPage)) {
          VStack(alignment: .trailing, spacing: 2) {
            Text(matnTitle)
              .font(.subheadline)
              .bold()
            if let chapter = entry.lastChapterTitle {
              Text("\(chapter) • صفحة \(matnPage)")
                .font(.caption)
                .foregroundColor(.secondary)
            } else {
              Text("صفحة \(matnPage)")
                .font(.caption)
                .foregroundColor(.secondary)
            }
          }
          .frame(maxWidth: .infinity, alignment: .trailing)
          .padding(10)
          .background(Color.yellow.opacity(0.15))
          .cornerRadius(12)
        }
      }

      // الروايات المثبّتة.
      if !entry.pinned.isEmpty {
        VStack(alignment: .trailing, spacing: 4) {
          Text("المثبّتة")
            .font(.subheadline)
            .bold()
          ForEach(entry.pinned, id: \.id) { item in
            Link(destination: openURL(bookId: item.id, page: item.page)) {
              HStack {
                Text("صفحة \(item.page)")
                  .font(.caption)
                  .foregroundColor(.secondary)
                Spacer()
                Text(item.title)
                  .font(.caption)
              }
            }
          }
        }
      }

      Spacer()

      if entry.lastBookId == nil {
        Text("افتح التطبيق وابدأ القراءة لتظهر هنا")
          .font(.caption)
          .foregroundColor(.secondary)
          .frame(maxWidth: .infinity, alignment: .center)
      }
    }
    .padding()
    .environment(\.layoutDirection, .rightToLeft)
  }

  @ViewBuilder
  private func bookmarkCard(label: String, title: String, page: Int) -> some View {
    VStack(alignment: .trailing, spacing: 2) {
      Text(label)
        .font(.caption)
        .bold()
      Text(title)
        .font(.caption)
        .lineLimit(1)
      Text("صفحة \(page)")
        .font(.caption)
        .foregroundColor(.secondary)
    }
    .frame(maxWidth: .infinity, alignment: .trailing)
    .padding(8)
    .background(Color.yellow.opacity(0.2))
    .cornerRadius(10)
  }
}

@main
struct MushafWidget: Widget {
  let kind: String = "MushafWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { entry in
      MushafWidgetView(entry: entry)
    }
    .configurationDisplayName("مصاحف القراءات العشر")
    .description("أكمل القراءة، الورد، الإجازة، وآخر متن.")
    .supportedFamilies([.systemLarge])
  }
}
