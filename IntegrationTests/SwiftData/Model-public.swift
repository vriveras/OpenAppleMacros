// public @Model class with public members.
import Foundation
import SwiftData

@Model
public final class Item {
    public var name: String
    public init(name: String) { self.name = name }
}
