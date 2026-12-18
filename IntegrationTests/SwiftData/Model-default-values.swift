// Stored properties with default values, no explicit init.
import Foundation
import SwiftData

@Model
final class Item {
    var name: String = "untitled"
    var count: Int = 3
    var ratio: Double = 0.5
    var done: Bool = false
    var created: Date = Date.now
    var tags: [String] = ["a"]
    var note: String? = nil
    init() {}
}
