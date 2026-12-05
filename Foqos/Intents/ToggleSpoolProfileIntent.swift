import AppIntents
import SwiftData

/// Lock/unlock action for a Shortcuts NFC automation. Bambu Lab spool tags are MIFARE Classic,
/// which the system's NFC automation can recognize, so the automation does the scanning and
/// runs this intent.
struct ToggleSpoolProfileIntent: LiveActivityIntent {
  @Dependency(key: "ModelContainer")
  private var modelContainer: ModelContainer

  @Parameter(title: "Profile") var profile: BlockedProfileEntity

  static var title: LocalizedStringResource = "Lock or Unlock with Spool"
  static var description = IntentDescription(
    "Start the profile if it is off, or stop it if it is on. Use it in an NFC automation for a Bambu Lab filament spool."
  )
  static var openAppWhenRun: Bool = false

  static var parameterSummary: some ParameterSummary {
    Summary("Lock or unlock \(\.$profile)")
  }

  // No dialog: the automation runs on every tap, and a dialog would show as a banner each time.
  // Failures still surface, because they are thrown.
  @MainActor
  func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
    let isLocked = try StrategyManager.shared.toggleProfileFromControl(
      profileID: profile.id, context: modelContainer.mainContext
    )

    return .result(value: isLocked)
  }
}
