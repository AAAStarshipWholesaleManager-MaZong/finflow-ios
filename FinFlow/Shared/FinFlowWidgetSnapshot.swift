import Foundation
import Security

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

    /// Reads the groups from the embedded provisioning profile. The profile is
    /// CMS-signed, so decode it with Security rather than searching raw bytes.
    private static func provisioningProfileAppGroupIDs() -> [String] {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let profileData = try? Data(contentsOf: url) else {
            return []
        }

        var decoder: CMSDecoder?
        guard CMSDecoderCreate(&decoder) == errSecSuccess, let decoder else { return [] }
        defer { CFRelease(decoder) }

        let updateStatus: OSStatus = profileData.withUnsafeBytes { rawBuffer in
            guard let baseAddress = rawBuffer.baseAddress else { return errSecParam }
            return CMSDecoderUpdateMessage(decoder, baseAddress, rawBuffer.count)
        }
        guard updateStatus == errSecSuccess,
              CMSDecoderFinalizeMessage(decoder) == errSecSuccess else {
            return []
        }

        var content: CFData?
        guard CMSDecoderCopyContent(decoder, &content) == errSecSuccess,
              let content else {
            return []
        }

        guard let propertyList = try? PropertyListSerialization.propertyList(
                  from: content as Data,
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
}
