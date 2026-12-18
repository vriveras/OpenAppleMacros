import OpenAppleMacrosBase

/// `@UnionValue enum E { case a(A); case b(B) }`: an intent value that is one of its cases' payloads, with a resolver
/// per case and (iOS 27) an `AppUnionValue` cases enum.
struct _UnionValueMacro: ExtensionMacro {
    static var formatMode: FormatMode { .disabled }

    static func expansion(of node: AttributeSyntax, attachedTo declaration: some DeclGroupSyntax, providingExtensionsOf type: some TypeSyntaxProtocol, conformingTo protocols: [TypeSyntax], in context: some MacroExpansionContext) throws -> [ExtensionDeclSyntax] {
        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else {
            throw error(node, "@UnionValue can only be applied to enums")
        }
        let cases = enumDecl.memberBlock.members.flatMap { $0.decl.as(EnumCaseDeclSyntax.self)?.elements ?? [] }
        var values: [(name: String, label: String?, type: String)] = []
        for element in cases {
            guard let parameters = element.parameterClause?.parameters, parameters.count == 1, let parameter = parameters.first else {
                throw error(node, "@UnionValue requires that each enum case have exactly one associated value")
            }
            values.append((element.name.text, parameter.firstName?.text, parameter.type.trimmedDescription))
        }
        let pub = enumDecl.modifiers.accessPrefix
        let typeName = type.trimmedDescription
        func resolver(_ type: String) -> String { type.filter { $0.isLetter || $0.isNumber || $0 == "_" } + "Resolver" }
        func label(_ value: (name: String, label: String?, type: String)) -> String { value.label.map { "\($0): " } ?? "" }
        var lines = ["nonisolated extension \(typeName): _IntentValueRepresentable {"]
        lines.append("    \(pub)static var allIntentValueTypes: [any _IntentValue.Type] {")
        lines.append("        [\(values.map { "\($0.type).self" }.joined(separator: ", "))]")
        lines.append("    }")
        lines.append("    \(pub)var asIntentValue: any _IntentValue {")
        lines.append("        switch self {")
        for value in values {
            lines.append("        case let .\(value.name)(\(label(value))_1):")
            lines.append("            return _1")
        }
        lines.append("        }")
        lines.append("    }")
        lines.append("    @ResolverSpecificationBuilder<Self> \(pub)static var defaultResolverSpecification: some ResolverSpecification {")
        lines += values.map { "        \(resolver($0.type))()" }
        lines.append("    }")
        for value in values {
            lines.append("    struct \(resolver(value.type)): AppIntents.Resolver {")
            lines.append("        func resolve(from input: \(value.type), context: IntentParameterContext<\(typeName)>) async throws -> \(typeName)? {")
            lines.append("            .\(value.name)(\(label(value))input)")
            lines.append("        }")
            lines.append("    }")
        }
        lines.append("}")
        let casesName = "\(enumDecl.name.text)Cases"
        var unionLines = [
            "@available(macOS 27.0, *) @available(iOS 27.0, *) @available(watchOS 27.0, *) @available(tvOS 27.0, *) @available(visionOS 27.0, *) nonisolated extension \(typeName): AppUnionValue {",
            "    \(pub)typealias Cases = \(casesName)",
            "    \(pub)enum \(casesName): String, AppUnionValueCasesProviding {",
            "        \(pub)typealias UnionValue = \(typeName)",
        ]
        unionLines += values.map { "        case `\($0.name)`" }
        unionLines += ["    }", "}"]
        return [
            try ext(lines.joined(separator: "\n")),
            try ext(unionLines.joined(separator: "\n")),
        ]
    }
}