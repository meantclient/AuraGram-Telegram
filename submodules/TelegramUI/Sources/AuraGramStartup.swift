// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import UIKit

/// Personal sideload builds have no extensions and may have no App Group entitlement.
enum AuraGramStartup {
    static var isPersonalTest: Bool {
        return Bundle.main.object(forInfoDictionaryKey: "AuraGramPersonalTest") as? Bool == true
    }

    private static var stages: [String] = []

    static func record(_ stage: String) {
        guard isPersonalTest else { return }
        stages.append(stage)
        guard let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first,
              let data = try? JSONSerialization.data(withJSONObject: ["stages": stages]) else { return }
        try? data.write(to: directory.appendingPathComponent("auragram-startup.json"), options: .atomic)
    }

    static func storageURL(sharedURL: URL?) throws -> URL? {
        guard isPersonalTest else { return sharedURL }
        var sharedURL = sharedURL
        #if targetEnvironment(simulator)
        // CI exercises the same missing-entitlement branch without altering other builds.
        if ProcessInfo.processInfo.environment["AURAGRAM_FORCE_PRIVATE_STORAGE"] == "1" {
            sharedURL = nil
        }
        #endif
        if let sharedURL { return sharedURL }
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let directory = support.appendingPathComponent("AuraGram", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        record("private-storage")
        return directory
    }

    static func showFailure(window: UIWindow?, code: String) {
        record("failure-" + code)
        let controller = UIViewController()
        controller.view.backgroundColor = .systemBackground
        let label = UILabel()
        label.text = "AuraGram\nНе удалось запустить приложение.\nКод: \(code)"
        label.textColor = .label
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        controller.view.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: controller.view.leadingAnchor, constant: 24),
            label.trailingAnchor.constraint(equalTo: controller.view.trailingAnchor, constant: -24),
            label.centerYAnchor.constraint(equalTo: controller.view.centerYAnchor)
        ])
        window?.rootViewController = controller
    }
}
