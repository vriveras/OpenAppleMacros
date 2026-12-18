// #Index and #Unique together.
import Foundation
import SwiftData

@Model
final class Item {
    #Index<Item>([\.name])
    #Unique<Item>([\.name, \.date])
    var name: String
    var date: Date
    var score: Int
    init(name: String, date: Date, score: Int) {
        self.name = name
        self.date = date
        self.score = score
    }
}
