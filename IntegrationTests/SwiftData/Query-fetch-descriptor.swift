// @Query(FetchDescriptor).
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
    static var descriptor: FetchDescriptor<Item> {
        var d = FetchDescriptor<Item>(sortBy: [SortDescriptor(\.name)])
        d.fetchLimit = 10
        return d
    }
    @Query(ItemList.descriptor) var items: [Item]
    var body: some View { Text("\(items.count)") }
}
