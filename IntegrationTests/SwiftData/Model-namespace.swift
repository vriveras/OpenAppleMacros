// @Model class nested inside an enum namespace.
import Foundation
import SwiftData

enum Store {
    @Model
    final class Item {
        var name: String
        init(name: String) { self.name = name }
    }
}
