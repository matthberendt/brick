//
//  ShieldConfigurationExtension.swift
//  FoqosShieldConfig
//
//  Created by Ali Waseem on 2025-08-11.
//

import ManagedSettings
import ManagedSettingsUI
import SwiftUI
import UIKit

// Override the functions below to customize the shields used in various situations.
// The system provides a default appearance for any methods that your subclass doesn't override.
// Make sure that your class name matches the NSExtensionPrincipalClass in your Info.plist.
class ShieldConfigurationExtension: ShieldConfigurationDataSource {
  override func configuration(shielding application: Application) -> ShieldConfiguration {
    if let softUnblockConfiguration = softUnblockConfiguration(for: application, in: nil) {
      return softUnblockConfiguration
    }

    return createCustomShieldConfiguration(
      title: application.localizedDisplayName ?? "App")
  }

  override func configuration(shielding application: Application, in category: ActivityCategory)
    -> ShieldConfiguration
  {
    if let softUnblockConfiguration = softUnblockConfiguration(for: application, in: category) {
      return softUnblockConfiguration
    }

    return createCustomShieldConfiguration(
      title: application.localizedDisplayName ?? "App")
  }

  override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
    return createCustomShieldConfiguration(title: webDomain.domain ?? "Website")
  }

  override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory)
    -> ShieldConfiguration
  {
    return createCustomShieldConfiguration(title: webDomain.domain ?? "Website")
  }

  private func createCustomShieldConfiguration(title: String) -> ShieldConfiguration {
    brickShield(
      title: "\(title) is Bricked",
      subtitle: "Unbrick your phone to use it again.",
      button: "OK")
  }

  /// The near-black locked look shared by every blocked-app screen.
  private func brickShield(
    title: String, subtitle: String, button: String, secondaryButton: String? = nil
  ) -> ShieldConfiguration {
    let primary = UIColor(red: 0.91, green: 0.90, blue: 0.89, alpha: 1)
    let secondary = UIColor(red: 0.55, green: 0.54, blue: 0.53, alpha: 1)

    return ShieldConfiguration(
      backgroundBlurStyle: .systemUltraThinMaterialDark,
      backgroundColor: UIColor(white: 0.137, alpha: 1),
      icon: makeBrickIcon(),
      title: ShieldConfiguration.Label(text: title, color: primary),
      subtitle: ShieldConfiguration.Label(text: subtitle, color: secondary),
      // iOS leaves a blue fringe around the curved ends of this button and offers no border
      // setting. A light fill hides it; a dark one makes it stand out.
      primaryButtonLabel: ShieldConfiguration.Label(
        text: button, color: UIColor(white: 0.12, alpha: 1)),
      primaryButtonBackgroundColor: primary,
      secondaryButtonLabel: secondaryButton.map {
        ShieldConfiguration.Label(text: $0, color: secondary)
      }
    )
  }

  private func softUnblockConfiguration(
    for application: Application,
    in category: ActivityCategory?
  ) -> ShieldConfiguration? {
    guard let session = SoftUnblockGrantStore.activeSession,
      let snapshot = SharedData.snapshot(for: session.profileId.uuidString),
      let presentation = softUnblockPresentation(
        for: application,
        in: category,
        profile: snapshot
      ),
      !SoftUnblockGrantStore.hasActiveGrant(
        for: presentation.resource,
        profileId: session.profileId
      )
    else {
      return nil
    }

    let configuration = SoftUnblockStrategyData.decode(snapshot.strategyData)
    guard session.remainingUnblockCount > 0 else {
      return exhaustedSoftUnblockConfiguration(session: session)
    }

    let accessMinutes = configuration.accessDurationInMinutes
    let buttonText = "Open for \(accessMinutes)m"
    var allowanceLines = [
      "\(presentation.resourceName) (\(session.remainingUnblockCount)/\(session.maximumUnblockCount))",
      breakAllowanceIndicator(for: session),
    ]
    if let resetDescription = allowanceResetDescription(for: session) {
      allowanceLines.append(resetDescription)
    }
    return brickShield(
      title: "\(presentation.resourceName) is Bricked",
      subtitle: allowanceLines.joined(separator: "\n"),
      button: buttonText,
      secondaryButton: "Back")
  }

  private func exhaustedSoftUnblockConfiguration(
    session: SoftUnblockSessionState
  ) -> ShieldConfiguration {
    let usageText =
      session.maximumUnblockCount == 1
      ? "You already used your open for this session."
      : "You used all \(session.maximumUnblockCount) opens for this session."
    let subtitle = [usageText, allowanceResetDescription(for: session)]
      .compactMap { $0 }
      .joined(separator: " ")

    return brickShield(title: "No opens left", subtitle: subtitle, button: "Back")
  }

  private func allowanceResetDescription(for session: SoftUnblockSessionState) -> String? {
    guard session.allowanceResetIntervalInHours != nil,
      let nextAllowanceResetAt = session.nextAllowanceResetAt
    else {
      return nil
    }

    let remainingMinutes = max(
      Int(ceil(nextAllowanceResetAt.timeIntervalSinceNow / 60)),
      1
    )
    if remainingMinutes >= 60 {
      return "Resets in \(remainingMinutes / 60)h"
    }
    return "Resets in \(remainingMinutes)m"
  }

  private func breakAllowanceIndicator(for session: SoftUnblockSessionState) -> String {
    let availableBreaks = Array(
      repeating: "●",
      count: session.remainingUnblockCount
    )
    let usedBreaks = Array(
      repeating: "○",
      count: session.maximumUnblockCount - session.remainingUnblockCount
    )
    return (availableBreaks + usedBreaks).joined(separator: "  ")
  }

  private func softUnblockPresentation(
    for application: Application,
    in category: ActivityCategory?,
    profile: SharedData.ProfileSnapshot
  ) -> (resource: SoftUnblockResource, resourceName: String)? {
    if let categoryToken = category?.token {
      guard !profile.enableAllowMode else { return nil }

      let categoryName = category?.localizedDisplayName ?? "this category"
      return (
        resource: .category(categoryToken),
        resourceName: categoryName
      )
    }

    guard let applicationToken = application.token else { return nil }
    let applicationName = application.localizedDisplayName ?? "this app"
    return (
      resource: .application(applicationToken),
      resourceName: applicationName
    )
  }

  private func makeBrickIcon() -> UIImage {
    let size: CGFloat = 120
    return UIGraphicsImageRenderer(size: CGSize(width: size, height: size)).image { _ in
      UIColor(white: 0.19, alpha: 1).setFill()
      UIBezierPath(
        roundedRect: CGRect(x: 0, y: 0, width: size, height: size), cornerRadius: 30
      ).fill()

      let brackets = UIBezierPath()
      let half = size * 0.38
      for (sx, sy) in [(1.0, 1.0), (-1.0, 1.0), (1.0, -1.0), (-1.0, -1.0)] {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
          CGPoint(x: size / 2 + sx * x * half, y: size / 2 + sy * y * half)
        }
        brackets.move(to: point(1, 0.48))
        brackets.addLine(to: point(1, 0.6))
        brackets.addCurve(
          to: point(0.6, 1), controlPoint1: point(1, 0.86), controlPoint2: point(0.86, 1))
        brackets.addLine(to: point(0.48, 1))
      }
      brackets.lineWidth = 5
      brackets.lineCapStyle = .round
      let ink = UIColor(white: 0.82, alpha: 1)
      ink.setStroke()
      brackets.stroke()

      let word = NSAttributedString(
        string: "Brick",
        attributes: [
          .font: UIFont.systemFont(ofSize: 24, weight: .black), .foregroundColor: ink, .kern: -1,
        ])
      let bounds = word.size()
      word.draw(at: CGPoint(x: (size - bounds.width) / 2, y: (size - bounds.height) / 2))
    }
  }
}
