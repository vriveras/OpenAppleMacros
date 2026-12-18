// @Attribute(.externalStorage).
import Foundation
import SwiftData

@Model
final class Item {
    @Attribute(.externalStorage) var value: Data
    init(value: Data) { self.value = value }
}
