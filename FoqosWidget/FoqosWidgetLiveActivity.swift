import ActivityKit
import SwiftUI
import WidgetKit

struct FoqosWidgetAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    var startTime: Date
    var expectedEndTime: Date?
    var isBreakActive: Bool = false
    var breakStartTime: Date?
    var breakEndTime: Date?
    var usedBreakDurationInSeconds: TimeInterval = 0
    var isPauseActive: Bool = false
    var pauseStartTime: Date?
    var pauseEndTime: Date?

    // Optional so activities started before appearance customization still decode.
    var themeColorName: String?
    var appIconName: String?

    var themeColor: Color {
      ThemeManager.color(named: themeColorName)
    }

    var appIcon: AppIconOption {
      AppIconOption.allCases.first { $0.alternateIconName == appIconName } ?? .defaultIcon
    }

    var timer: SessionTimer {
      let focusStart = SessionTimeCalculator.focusStartTime(
        startTime: startTime, breakStartTime: breakStartTime, breakEndTime: breakEndTime,
        usedBreakDurationInSeconds: usedBreakDurationInSeconds)
      let start = isPauseActive ? pauseStartTime : isBreakActive ? breakStartTime : nil
      return SessionTimer(startTime: start ?? focusStart, endTime: expectedEndTime)
    }

    var countdownRange: ClosedRange<Date>? { timer.countdownRange }

    // expectedEndTime is the pause or break end while one is running, so the ring tracks that.
    var progressRange: ClosedRange<Date>? {
      guard isBreakActive || isPauseActive else { return nil }
      let start = isPauseActive ? pauseStartTime : breakStartTime
      guard let start, let expectedEndTime, expectedEndTime > max(start, .now) else { return nil }
      return start...expectedEndTime
    }
  }

  var name: String
  var message: String
}

@available(iOS 18.0, *)
struct FoqosWidgetLiveActivity: Widget {
  private let compactLogoSize: CGFloat = 24
  private let compactTimerWidth: CGFloat = 56
  private let compactTimerFontSize: CGFloat = 14
  private let expandedLogoSize: CGFloat = 30
  private let expandedTimerWidth: CGFloat = 76
  private let expandedTimerFontSize: CGFloat = 24
  private let minimalLogoSize: CGFloat = 18

  var body: some WidgetConfiguration {
    ActivityConfiguration(for: FoqosWidgetAttributes.self) { context in
      FoqosLiveActivityContentView(attributes: context.attributes, state: context.state)

    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          expandedIslandTitle(name: context.attributes.name, state: context.state)
        }

        DynamicIslandExpandedRegion(.trailing) {
          expandedIslandStatusView(for: context.state)
        }
      } compactLeading: {
        islandProgressIcon(for: context.state, size: compactLogoSize)
      } compactTrailing: {
        #if compiler(>=6.4)
          if #available(iOS 27.0, *) {
            WidthAwareCompactIslandContent { isWidthLimited in
              compactIslandStatusView(for: context.state, isWidthLimited: isWidthLimited)
            }
          } else {
            compactIslandStatusView(for: context.state)
          }
        #else
          compactIslandStatusView(for: context.state)
        #endif
      } minimal: {
        islandProgressIcon(for: context.state, size: minimalLogoSize)
      }
      .widgetURL(URL(string: "http://www.foqos.app"))
      .keylineTint(BrickActivityStyle.primary)
    }
    .supplementalActivityFamilies([.medium])
  }

  private func activityIcon(for state: FoqosWidgetAttributes.ContentState, size: CGFloat)
    -> some View
  {
    Image(BrickActivityStyle.iconName(for: state.appIcon))
      .resizable()
      .scaledToFit()
      .frame(width: size, height: size)
      .accessibilityLabel("Brick")
  }

  private func expandedIslandTitle(name: String, state: FoqosWidgetAttributes.ContentState)
    -> some View
  {
    HStack(alignment: .center, spacing: 8) {
      activityIcon(for: state, size: expandedLogoSize)

      VStack(alignment: .leading, spacing: 1) {
        Text("Brick")
          .font(BrickActivityStyle.font(18, medium: true))
          .foregroundColor(.primary)
          .lineLimit(1)

        Text(name)
          .font(BrickActivityStyle.font(14))
          .foregroundColor(BrickActivityStyle.secondary)
          .lineLimit(1)
      }
    }
  }

  @ViewBuilder
  private func expandedIslandStatusView(
    for state: FoqosWidgetAttributes.ContentState
  ) -> some View {
    if state.isPauseActive {
      symbolStatusView("pause.fill", size: 30, tint: BrickActivityStyle.primary)
        .frame(width: expandedTimerWidth, alignment: .center)
    } else if state.isBreakActive {
      symbolStatusView("cup.and.saucer.fill", size: 30, tint: BrickActivityStyle.primary)
        .frame(width: expandedTimerWidth, alignment: .center)
    } else {
      expandedTimerText(for: state)
    }
  }

  @ViewBuilder
  private func compactIslandStatusView(
    for state: FoqosWidgetAttributes.ContentState,
    isWidthLimited: Bool = false
  ) -> some View {
    if state.isPauseActive {
      symbolStatusView("pause.fill", size: 20, tint: BrickActivityStyle.primary)
        .frame(width: isWidthLimited ? 20 : compactTimerWidth, alignment: .center)
        .accessibilityLabel("Paused")
    } else if state.isBreakActive {
      symbolStatusView("cup.and.saucer.fill", size: 20, tint: BrickActivityStyle.primary)
        .frame(width: isWidthLimited ? 20 : compactTimerWidth, alignment: .center)
        .accessibilityLabel("On a break")
    } else if isWidthLimited {
      Image(systemName: "timer")
        .font(.system(size: 18, weight: .semibold))
        .foregroundStyle(BrickActivityStyle.primary)
        .frame(width: 20, height: 20)
        .accessibilityLabel("Focus session active")
        .accessibilityValue(
          SessionTimerText(timer: state.timer).text
        )
    } else {
      compactTimerText(for: state)
    }
  }

  @ViewBuilder
  private func islandProgressIcon(for state: FoqosWidgetAttributes.ContentState, size: CGFloat)
    -> some View
  {
    if let range = state.progressRange {
      ProgressView(timerInterval: range, countsDown: true) {
        SwiftUI.EmptyView()
      } currentValueLabel: {
        activityIcon(for: state, size: size * 2 / 3)
      }
      .progressViewStyle(.circular)
      .frame(width: size, height: size)
      .tint(BrickActivityStyle.primary)
      .accessibilityLabel(
        "\(state.isPauseActive ? "Paused" : "On a break"), ends \(range.upperBound.formatted(date: .omitted, time: .shortened))"
      )
    } else {
      activityIcon(for: state, size: size)
    }
  }

  // The sticker artwork's white die-cut border reads as a stray outline on the black Island, so
  // the Island uses plain symbols in the theme color, matching the Lock Screen widget.
  private func symbolStatusView(_ systemName: String, size: CGFloat, tint: Color) -> some View {
    Image(systemName: systemName)
      .font(.system(size: size * 0.8, weight: .semibold))
      .foregroundStyle(tint)
      .frame(width: size, height: size)
  }

  private func expandedTimerText(
    for state: FoqosWidgetAttributes.ContentState
  ) -> some View {
    SessionTimerText(timer: state.timer)
      .font(BrickActivityStyle.font(expandedTimerFontSize, medium: true))
      .monospacedDigit()
      .lineLimit(1)
      .minimumScaleFactor(0.76)
      .allowsTightening(true)
      .foregroundColor(BrickActivityStyle.primary)
      .frame(width: expandedTimerWidth, alignment: .center)
      .contentTransition(.numericText())
  }

  private func compactTimerText(for state: FoqosWidgetAttributes.ContentState) -> some View {
    SessionTimerText(timer: state.timer)
      .font(BrickActivityStyle.font(compactTimerFontSize, medium: true))
      .monospacedDigit()
      .lineLimit(1)
      .minimumScaleFactor(0.6)
      .allowsTightening(true)
      .foregroundColor(BrickActivityStyle.primary)
      .frame(width: compactTimerWidth, alignment: .center)
      .contentTransition(.numericText())
  }
}

private struct FoqosLiveActivityContentView: View {
  @Environment(\.isActivityFullscreen) private var isFullscreen

  let attributes: FoqosWidgetAttributes
  let state: FoqosWidgetAttributes.ContentState

  var body: some View {
    Group {
      if isFullscreen {
        FoqosStandByActivityView(
          profileName: attributes.name, message: attributes.message, state: state
        )
      } else {
        lockScreenContent
      }
    }
    .activityBackgroundTint(isFullscreen ? .black : BrickActivityStyle.background)
    .activitySystemActionForegroundColor(BrickActivityStyle.primary)
  }

  private var lockScreenContent: some View {
    HStack(alignment: .center, spacing: 16) {
      VStack(alignment: .leading, spacing: 0) {
        Text(statusCaption)
          .font(BrickActivityStyle.font(13))
          .foregroundStyle(BrickActivityStyle.secondary)

        timer
          .font(BrickActivityStyle.font(36))
          .monospacedDigit()
          .foregroundStyle(BrickActivityStyle.primary)
          .lineLimit(1)
          .minimumScaleFactor(0.6)

        Text(attributes.name)
          .font(BrickActivityStyle.font(15, medium: true))
          .foregroundStyle(BrickActivityStyle.primary)
          .lineLimit(1)
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      Image(BrickActivityStyle.iconName(for: state.appIcon))
        .resizable()
        .scaledToFit()
        .padding(12)
        .frame(width: 76, height: 76)
        .background(
          LinearGradient(
            colors: [BrickActivityStyle.surface, BrickActivityStyle.background],
            startPoint: .topLeading, endPoint: .bottomTrailing),
          in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .shadow(color: .black.opacity(0.5), radius: 8, x: 3, y: 6)
        .accessibilityLabel("Brick")
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 14)
  }

  private var statusCaption: String {
    if state.isPauseActive { return "Paused" }
    if state.isBreakActive { return "On a break" }
    return state.expectedEndTime == nil ? "You've been Bricked for" : "Time remaining"
  }

  @ViewBuilder
  private var timer: some View {
    if state.isPauseActive || state.isBreakActive {
      if let countdownRange = state.countdownRange {
        Text(timerInterval: countdownRange, countsDown: true)
      } else {
        Image(systemName: state.isPauseActive ? "pause.fill" : "cup.and.saucer.fill")
      }
    } else {
      SessionTimerText(timer: state.timer)
    }
  }
}

/// The locked home screen's near-black look, shared by every Live Activity presentation.
private enum BrickActivityStyle {
  static let background = Color(hex: "#232323")
  static let surface = Color(hex: "#323233")
  static let primary = Color(hex: "#e8e6e4")
  static let secondary = Color(hex: "#9a9794")

  static func font(_ size: CGFloat, medium: Bool = false) -> Font {
    .custom(medium ? "AvenirNext-Medium" : "AvenirNext-Regular", size: size)
  }

  // Alternate app icons keep their own artwork.
  static func iconName(for icon: AppIconOption) -> String {
    icon == .defaultIcon ? "BrickMark" : icon.liveActivityAssetName
  }
}

private struct FoqosStandByActivityView: View {
  let profileName: String
  let message: String
  let state: FoqosWidgetAttributes.ContentState

  var body: some View {
    VStack(spacing: 0) {
      timerPresentation

      VStack(spacing: 3) {
        Text(profileName)
          .font(.system(size: 15, weight: .bold))
          .lineLimit(1)
          .minimumScaleFactor(0.75)

        Text(message)
          .font(.system(size: 11))
          .foregroundStyle(.white.opacity(0.65))
          .lineLimit(1)
      }
    }
    .foregroundStyle(.white)
    .padding(.horizontal, 20)
    .padding(.vertical, 2)
    .frame(maxWidth: .infinity)
  }

  private var timerPresentation: some View {
    ZStack {
      VStack(spacing: 4) {
        timer
          .font(BrickActivityStyle.font(48))
          .monospacedDigit()
          .lineLimit(1)
          .minimumScaleFactor(0.5)
          .multilineTextAlignment(.center)
          .frame(maxWidth: .infinity)

        timerDetail
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(.white.opacity(0.65))
      }
    }
    .frame(height: 120)
  }

  @ViewBuilder
  private var timer: some View {
    if let countdownRange = state.countdownRange {
      Text(timerInterval: countdownRange, countsDown: true)
    } else if state.isPauseActive || state.isBreakActive {
      Image(systemName: state.isPauseActive ? "pause.fill" : "cup.and.saucer.fill")
        .font(.system(size: 54, weight: .medium))
        .accessibilityHidden(true)
    } else {
      SessionTimerText(timer: state.timer).text
    }
  }

  @ViewBuilder
  private var timerDetail: some View {
    if state.isPauseActive || state.isBreakActive {
      HStack(spacing: 4) {
        Image(state.isPauseActive ? "PauseStickerIcon" : "CoffeeStickerIcon")
          .resizable()
          .scaledToFit()
          .frame(width: 13, height: 13)
          .accessibilityHidden(true)
        Text(state.isPauseActive ? "Paused" : "On a Break")
      }
    } else if let endTime = state.expectedEndTime {
      Text("Ends at \(endTime, style: .time)")
    }
  }
}

// The width environment value requires the iOS 27 SDK bundled with Xcode 27 / Swift 6.4.
#if compiler(>=6.4)
  @available(iOS 27.0, *)
  private struct WidthAwareCompactIslandContent<Content: View>: View {
    @Environment(\.isDynamicIslandLimitedInWidth) private var isWidthLimited
    @ViewBuilder let content: (Bool) -> Content

    var body: some View {
      content(isWidthLimited)
    }
  }
#endif

extension FoqosWidgetAttributes {
  fileprivate static var preview: FoqosWidgetAttributes {
    FoqosWidgetAttributes(
      name: "Focus Session",
      message: "Stay focused and avoid distractions")
  }
}

extension FoqosWidgetAttributes.ContentState {
  fileprivate static var elapsed: FoqosWidgetAttributes.ContentState {
    FoqosWidgetAttributes.ContentState(startTime: .now.addingTimeInterval(-15 * 60))
  }

  fileprivate static var expired: FoqosWidgetAttributes.ContentState {
    FoqosWidgetAttributes.ContentState(
      startTime: .now.addingTimeInterval(-61 * 60), expectedEndTime: .now.addingTimeInterval(-60))
  }

  fileprivate static var mintCat: FoqosWidgetAttributes.ContentState {
    var state = shortTime
    state.themeColorName = "Mint Fresh"
    state.appIconName = AppIconOption.cat.alternateIconName
    return state
  }

  fileprivate static var shortTime: FoqosWidgetAttributes.ContentState {
    FoqosWidgetAttributes
      .ContentState(
        startTime: Date(timeIntervalSinceNow: -60),
        expectedEndTime: Date(timeIntervalSinceNow: 25 * 60),
        isBreakActive: false,
        breakStartTime: nil,
        breakEndTime: nil,
        usedBreakDurationInSeconds: 0,
        isPauseActive: false,
        pauseStartTime: nil,
        pauseEndTime: nil
      )
  }

  fileprivate static var longTime: FoqosWidgetAttributes.ContentState {
    FoqosWidgetAttributes.ContentState(
      startTime: Date(timeIntervalSinceNow: -60),
      expectedEndTime: Date(timeIntervalSinceNow: 2 * 60 * 60),
      isBreakActive: false,
      breakStartTime: nil,
      breakEndTime: nil,
      usedBreakDurationInSeconds: 0,
      isPauseActive: false,
      pauseStartTime: nil,
      pauseEndTime: nil
    )
  }

  fileprivate static var breakActive: FoqosWidgetAttributes.ContentState {
    FoqosWidgetAttributes.ContentState(
      startTime: Date(timeIntervalSinceNow: -60),
      expectedEndTime: Date(timeIntervalSinceNow: 5 * 60),
      isBreakActive: true,
      breakStartTime: Date.now,
      breakEndTime: nil,
      usedBreakDurationInSeconds: 0,
      isPauseActive: false,
      pauseStartTime: nil,
      pauseEndTime: nil
    )
  }

  fileprivate static var pauseActive: FoqosWidgetAttributes.ContentState {
    FoqosWidgetAttributes.ContentState(
      startTime: Date(timeIntervalSinceNow: -60),
      expectedEndTime: Date(timeIntervalSinceNow: 10 * 60),
      isBreakActive: false,
      breakStartTime: nil,
      breakEndTime: nil,
      usedBreakDurationInSeconds: 0,
      isPauseActive: true,
      pauseStartTime: Date.now,
      pauseEndTime: nil
    )
  }
}

@available(iOS 18.0, *)
#Preview("Notification", as: .content, using: FoqosWidgetAttributes.preview) {
  FoqosWidgetLiveActivity()
} contentStates: {
  FoqosWidgetAttributes.ContentState.mintCat
  FoqosWidgetAttributes.ContentState.shortTime
  FoqosWidgetAttributes.ContentState.longTime
  FoqosWidgetAttributes.ContentState.breakActive
  FoqosWidgetAttributes.ContentState.pauseActive
}

@available(iOS 18.0, *)
#Preview("Compact Island", as: .dynamicIsland(.compact), using: FoqosWidgetAttributes.preview) {
  FoqosWidgetLiveActivity()
} contentStates: {
  FoqosWidgetAttributes.ContentState.mintCat
  FoqosWidgetAttributes.ContentState.elapsed
  FoqosWidgetAttributes.ContentState.expired
  FoqosWidgetAttributes.ContentState.breakActive
  FoqosWidgetAttributes.ContentState.pauseActive
}

@available(iOS 18.0, *)
#Preview("Minimal Island", as: .dynamicIsland(.minimal), using: FoqosWidgetAttributes.preview) {
  FoqosWidgetLiveActivity()
} contentStates: {
  FoqosWidgetAttributes.ContentState.shortTime
  FoqosWidgetAttributes.ContentState.breakActive
  FoqosWidgetAttributes.ContentState.pauseActive
}

#Preview("StandBy · Focus", traits: .fixedLayout(width: 390, height: 180)) {
  FoqosStandByActivityView(
    profileName: "💪 Work",
    message: FoqosWidgetAttributes.preview.message,
    state: FoqosWidgetAttributes.ContentState.mintCat
  )
  .background(.black)
}

#Preview("StandBy · Long timer", traits: .fixedLayout(width: 320, height: 180)) {
  FoqosStandByActivityView(
    profileName: "A long profile name for a deep focus session",
    message: FoqosWidgetAttributes.preview.message,
    state: FoqosWidgetAttributes.ContentState.longTime
  )
  .background(.black)
}

#Preview("StandBy · Break", traits: .fixedLayout(width: 390, height: 180)) {
  FoqosStandByActivityView(
    profileName: "💪 Work",
    message: FoqosWidgetAttributes.preview.message,
    state: FoqosWidgetAttributes.ContentState.breakActive
  )
  .background(.black)
}

#Preview("StandBy · Paused", traits: .fixedLayout(width: 390, height: 180)) {
  FoqosStandByActivityView(
    profileName: "💪 Work",
    message: FoqosWidgetAttributes.preview.message,
    state: FoqosWidgetAttributes.ContentState.pauseActive
  )
  .background(.black)
}

#Preview("StandBy · Elapsed", traits: .fixedLayout(width: 320, height: 180)) {
  FoqosStandByActivityView(
    profileName: "Reading",
    message: FoqosWidgetAttributes.preview.message,
    state: FoqosWidgetAttributes.ContentState(startTime: Date(timeIntervalSinceNow: -7_800))
  )
  .background(.black)
}

#Preview("StandBy · Open-ended pause", traits: .fixedLayout(width: 320, height: 180)) {
  FoqosStandByActivityView(
    profileName: "Reading",
    message: FoqosWidgetAttributes.preview.message,
    state: FoqosWidgetAttributes.ContentState(
      startTime: Date(timeIntervalSinceNow: -7_800), isPauseActive: true
    )
  )
  .background(.black)
}
