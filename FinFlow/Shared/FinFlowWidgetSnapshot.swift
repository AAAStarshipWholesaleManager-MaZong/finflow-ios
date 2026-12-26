import Foundation

/// Small, read-only summary shared with the WidgetKit extension through the
/// app group. It is written by the app whenever the ledger changes and never
/// writes back to SwiftData.
struct FinFlowWidgetSnapshot: Codable, Equatable {
    var totalBalance: Decimal
    var monthIncome: Decimal
    var monthExpense: Decimal
    var monthNet: Decimal
    var accountCount: Int
    var hasAccounts: Bool
    var overallBudgetLimit: Decimal?
    var overallBudgetSpent: Decimal?
    var updatedAt: Date
    var currencyCode: String

    static let placeholder = FinFlowWidgetSnapshot(
        totalBalance: Decimal(28_560),
        monthIncome: Decimal(8_500),
        monthExpense: Decimal(3_240),
        monthNet: Decimal(5_260),
        accountCount: 4,
        hasAccounts: true,
        overallBudgetLimit: Decimal(3_800),
        overallBudgetSpent: Decimal(3_240),
        updatedAt: .now,
        currencyCode: "CNY"
    )
}

enum FinFlowWidgetStore {
    static let appGroupID = "group.com.finflow.shared"
    static let snapshotKey = "finflow.widget.snapshot.v1"

    /// The group the running code signature actually grants. Xcode installs
    /// use `group.com.finflow.shared` directly. Re-signing tools can rename the
    /// group (SideStore uses `<group>.<TEAMID>`) while Sideloadly only carries
    /// over groups advertised by the binary's code-signature entitlements, so
    /// resolve the granted group once and use the same value in app and widget.
    static let resolvedAppGroupID = resolveAppGroupID()

    private static func resolveAppGroupID() -> String {
        for candidate in candidateAppGroupIDs
        where FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: candidate) != nil {
            return candidate
        }
        return appGroupID
    }

    private static var candidateAppGroupIDs: [String] {
        var candidates = [appGroupID]

        // AltStore and SideStore can inject the approved group list here.
        if let groups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] {
            candidates.append(contentsOf: groups)
        }
        if let groups = UserDefaults.standard.stringArray(forKey: "ALTAppGroups") {
            candidates.append(contentsOf: groups)
        }

        candidates.append(contentsOf: provisioningProfileAppGroupIDs())

        var seen = Set<String>()
        return candidates.filter { seen.insert($0).inserted }
    }

    /// Reads the groups from the embedded provisioning profile. The CMS wrapper
    /// is macOS-only, but its payload is an ordinary XML plist, which is embedded
    /// verbatim in the profile. Extracting that payload keeps the shared file
    /// buildable in the iOS widget target.
    private static func provisioningProfileAppGroupIDs() -> [String] {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let profileData = try? Data(contentsOf: url) else {
            return []
        }

        guard let payloadStart = profileData.range(of: Data("<?xml".utf8))?.lowerBound,
              let payloadEnd = profileData.range(
                  of: Data("</plist>".utf8),
                  options: [],
                  in: payloadStart..<profileData.endIndex
              )?.upperBound else {
            return []
        }

        let payload = Data(profileData[payloadStart..<payloadEnd])
        guard let propertyList = try? PropertyListSerialization.propertyList(
                  from: payload,
                  options: [],
                  format: nil
              ),
              let plist = propertyList as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String]
        else {
            return []
        }
        return groups
    }

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: resolvedAppGroupID)
    }

    static func load() -> FinFlowWidgetSnapshot? {
        guard let data = defaults?.data(forKey: snapshotKey) else { return nil }
        return try? JSONDecoder().decode(FinFlowWidgetSnapshot.self, from: data)
    }

    static func save(_ snapshot: FinFlowWidgetSnapshot) {
        guard let defaults, let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: snapshotKey)
    }

    /// Removes the shared summary when nobody is signed in so the Home Screen
    /// widget never exposes a previous user's balances.
    static func clear() {
        defaults?.removeObject(forKey: snapshotKey)
    }
}
