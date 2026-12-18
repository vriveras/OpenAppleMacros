// #Index with a compound index.
import Foundation
import SwiftData

@Model
final class Item {
    #Index<Item>([\.name], [\.date, \.score])
    var name: String
    var date: Date
    var score: Int
    init(name: String, date: Date, score: Int) {
        self.name = name
        self.date = date
        self.score = score
    }
}
