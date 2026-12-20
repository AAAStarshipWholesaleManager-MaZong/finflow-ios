import Foundation
import SwiftData

@Model
final class UserProfile {
    @Attribute(.unique) var id: UUID
    var displayName: String
    var currencyCode: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        displayName: String,
        currencyCode: String = "CNY",
        createdAt: Date = .now
    ) {
        self.id = id
        self.displayName = displayName
        self.currencyCode = currencyCode
        self.createdAt = createdAt
    }
}
