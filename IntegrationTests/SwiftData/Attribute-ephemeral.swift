// @Attribute(.ephemeral).
import Foundation
import SwiftData

@Model
final class Item {
    @Attribute(.ephemeral) var value: String
    init(value: String) { self.value = value }
}
