// @Model with one stored property of type Status?.
import Foundation
import SwiftData

@Model
final class Item {
    var value: Status?
    init(value: Status?) { self.value = value }
}

enum Status: String, Codable {
    case todo, done
}
