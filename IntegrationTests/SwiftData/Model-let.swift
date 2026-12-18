// `let` stored property.
import Foundation
import SwiftData

@Model
final class Item {
    let id: String
    var name: String
    init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}
