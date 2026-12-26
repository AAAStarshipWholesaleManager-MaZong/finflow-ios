import Foundation
import SwiftData

@Model
final class UserProfile {
    @Attribute(.unique) var id: UUID
    var displayName: String
    var currencyCode: String
    var createdAt: Date

    // Optional personal-space fields. All are optional so the existing store
    // migrates lightly and users can clear every non-essential detail.
    var bio: String?
    var birthday: Date?
    var countryCode: String?
    var city: String?
    var timezoneIdentifier: String?
    var avatarFileName: String?

    init(
        id: UUID = UUID(),
        displayName: String,
        currencyCode: String = "CNY",
        createdAt: Date = .now,
        bio: String? = nil,
        birthday: Date? = nil,
        countryCode: String? = nil,
        city: String? = nil,
        timezoneIdentifier: String? = nil,
        avatarFileName: String? = nil
    ) {
        self.id = id
        self.displayName = displayName
        self.currencyCode = currencyCode
        self.createdAt = createdAt
        self.bio = bio
        self.birthday = birthday
        self.countryCode = countryCode
        self.city = city
        self.timezoneIdentifier = timezoneIdentifier
        self.avatarFileName = avatarFileName
    }
}
