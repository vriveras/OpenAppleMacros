import OpenAppleMacrosBase

/// `@ReportableMetadata`: `metadataDictionary` with the type's non-optional instance properties, keyed by name or
/// `@ReportableMetadataKey("key")`, minus `@ReportableMetadataIgnored` ones.
struct ReportableMetadata: MemberMacro, ExtensionMacro {
    static var formatMode: FormatMode { .disabled }

    static func expansion(of node: AttributeSyntax, providingMembersOf declaration: some DeclGroupSyntax, conformingTo protocols: [TypeSyntax], in context: some MacroExpansionContext) throws -> [DeclSyntax] {
        var entries: [String] = []
        for member in declaration.memberBlock.members {
            guard let variable = member.decl.as(VariableDeclSyntax.self),
                  !variable.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) || $0.name.tokenKind == .keyword(.class) }),
                  !variable.attributes.contains(where: { attributeName($0) == "ReportableMetadataIgnored" }) else {
                continue
            }
            let key = variable.attributes.lazy.compactMap { attribute -> String? in
                guard case .attribute(let attribute) = attribute, attribute.attributeName.trimmedDescription == "ReportableMetadataKey",
                      case .argumentList(let arguments) = attribute.arguments,
                      let literal = arguments.first?.expression.as(StringLiteralExprSyntax.self) else { return nil }
                return literal.segments.trimmedDescription
            }.first
            for binding in variable.bindings {
                // ponytail: Xcode 27.3 leaves optionals out (they aren't ReportableMetadataValues).
                guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                      let type = binding.typeAnnotation?.type,
                      !type.is(OptionalTypeSyntax.self), !type.is(ImplicitlyUnwrappedOptionalTypeSyntax.self) else {
                    continue
                }
                entries.append("\t\t\t\"\(key ?? name)\": ReportableMetadataValue(\(name))")
            }
        }
        let body = entries.isEmpty ? "\t\t\t:" : entries.joined(separator: ",\n")
        return ["public var metadataDictionary: [String: ReportableMetadataValue] {\n\treturn [\n\(raw: body)\n\t\t]\n}"]
    }

    static func expansion(of node: AttributeSyntax, attachedTo declaration: some DeclGroupSyntax, providingExtensionsOf type: some TypeSyntaxProtocol, conformingTo protocols: [TypeSyntax], in context: some MacroExpansionContext) throws -> [ExtensionDeclSyntax] {
        [try ExtensionDeclSyntax("extension \(raw: type.trimmedDescription): StateReporting.ReportableMetadata {\n}")]
    }

    private static func attributeName(_ element: AttributeListSyntax.Element) -> String? {
        if case .attribute(let attribute) = element { return attribute.attributeName.trimmedDescription }
        return nil
    }
}

/// Markers read by `@ReportableMetadata`.
struct ReportableMetadataIgnored: PeerMacro {
    static func expansion(of node: AttributeSyntax, providingPeersOf declaration: some DeclSyntaxProtocol, in context: some MacroExpansionContext) throws -> [DeclSyntax] {
        []
    }
}

struct ReportableMetadataKey: PeerMacro {
    static func expansion(of node: AttributeSyntax, providingPeersOf declaration: some DeclSyntaxProtocol, in context: some MacroExpansionContext) throws -> [DeclSyntax] {
        []
    }
}