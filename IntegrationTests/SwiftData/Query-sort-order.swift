// @Query(sort:order:).
import Foundation
import SwiftData
import SwiftUI

@Model
final class Item {
    var name: String
    var score: Int
    var rank: Int?
    var group: String
    var section: String?
    init(name: String, score: Int) {
        self.name = name
        self.score = score
        self.group = ""
    }
}

struct ItemList: View {
    @Query(sort: \Item.score, order: .reverse) var items: [Item]
    var body: some View { Text("\(items.count)") }
}
