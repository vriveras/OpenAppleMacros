// Relationship declared on a subclass.
import Foundation
import SwiftData

@Model
class Animal {
    var name: String
    init(name: String) { self.name = name }
}

@Model
final class Owner {
    var name: String
    init(name: String) { self.name = name }
}

@available(iOS 26, macOS 26, *)
@Model
final class Dog: Animal {
    @Relationship(deleteRule: .nullify) var owner: Owner?
    init(name: String) { super.init(name: name) }
}
