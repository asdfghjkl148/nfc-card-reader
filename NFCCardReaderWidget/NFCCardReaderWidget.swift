import WidgetKit
import SwiftUI

struct NFCEntry: TimelineEntry {
    let date: Date
}

struct NFCProvider: TimelineProvider {
    func placeholder(in context: Context) -> NFCEntry { NFCEntry(date: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (NFCEntry) -> Void) {
        completion(NFCEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NFCEntry>) -> Void) {
        completion(Timeline(entries: [NFCEntry(date: Date())], policy: .never))
    }
}

struct NFCEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NFCEntry

    private let link = URL(string: "nfcreader://scan")!

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "wave.3.right")
                    .font(.system(size: 22, weight: .semibold))
            }
            .widgetURL(link)
        case .accessoryRectangular:
            HStack(spacing: 8) {
                Image(systemName: "wave.3.right")
                    .font(.title3)
                VStack(alignment: .leading, spacing: 1) {
                    Text("NFC 读卡")
                        .font(.headline)
                        .widgetAccentable()
                    Text("点一下开始贴卡")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .widgetURL(link)
        default:
            VStack(spacing: 8) {
                Image(systemName: "wave.3.right")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.blue)
                Text("NFC 读卡")
                    .font(.headline)
                Text("点按后贴门禁卡")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .widgetURL(link)
        }
    }
}

@main
struct NFCCardWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NFCCardWidget", provider: NFCProvider()) { entry in
            NFCEntryView(entry: entry)
        }
        .configurationDisplayName("NFC 读卡器")
        .description("锁屏点一下就开始读门禁卡")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .systemSmall])
    }
}