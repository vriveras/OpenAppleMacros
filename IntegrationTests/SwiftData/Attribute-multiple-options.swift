// @Attribute(.unique, .spotlight, .preserveValueOnDeletion).
import Foundation
import SwiftData

@Model
final class Item {
    @Attribute(.unique, .spotlight, .preserveValueOnDeletion) var value: String
    init(value: String) { self.value = value }
}
