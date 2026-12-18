import OpenAppleMacrosBase
import SwiftDiagnostics

/// `@Parameter static var seen: Bool = false` stores its value in `Tips.Parameter` storage, keyed `"+seen"`
/// (`"-seen"` for an instance property).
struct ParameterMacro: AccessorMacro, PeerMacro {
    static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        let (variable, binding, name) = try property(declaration, node)
        let isStatic = variable.modifiers.contains { $0.name.tokenKind == .keyword(.static) }
        let modifiers = variable.modifiers.map { $0.trimmedDescription + " " }.joined()
        let type = binding.typeAnnotation.map { ": Tips.Parameter<\($0.type.trimmedDescription)>" } ?? ""
        var arguments = ["Self.self", "\"\(isStatic ? "+" : "-")\(name)\""]
        if let value = binding.initializer?.value {
            arguments.append(value.trimmedDescription)
        }
        if case .argumentList(let options) = node.arguments {
            arguments += options.map { $0.expression.trimmedDescription }
        }
        let isolation = isStatic ? "nonisolated(unsafe) " : ""
        return [
            "\(raw: modifiers)\(raw: isolation)var $\(raw: name)\(raw: type) = Tips.Parameter(\(raw: arguments.joined(separator: ", ")))"
        ]
    }

    static func expansion(
        of node: AttributeSyntax,
        providingAccessorsOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [AccessorDeclSyntax] {
        let (_, _, name) = try property(declaration, node)
        return [
            """
            get {
                $\(raw: name).wrappedValue
            }
            """,
            """
            set {
                $\(raw: name).wrappedValue = newValue
            }
            """,
        ]
    }

    /// The property, its binding and name. Xcode 27.3 requires a type annotation.
    private static func property(
        _ declaration: some DeclSyntaxProtocol, _ node: AttributeSyntax
    ) throws -> (VariableDeclSyntax, PatternBindingSyntax, String) {
        guard let variable = declaration.as(VariableDeclSyntax.self), let binding = variable.bindings.first,
              let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.trimmed.text,
              binding.typeAnnotation != nil else {
            throw DiagnosticsError(diagnostics: [
                Diagnostic(node: node, message: RuleMessage("Unable to expand due to missing identifier pattern."))
            ])
        }
        return (variable, binding, name)
    }
}