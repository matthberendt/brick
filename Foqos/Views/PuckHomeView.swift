import CodeScanner
import SwiftData
import SwiftUI

/// Colors and type for the minimal "physical puck" look: warm grey while unlocked, near-black
/// while locked.
struct PuckPalette {
  let background: Color
  let surface: Color
  let primary: Color
  let secondary: Color

  static let unlocked = PuckPalette(
    background: Color(hex: "#d5d1ce"), surface: Color(hex: "#e2dfdc"),
    primary: Color(hex: "#1f1e1d"), secondary: Color(hex: "#6f6b68"))

  static let locked = PuckPalette(
    background: Color(hex: "#232323"), surface: Color(hex: "#2d2d2d"),
    primary: Color(hex: "#e8e6e4"), secondary: Color(hex: "#8d8a87"))
}

extension Font {
  static func puck(_ size: CGFloat, medium: Bool = false) -> Font {
    .custom(medium ? "AvenirNext-Medium" : "AvenirNext-Regular", size: size)
  }
}

struct PuckHomeView: View {
  @Environment(\.modelContext) private var context
  @EnvironmentObject private var strategyManager: StrategyManager

  let profiles: [BlockedProfiles]
  let sessions: [BlockedProfileSession]
  let alerts: [HomeAlert]
  let onSupportTapped: () -> Void
  let onSettingsTapped: () -> Void
  let onAlertTapped: (HomeAlert) -> Void
  let onGuidedCreationTapped: () -> Void
  let onAdvancedCreationTapped: () -> Void
  let onManageProfilesTapped: () -> Void
  let onStopProfile: (BlockedProfiles) -> Void
  let onEditProfile: (BlockedProfiles) -> Void
  let onProfileInsightsTapped: (BlockedProfiles) -> Void
  let onActiveSessionTapped: () -> Void

  @State private var selectedProfileId: UUID?
  @State private var qrProfile: BlockedProfiles?
  @State private var scannedCode: (code: String, profile: BlockedProfiles)?
  @State private var scanFailure: String?

  private var activeProfile: BlockedProfiles? {
    strategyManager.isBlocking ? strategyManager.activeSession?.blockedProfile : nil
  }

  private var selectedProfile: BlockedProfiles? {
    profiles.first { $0.id == selectedProfileId } ?? profiles.first
  }

  private var palette: PuckPalette {
    activeProfile == nil ? .unlocked : .locked
  }

  var body: some View {
    VStack(spacing: 0) {
      if activeProfile == nil {
        topBar
      }

      ForEach(alerts) { alert in
        alertRow(alert)
      }

      if let activeProfile {
        lockedContent(activeProfile)
      } else if let selectedProfile {
        unlockedContent(selectedProfile)
      } else {
        emptyContent
      }
    }
    .padding(.horizontal, 24)
    .padding(.vertical, 12)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(palette.background.ignoresSafeArea())
    .foregroundStyle(palette.primary)
    .animation(.easeInOut(duration: 0.35), value: activeProfile?.id)
    .sheet(item: $qrProfile, onDismiss: applyScan) { profile in
      LabeledCodeScannerView(
        heading: activeProfile == nil ? "Scan to Brick" : "Scan to unbrick",
        subtitle: "Point your camera at the QR code for \(profile.name)."
      ) { result in
        switch result {
        case .success(let scan):
          scannedCode = (scan.string, profile)
        case .failure(let error):
          scanFailure = error.localizedDescription
        }
        qrProfile = nil
      }
    }
  }

  // MARK: - Top bar

  private var topBar: some View {
    HStack {
      Menu {
        if let profile = selectedProfile {
          Button("Insights", systemImage: "chart.bar") { onProfileInsightsTapped(profile) }
          Button("Edit mode", systemImage: "slider.horizontal.3") { onEditProfile(profile) }
          Button("Manage modes", systemImage: "square.stack", action: onManageProfilesTapped)
        }
        Button("New mode", systemImage: "plus", action: onAdvancedCreationTapped)
        Button("Support Foqos", systemImage: "heart", action: onSupportTapped)
      } label: {
        circleIcon("ellipsis")
      }
      .accessibilityLabel("Menu")

      Spacer()

      Button {
        if let selectedProfile { onProfileInsightsTapped(selectedProfile) }
      } label: {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Text(Self.shortDuration(focusedToday)).font(.puck(17, medium: true))
          Text("today").font(.puck(13)).foregroundStyle(palette.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 14))
      }
      .buttonStyle(.plain)

      Spacer()

      Button(action: onSettingsTapped) { circleIcon("gearshape") }
        .accessibilityLabel("Settings")
    }
  }

  private func circleIcon(_ name: String) -> some View {
    Image(systemName: name)
      .font(.system(size: 17))
      .foregroundStyle(palette.primary)
      .frame(width: 44, height: 44)
      .background(palette.surface, in: Circle())
  }

  private func alertRow(_ alert: HomeAlert) -> some View {
    Button {
      onAlertTapped(alert)
    } label: {
      HStack(spacing: 10) {
        Image(systemName: alert.iconName)
        Text(alert.title).lineLimit(1)
        Spacer()
        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
      }
      .font(.puck(14, medium: true))
      .padding(16)
      .background(palette.surface, in: RoundedRectangle(cornerRadius: 18))
    }
    .buttonStyle(.plain)
    .padding(.top, 12)
  }

  // MARK: - States

  private func unlockedContent(_ profile: BlockedProfiles) -> some View {
    VStack(spacing: 0) {
      Spacer()

      HStack {
        chevron("chevron.left", offset: -1)
        Spacer()
        Button {
          lock(profile)
        } label: {
          BrickPuck(isLocked: false)
        }
        .buttonStyle(PuckPressStyle())
        .accessibilityLabel("Brick with \(profile.name)")
        Spacer()
        chevron("chevron.right", offset: 1)
      }
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 30).onEnded { value in
          select(offset: value.translation.width < 0 ? 1 : -1)
        })

      pageDots.padding(.top, 28)

      Spacer()

      modeDetails(profile, verb: "Blocks")
      linkButton("Manage modes", action: onManageProfilesTapped)

      Spacer()

      pillButton("Brick device") { lock(profile) }
      qrButton(profile, title: "Brick with QR code")
    }
  }

  private func lockedContent(_ profile: BlockedProfiles) -> some View {
    VStack(spacing: 0) {
      Spacer()

      Text(timerCaption)
        .font(.puck(14))
        .foregroundStyle(palette.secondary)
      Text(Self.longDuration(strategyManager.sessionDisplayTime))
        .font(.puck(44))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.6)

      Spacer()

      Button(action: onActiveSessionTapped) {
        BrickPuck(isLocked: true)
      }
      .buttonStyle(PuckPressStyle())
      .accessibilityLabel("View session")

      Spacer()

      modeDetails(profile, verb: "Blocking")
      linkButton("View session", action: onActiveSessionTapped)

      Spacer()

      pillButton("Unbrick device") { onStopProfile(profile) }
      qrButton(profile, title: "Unbrick with QR code")
    }
  }

  private var emptyContent: some View {
    VStack(spacing: 0) {
      Spacer()
      BrickPuck(isLocked: false)
      Spacer()
      Text("Create your first mode").font(.puck(24))
      Text("Choose what gets blocked, then Brick with one tap.")
        .font(.puck(14))
        .foregroundStyle(palette.secondary)
        .multilineTextAlignment(.center)
        .padding(.top, 4)
      linkButton("Set up manually", action: onAdvancedCreationTapped)
      Spacer()
      pillButton("Get started", action: onGuidedCreationTapped)
    }
  }

  // MARK: - Pieces

  private var timerCaption: String {
    if strategyManager.isPauseActive { return "Paused" }
    if strategyManager.isBreakActive { return "On a break" }
    if let session = strategyManager.activeSession,
      SessionTimeCalculator.expectedEndTime(for: session) != nil
    {
      return "Time remaining"
    }
    return "You've been Bricked for"
  }

  private func chevron(_ name: String, offset: Int) -> some View {
    Button {
      select(offset: offset)
    } label: {
      Image(systemName: name)
        .font(.system(size: 18, weight: .light))
        .foregroundStyle(palette.secondary)
        .frame(width: 44, height: 44)
    }
    .opacity(profiles.count > 1 ? 1 : 0)
    .disabled(profiles.count < 2)
    .accessibilityLabel(offset < 0 ? "Previous mode" : "Next mode")
  }

  private func lock(_ profile: BlockedProfiles) {
    strategyManager.lockWithoutScan(profile, context: context)
  }

  private var pageDots: some View {
    HStack(spacing: 5) {
      ForEach(profiles) { profile in
        let isSelected = profile.id == selectedProfile?.id
        Capsule()
          .fill(isSelected ? palette.primary : palette.secondary.opacity(0.4))
          .frame(width: isSelected ? 12 : 5, height: 5)
      }
    }
    .opacity(profiles.count > 1 ? 1 : 0)
  }

  private func select(offset: Int) {
    guard profiles.count > 1,
      let index = profiles.firstIndex(where: { $0.id == selectedProfile?.id })
    else { return }
    withAnimation {
      selectedProfileId = profiles[(index + offset + profiles.count) % profiles.count].id
    }
  }

  private func modeDetails(_ profile: BlockedProfiles, verb: String) -> some View {
    let count =
      FamilyActivityUtil.countSelectedActivities(profile.selectedActivity)
      + (profile.domains?.count ?? 0)
    let action = profile.enableAllowMode ? "Allows" : verb

    return VStack(spacing: 4) {
      Text(profile.name)
        .font(.puck(24))
        .lineLimit(1)
      Text("\(action) \(count) \(count == 1 ? "item" : "items")")
        .font(.puck(14))
        .foregroundStyle(palette.secondary)
    }
  }

  private func linkButton(_ title: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack(spacing: 6) {
        Text(title)
        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
      }
      .font(.puck(15, medium: true))
      .padding(.vertical, 14)
    }
    .buttonStyle(.plain)
  }

  private func pillButton(_ title: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Text(title)
        .font(.puck(16, medium: true))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(palette.surface, in: Capsule())
    }
    .buttonStyle(.plain)
  }

  private func qrButton(_ profile: BlockedProfiles, title: String) -> some View {
    Button {
      qrProfile = profile
    } label: {
      Label(title, systemImage: "qrcode.viewfinder")
        .font(.puck(15, medium: true))
        .padding(.top, 16)
    }
    .buttonStyle(.plain)
  }

  /// Runs after the scanner closes, so an error alert is not swallowed by the dismissing sheet.
  private func applyScan() {
    if let scan = scannedCode {
      strategyManager.toggleWithQRCode(scan.code, profile: scan.profile, context: context)
    } else if let scanFailure {
      strategyManager.errorMessage = scanFailure
    }
    scannedCode = nil
    scanFailure = nil
  }

  // MARK: - Time

  private var focusedToday: TimeInterval {
    let startOfDay = Calendar.current.startOfDay(for: Date())
    return sessions.reduce(0) { total, session in
      guard let end = session.endTime, end > startOfDay else { return total }
      let focus = SessionTimeCalculator.elapsedFocusTime(for: session, at: end)
      return total + min(focus, end.timeIntervalSince(startOfDay))
    }
  }

  static func shortDuration(_ interval: TimeInterval) -> String {
    let minutes = Int(max(0, interval)) / 60
    return minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h \(minutes % 60)m"
  }

  static func longDuration(_ interval: TimeInterval) -> String {
    let seconds = Int(max(0, interval))
    let (h, m, s) = (seconds / 3600, seconds / 60 % 60, seconds % 60)
    if h > 0 { return "\(h)h \(m)m \(s)s" }
    return m > 0 ? "\(m)m \(s)s" : "\(s)s"
  }
}

/// The soft, moulded brick in the middle of the screen: corner grooves around a wordmark.
struct BrickPuck: View {
  let isLocked: Bool

  private var face: [Color] {
    isLocked
      ? [Color(hex: "#303031"), Color(hex: "#222223")]
      : [Color(hex: "#e6e2df"), Color(hex: "#cbc6c2")]
  }

  private var emboss: Color {
    isLocked ? Color.black.opacity(0.6) : Color(hex: "#8f8985").opacity(0.8)
  }

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 52, style: .continuous)
        .fill(LinearGradient(colors: face, startPoint: .topLeading, endPoint: .bottomTrailing))
        .overlay(
          RoundedRectangle(cornerRadius: 52, style: .continuous)
            .strokeBorder(
              LinearGradient(
                colors: [.white.opacity(isLocked ? 0.14 : 0.9), .black.opacity(0.12)],
                startPoint: .topLeading, endPoint: .bottomTrailing),
              lineWidth: 2)
        )
        .shadow(color: .black.opacity(isLocked ? 0.55 : 0.22), radius: 22, x: 8, y: 20)

      BrickBrackets()
        .stroke(emboss, style: StrokeStyle(lineWidth: 8, lineCap: .round))
        .frame(width: 160, height: 160)

      Text("Brick")
        .font(.system(size: 42, weight: .black))
        .tracking(-2)
        .foregroundStyle(emboss)
    }
    .frame(width: 210, height: 210)
  }
}

/// Four rounded corners of a square.
struct BrickBrackets: Shape {
  func path(in rect: CGRect) -> Path {
    var path = Path()
    let half = rect.width / 2
    for (sx, sy) in [(1.0, 1.0), (-1.0, 1.0), (1.0, -1.0), (-1.0, -1.0)] {
      func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: rect.midX + sx * x * half, y: rect.midY + sy * y * half)
      }
      path.move(to: point(1, 0.48))
      path.addLine(to: point(1, 0.6))
      path.addCurve(to: point(0.6, 1), control1: point(1, 0.86), control2: point(0.86, 1))
      path.addLine(to: point(0.48, 1))
    }
    return path
  }
}

private struct PuckPressStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .scaleEffect(configuration.isPressed ? 0.96 : 1)
      .animation(.spring(duration: 0.25), value: configuration.isPressed)
  }
}
