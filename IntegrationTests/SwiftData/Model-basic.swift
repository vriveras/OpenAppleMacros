// @Model with one stored property of type Int.
import Foundation
import SwiftData

@Model
final class Item {
    var value: Int
    init(value: Int) { self.value = value }
}
