// Two properties in one `var` declaration.
import Foundation
import SwiftData

@Model
final class Item {
    var x: Int, y: Int
    init(x: Int, y: Int) {
        self.x = x
        self.y = y
    }
}
