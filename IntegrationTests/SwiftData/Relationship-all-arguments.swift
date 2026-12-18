// @Relationship(.unique, deleteRule: .cascade, minimumModelCount: 0, maximumModelCount: 10, originalName: "kids", hashModifier: "v2").
import Foundation
import SwiftData

@Model
final class Parent {
    var name: String
    @Relationship(.unique, deleteRule: .cascade, minimumModelCount: 0, maximumModelCount: 10, originalName: "kids", hashModifier: "v2") var children: [Child]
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
