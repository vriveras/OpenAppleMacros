// @Relationship.
import Foundation
import SwiftData

@Model
final class Parent {
    var name: String
    @Relationship var children: [Child]
    init(name: String) {
        self.name = name
        self.children = []
    }
}

@Model
final class Child {
    var name: String
    init(name: String) { self.name = name }
}
