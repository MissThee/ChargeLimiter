import SwiftUI
import UIKit
import WidgetKit

private enum BatterySnapshot {
    case available(level: Int, charging: Bool)
    case unavailable

    var level: Int {
        switch self {
        case .available(let level, _): return level
        case .unavailable: return -1
        }
    }

    var charging: Bool {
        switch self {
        case .available(_, let charging): return charging
        case .unavailable: return false
        }
    }

    static var current: BatterySnapshot {
        if let info = CLWidgetReadBatteryInfo(),
           let capacity = info["CurrentCapacity"] as? NSNumber,
           capacity.intValue >= 0 {
            let charging = (info["IsCharging"] as? NSNumber)?.boolValue ?? false
            let connected = (info["ExternalConnected"] as? NSNumber)?.boolValue ?? false
            return .available(
                level: min(100, max(0, capacity.intValue)),
                charging: charging || connected
            )
        }

        let device = UIDevice.current
        device.isBatteryMonitoringEnabled = true
        let rawLevel = device.batteryLevel
        guard rawLevel >= 0 else { return .unavailable }
        let level = min(100, max(0, Int((rawLevel * 100).rounded())))
        return .available(
            level: level,
            charging: device.batteryState == .charging || device.batteryState == .full
        )
    }
}

private struct BatteryEntry: TimelineEntry {
    let date: Date
    let snapshot: BatterySnapshot
}

private struct Provider: TimelineProvider {
    private func entry(at date: Date) -> BatteryEntry {
        BatteryEntry(date: date, snapshot: .current)
    }

    func placeholder(in context: Context) -> BatteryEntry {
        entry(at: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (BatteryEntry) -> Void) {
        completion(entry(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BatteryEntry>) -> Void) {
        let now = Date()
        var entries: [BatteryEntry] = []
        for offset in 0..<12 {
            guard let date = Calendar.current.date(byAdding: .minute, value: offset * 5, to: now) else {
                continue
            }
            entries.append(entry(at: date))
        }
        let reloadDate = Calendar.current.date(byAdding: .minute, value: 5, to: now) ?? now
        completion(Timeline(entries: entries, policy: .after(reloadDate)))
    }
}

private struct BatteryGauge: View {
    let snapshot: BatterySnapshot
    let compact: Bool

    private var level: Int { snapshot.level }
    private var charging: Bool { snapshot.charging }

    private var fillColor: Color {
        if level >= 0 && level <= 20 && !charging {
            return .red
        }
        return .green
    }

    private var ratio: CGFloat {
        guard level > 0 else { return 0 }
        return CGFloat(min(100, level)) / 100.0
    }

    var body: some View {
        GeometryReader { geometry in
            let bodyWidth = max(0, geometry.size.width - 6)
            let bodyHeight = geometry.size.height
            let cornerRadius = min(9, bodyHeight / 4)
            let fillWidth = max(0, (bodyWidth - 8) * ratio)

            return ZStack(alignment: .leading) {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(fillColor, lineWidth: compact ? 2.5 : 3)

                    RoundedRectangle(cornerRadius: max(2, cornerRadius - 4), style: .continuous)
                        .fill(fillColor)
                        .frame(width: fillWidth, height: max(0, bodyHeight - 8))
                        .padding(.leading, 4)

                    if level >= 0 {
                        Text("\(level)%")
                            .font(.system(size: compact ? 34 : 40, weight: .semibold, design: .rounded))
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        Text("--")
                            .font(.system(size: compact ? 34 : 40, weight: .semibold, design: .rounded))
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }

                    if charging {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: compact ? 12 : 15, weight: .bold))
                            .foregroundColor(.yellow)
                            .offset(x: -6, y: -bodyHeight / 2 + 8)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    }
                }
                .frame(width: bodyWidth, height: bodyHeight)

                RoundedRectangle(cornerRadius: 1.5)
                    .fill(fillColor)
                    .frame(width: 3, height: max(10, bodyHeight * 0.36))
                    .offset(x: bodyWidth + 1)
            }
        }
    }
}

private struct ChargeLimiterWidgetEntryView: View {
    var entry: BatteryEntry
    @Environment(\.widgetFamily) private var family

    private var launchURL: URL {
        URL(string: "cl:///launch")!
    }

    var body: some View {
        Group {
            switch family {
            case .systemMedium:
                HStack(spacing: 20) {
                    BatteryGauge(snapshot: entry.snapshot, compact: false)
                        .frame(width: 112, height: 58)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("battery")
                            .font(.headline)
                            .foregroundColor(.primary)
                        Text("launch_hint")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding()
            default:
                BatteryGauge(snapshot: entry.snapshot, compact: true)
                    .padding(16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(UIColor.secondarySystemBackground))
        .widgetURL(launchURL)
    }
}

@main
struct ChargeLimiterWidget: Widget {
    private let kind = "ChargeLimiterWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            ChargeLimiterWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("ChargeLimiter")
        .description("launch_hint")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
