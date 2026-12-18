// @Query(sort:sectionBy: String).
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
    @Query(sort: \Item.name, sectionBy: \Item.group) var items: SectionedResults<Item, String>
    var body: some View { Text("\(items.count)") }
}
