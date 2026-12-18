import OpenAppleMacrosBase

/// `@ComputedProperty` (a getter, or getter and setter) and `@DeferredProperty` (an async getter): an
/// `EntityProperty` peer `_name` that reads the property, exposed as `$name`. The property itself is unchanged.
struct EntityPropertyMacro: PeerMacro, AccessorMacro {
    static var formatMode: FormatMode { .disabled }

    static func expansion(of node: AttributeSyntax, providingPeersOf declaration: some DeclSyntaxProtocol, in context: some MacroExpansionContext) throws -> [DeclSyntax] {
        let property = try Property(node, declaration)
        var arguments = ["identifier: \"\(property.name)\""]
        if case .argumentList(let list) = node.arguments {
            arguments += list.map { "\($0.label.map { "\($0.text): " } ?? "")\($0.expression.trimmedDescription)" }
        }
        if property.deferred {
            let effects = (property.throwing ? "try " : "") + "await "
            arguments.append("asyncGetter: { (entity: Self) in\n        \(effects)entity.\(property.name)\n    }")
        } else {
            let owner = context.lexicalContext.reversed().compactMap(typeName).joined(separator: ".")
            arguments.append("\(property.setter ? "getSetter" : "getter"): \\\(owner).\(property.name)")
        }
        let type = property.type
        return [
            "var _\(raw: property.name) = EntityProperty<\(raw: type)>(\(raw: arguments.joined(separator: ", ")))",
            "var $\(raw: property.name): EntityProperty<\(raw: type)> {\n    _\(raw: property.name)\n}",
        ]
    }

    static func expansion(of node: AttributeSyntax, providingAccessorsOf declaration: some DeclSyntaxProtocol, in context: some MacroExpansionContext) throws -> [AccessorDeclSyntax] {
        _ = try Property(node, declaration)
        return []
    }

    private static func typeName(_ node: Syntax) -> String? {
        if let decl = node.as(StructDeclSyntax.self) { return decl.name.text }
        if let decl = node.as(ClassDeclSyntax.self) { return decl.name.text }
        if let decl = node.as(EnumDeclSyntax.self) { return decl.name.text }
        if let decl = node.as(ActorDeclSyntax.self) { return decl.name.text }
        if let decl = node.as(ExtensionDeclSyntax.self) { return decl.extendedType.trimmedDescription }
        return nil
    }

    private struct Property {
        let name: String, type: String
        let deferred: Bool, setter: Bool, throwing: Bool

        init(_ node: AttributeSyntax, _ declaration: some DeclSyntaxProtocol) throws {
            let macro = node.attributeName.trimmedDescription
            deferred = macro == "DeferredProperty"
            guard let variable = declaration.as(VariableDeclSyntax.self), let binding = variable.bindings.first,
                  let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                  let type = binding.typeAnnotation?.type.trimmedDescription else {
                throw error(node, "@\(macro) can only be applied to a variable with an explicit type")
            }
            self.name = name
            self.type = type
            var getter: AccessorDeclSyntax?
            var setter = false
            switch binding.accessorBlock?.accessors {
            case nil:
                throw error(node, "Stored properties are not supported for @\(macro), use @Property")
            case .getter:
                break
            case .accessors(let accessors):
                getter = accessors.first { $0.accessorSpecifier.tokenKind == .keyword(.get) }
                setter = accessors.contains { $0.accessorSpecifier.tokenKind == .keyword(.set) }
            }
            let isAsync = getter?.effectSpecifiers?.asyncSpecifier != nil
            if deferred && !isAsync {
                throw error(node, "Synchronous getters are not supported for @DeferredProperty, use @ComputedProperty")
            }
            self.setter = setter
            throwing = getter?.effectSpecifiers?.throwsClause != nil
        }
    }
}