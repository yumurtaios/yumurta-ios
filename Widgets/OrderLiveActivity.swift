import ActivityKit
import WidgetKit
import SwiftUI

private let liveAccent = Color(red: 1.0, green: 0.231, blue: 0.0)

@available(iOS 16.1, *)
struct OrderLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: OrderActivityAttributes.self) { context in
            LockScreenLiveView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("№\(context.attributes.orderNumber)", systemImage: "bag.fill")
                        .font(.caption).foregroundColor(liveAccent)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.statusText).font(.caption).bold().foregroundColor(liveAccent)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    StageBar(stage: context.state.stage)
                }
            } compactLeading: {
                Image(systemName: "bag.fill").foregroundColor(liveAccent)
            } compactTrailing: {
                Text(context.state.statusText).font(.caption2).foregroundColor(liveAccent).lineLimit(1)
            } minimal: {
                Image(systemName: "bag.fill").foregroundColor(liveAccent)
            }
            .keylineTint(liveAccent)
        }
    }
}

@available(iOS 16.1, *)
struct LockScreenLiveView: View {
    let context: ActivityViewContext<OrderActivityAttributes>
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "bag.fill").foregroundColor(liveAccent)
                Text("Заказ №\(context.attributes.orderNumber)").font(.headline)
                Spacer()
                Text(context.state.statusText).font(.subheadline).bold().foregroundColor(liveAccent)
            }
            if !context.attributes.shopName.isEmpty {
                Text(context.attributes.shopName).font(.caption).foregroundColor(.secondary)
            }
            StageBar(stage: context.state.stage)
        }
        .padding()
        .activityBackgroundTint(Color.black.opacity(0.85))
        .activitySystemActionForegroundColor(.white)
    }
}

@available(iOS 16.1, *)
struct StageBar: View {
    let stage: Int
    private let titles = ["Принят", "Готовится", "В пути", "Доставлен"]
    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { i in
                    Circle()
                        .fill(i <= stage ? liveAccent : Color.gray.opacity(0.35))
                        .frame(width: 9, height: 9)
                    if i < 3 {
                        Rectangle()
                            .fill(i < stage ? liveAccent : Color.gray.opacity(0.25))
                            .frame(height: 2).frame(maxWidth: .infinity)
                    }
                }
            }
            HStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { i in
                    Text(titles[i])
                        .font(.system(size: 9))
                        .foregroundColor(i <= stage ? .primary : .secondary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}
