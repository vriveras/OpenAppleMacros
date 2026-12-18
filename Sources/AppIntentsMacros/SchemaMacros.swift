import OpenAppleMacrosBase

/// `@AppEntity(schema:)`, `@AppEnum(schema:)`, `@AppIntent(schema:)` and their deprecated `@Assistant*(schema:)`
/// spellings: the schema as a static member of an `AssistantSchema*` conformance, the base protocol (`AppEntity`, ...)
/// if the type doesn't state it, and `@Property`/`@Parameter` on the stored properties of entities and intents.
private enum Schema {
    static func extensions(
        _ kind: String, base: String, legacy: Bool,
        node: AttributeSyntax, declaration: some DeclGroupSyntax, type: some TypeSyntaxProtocol, protocols: [TypeSyntax]
    ) throws -> [ExtensionDeclSyntax] {
        guard case .argumentList(let arguments) = node.arguments, let schema = arguments.first?.expression.trimmedDescription else {
            throw error(node, "@\(node.attributeName.trimmedDescription) requires a schema")
        }
        let name = legacy ? "__assistantSchema\(kind)" : "__appSchema\(kind)"
        let value = legacy ? "AssistantSchema(\(schema))" : "\"\(schema.drop { $0 == "." })\""
        // ponytail: final and the access level are copied as written; `final static` in a final class is Xcode's
        // own (it errors with "static declarations are already final").
        var modifiers = declaration.modifiers.accessPrefix
        if declaration.modifiers.contains(where: { $0.name.tokenKind == .keyword(.final) }) {
            modifiers += "final "
        }
        // Xcode 27.3 gives indexed entities the iOS 27 schema availability.
        let availability = declaration.inheritedNames.contains("IndexedEntity")
            ? "iOS 27.0, macOS 27.0, tvOS 27.0, watchOS 27.0, visionOS 27.0, *"
            : "iOS 18.0, macOS 15.0, tvOS 18.0, watchOS 11.0, visionOS 2.0, *"
        let typeName = type.trimmedDescription
        var result: [ExtensionDeclSyntax] = [
            try ext("""
            @available(\(availability))
            extension \(typeName): AssistantSchema\(kind) {
                \(modifiers)static let \(name) = \(value)
            }
            """)
        ]
        if protocols.contains(where: { $0.trimmedDescription.split(separator: ".").last.map(String.init) == base }) {
            result.append(try ext("extension \(typeName): \(base) {\n}"))
        }
        return result
    }

    /// The attribute for a stored instance `var` without attributes of its own.
    static func attribute(_ name: String, parens: Bool, for member: some DeclSyntaxProtocol) -> [AttributeSyntax] {
        guard let variable = member.as(VariableDeclSyntax.self), variable.bindingSpecifier.tokenKind == .keyword(.var),
              variable.attributes.isEmpty, !variable.modifiers.isStatic,
              variable.bindings.allSatisfy({ $0.accessorBlock == nil }) else {
            return []
        }
        var attribute = AttributeSyntax(attributeName: IdentifierTypeSyntax(name: .identifier(name)))
        if parens {
            attribute.leftParen = .leftParenToken()
            attribute.arguments = .argumentList([])
            attribute.rightParen = .rightParenToken()
        }
        return [attribute]
    }
}

struct AppEntityMacro: ExtensionMacro, MemberAttributeMacro {
    static var formatMode: FormatMode { .disabled }

    static func expansion(of node: AttributeSyntax, attachedTo declaration: some DeclGroupSyntax, providingExtensionsOf type: some TypeSyntaxProtocol, conformingTo protocols: [TypeSyntax], in context: some MacroExpansionContext) throws -> [ExtensionDeclSyntax] {
        try Schema.extensions("Entity", base: "AppEntity", legacy: false, node: node, declaration: declaration, type: type, protocols: protocols)
    }

    static func expansion(of node: AttributeSyntax, attachedTo declaration: some DeclGroupSyntax, providingAttributesFor member: some DeclSyntaxProtocol, in context: some MacroExpansionContext) throws -> [AttributeSyntax] {
        Schema.attribute("Property", parens: false, for: member)
    }
}

struct AppEnumMacro: ExtensionMacro {
    static var formatMode: FormatMode { .disabled }

    static func expansion(of node: AttributeSyntax, attachedTo declaration: some DeclGroupSyntax, providingExtensionsOf type: some TypeSyntaxProtocol, conformingTo protocols: [TypeSyntax], in context: some MacroExpansionContext) throws -> [ExtensionDeclSyntax] {
        try Schema.extensions("Enum", base: "AppEnum", legacy: false, node: node, declaration: declaration, type: type, protocols: protocols)
    }
}

struct AppIntentMacro: ExtensionMacro, MemberAttributeMacro {
    static var formatMode: FormatMode { .disabled }

    static func expansion(of node: AttributeSyntax, attachedTo declaration: some DeclGroupSyntax, providingExtensionsOf type: some TypeSyntaxProtocol, conformingTo protocols: [TypeSyntax], in context: some MacroExpansionContext) throws -> [ExtensionDeclSyntax] {
        try Schema.extensions("Intent", base: "AppIntent", legacy: false, node: node, declaration: declaration, type: type, protocols: protocols)
    }

    static func expansion(of node: AttributeSyntax, attachedTo declaration: some DeclGroupSyntax, providingAttributesFor member: some DeclSyntaxProtocol, in context: some MacroExpansionContext) throws -> [AttributeSyntax] {
        Schema.attribute("Parameter", parens: true, for: member)
    }
}

struct AssistantEntityMacros: ExtensionMacro, MemberAttributeMacro {
    static var formatMode: FormatMode { .disabled }

    static func expansion(of node: AttributeSyntax, attachedTo declaration: some DeclGroupSyntax, providingExtensionsOf type: some TypeSyntaxProtocol, conformingTo protocols: [TypeSyntax], in context: some MacroExpansionContext) throws -> [ExtensionDeclSyntax] {
        try Schema.extensions("Entity", base: "AppEntity", legacy: true, node: node, declaration: declaration, type: type, protocols: protocols)
    }

    static func expansion(of node: AttributeSyntax, attachedTo declaration: some DeclGroupSyntax, providingAttributesFor member: some DeclSyntaxProtocol, in context: some MacroExpansionContext) throws -> [AttributeSyntax] {
        Schema.attribute("Property", parens: true, for: member)
    }
}

struct AssistantEnumMacros: ExtensionMacro {
    static var formatMode: FormatMode { .disabled }

    static func expansion(of node: AttributeSyntax, attachedTo declaration: some DeclGroupSyntax, providingExtensionsOf type: some TypeSyntaxProtocol, conformingTo protocols: [TypeSyntax], in context: some MacroExpansionContext) throws -> [ExtensionDeclSyntax] {
        try Schema.extensions("Enum", base: "AppEnum", legacy: true, node: node, declaration: declaration, type: type, protocols: protocols)
    }
}

struct AssistantIntentMacros: ExtensionMacro, MemberAttributeMacro {
    static var formatMode: FormatMode { .disabled }

    static func expansion(of node: AttributeSyntax, attachedTo declaration: some DeclGroupSyntax, providingExtensionsOf type: some TypeSyntaxProtocol, conformingTo protocols: [TypeSyntax], in context: some MacroExpansionContext) throws -> [ExtensionDeclSyntax] {
        try Schema.extensions("Intent", base: "AppIntent", legacy: true, node: node, declaration: declaration, type: type, protocols: protocols)
    }

    static func expansion(of node: AttributeSyntax, attachedTo declaration: some DeclGroupSyntax, providingAttributesFor member: some DeclSyntaxProtocol, in context: some MacroExpansionContext) throws -> [AttributeSyntax] {
        Schema.attribute("Parameter", parens: true, for: member)
    }
}