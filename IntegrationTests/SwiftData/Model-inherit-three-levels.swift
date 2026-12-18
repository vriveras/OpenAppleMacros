// Three-level @Model hierarchy.
import Foundation
import SwiftData

@Model
class Animal {
    var name: String
    init(name: String) { self.name = name }
}

@available(iOS 26, macOS 26, *)
@Model
class Dog: Animal {
    var breed: String
    init(name: String, breed: String) {
        self.breed = breed
        super.init(name: name)
    }
}

@available(iOS 26, macOS 26, *)
@Model
final class Puppy: Dog {
    var ageWeeks: Int
    init(name: String, breed: String, ageWeeks: Int) {
        self.ageWeeks = ageWeeks
        super.init(name: name, breed: breed)
    }
}
