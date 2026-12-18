// A stored property with a didSet observer.
import Foundation
import SwiftData

@Model
final class Item {
    var name: String {
        didSet { changes += 1 }
    }
    var changes: Int = 0
    init(name: String) { self.name = name }
}
