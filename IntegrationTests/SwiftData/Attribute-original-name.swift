// @Attribute(originalName: "old_value").
import Foundation
import SwiftData

@Model
final class Item {
    @Attribute(originalName: "old_value") var value: String
    init(value: String) { self.value = value }
}
