import Foundation
import Security

/// Small, read-only summary shared with the WidgetKit extension through the
/// app group, with a keychain fallback for free personal-team signatures whose
/// provisioning profile grants a team-wide keychain access group but no App
/// Group. It is written by the app whenever the ledger changes and never writes
/// back to SwiftData.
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

        candidates.append(contentsOf: provisioningProfile.appGroupIDs)

        var seen = Set<String>()
        return candidates.filter { seen.insert($0).inserted }
    }

    private struct ProvisioningProfileInfo {
        var appGroupIDs: [String]
        var teamIdentifiers: [String]

        static let empty = ProvisioningProfileInfo(appGroupIDs: [], teamIdentifiers: [])
    }

    private static let provisioningProfile = loadProvisioningProfileInfo()

    /// Reads the groups and team identifiers from the embedded provisioning
    /// profile. The CMS wrapper is macOS-only, but its payload is an ordinary XML
    /// plist embedded verbatim in the profile. Extracting that payload keeps the
    /// shared file buildable in the iOS widget target.
    private static func loadProvisioningProfileInfo() -> ProvisioningProfileInfo {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let profileData = try? Data(contentsOf: url) else {
            return .empty
        }

        guard let payloadStart = profileData.range(of: Data("<?xml".utf8))?.lowerBound,
              let payloadEnd = profileData.range(
                  of: Data("</plist>".utf8),
                  options: [],
                  in: payloadStart..<profileData.endIndex
              )?.upperBound else {
            return .empty
        }

        let payload = Data(profileData[payloadStart..<payloadEnd])
        guard let propertyList = try? PropertyListSerialization.propertyList(
                  from: payload,
                  options: [],
                  format: nil
              ),
              let plist = propertyList as? [String: Any] else {
            return .empty
        }

        let entitlements = plist["Entitlements"] as? [String: Any] ?? [:]
        let groups = entitlements["com.apple.security.application-groups"] as? [String] ?? []
        let teams = plist["TeamIdentifier"] as? [String] ?? []
        return ProvisioningProfileInfo(appGroupIDs: groups, teamIdentifiers: teams)
    }

    private static var usableAppGroupDefaults: UserDefaults? {
        guard FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: resolvedAppGroupID
        ) != nil else {
            return nil
        }
        return UserDefaults(suiteName: resolvedAppGroupID)
    }

    static func load() -> FinFlowWidgetSnapshot? {
        let data = usableAppGroupDefaults?.data(forKey: snapshotKey) ?? keychainData()
        guard let data else { return nil }
        return try? JSONDecoder().decode(FinFlowWidgetSnapshot.self, from: data)
    }

    static func save(_ snapshot: FinFlowWidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        usableAppGroupDefaults?.set(data, forKey: snapshotKey)
        saveKeychainData(data)
    }

    // MARK: Keychain fallback

    /// Sideloadly's free personal-team profile grants `<TEAMID>.*` in
    /// `keychain-access-groups`. The app and widget extension can then share a
    /// concrete group under that wildcard even though free profiles grant no
    /// App Group. Signed builds with an App Group keep using the defaults path.
    private static let sharedKeychainGroup: String? = {
        guard let teamIdentifier = provisioningProfile.teamIdentifiers.first,
              !teamIdentifier.isEmpty else {
            return nil
        }
        return "\(teamIdentifier).com.finflow.shared"
    }()

    private static let keychainService = "com.finflow.widget"
    private static let keychainAccount = "snapshot.v1"

    private static func keychainBaseQuery() -> [String: Any]? {
        guard let group = sharedKeychainGroup else { return nil }
        return [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecAttrAccessGroup as String: group
        ]
    }

    private static func keychainData() -> Data? {
        guard var query = keychainBaseQuery() else { return nil }
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else {
            return nil
        }
        return result as? Data
    }

    private static func saveKeychainData(_ data: Data) {
        guard let query = keychainBaseQuery() else { return }
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        guard status == errSecItemNotFound else { return }
        var addQuery = query
        addQuery.merge(attributes) { _, new in new }
        _ = SecItemAdd(addQuery as CFDictionary, nil)
    }
}
