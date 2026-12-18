// @Transient stored property with a default.
import Foundation
import SwiftData

@Model
final class Item {
    var name: String
    @Transient var cache: Int = 0
    init(name: String) { self.name = name }
}
