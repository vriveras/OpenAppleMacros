import OpenAppleMacrosBase
import SwiftDiagnostics

struct AppIntentsMessage: DiagnosticMessage {
    let message: String
    var diagnosticID: MessageID { MessageID(domain: "AppIntentsMacros", id: message) }
    var severity: DiagnosticSeverity { .error }
}

/// An extension from source text (with ormatMode .disabled, as written).
func ext(_ source: String) throws -> ExtensionDeclSyntax {
    try ExtensionDeclSyntax("\(raw: source)")
}

func error(_ node: some SyntaxProtocol, _ message: String) -> DiagnosticsError {
    DiagnosticsError(diagnostics: [Diagnostic(node: node, message: AppIntentsMessage(message: message))])
}

extension DeclModifierListSyntax {
    /// `public `, `package `, ... (the type's access level, for members that must match it), or "".
    var accessPrefix: String {
        let levels: Set<String> = ["public", "package", "open"]
        return first { levels.contains($0.name.text) }.map { ($0.name.text == "open" ? "public" : $0.name.text) + " " } ?? ""
    }

    var isStatic: Bool {
        contains { $0.name.tokenKind == .keyword(.static) || $0.name.tokenKind == .keyword(.class) }
    }
}

extension DeclGroupSyntax {
    var inheritedNames: [String] {
        inheritanceClause?.inheritedTypes.map { $0.type.trimmedDescription.split(separator: ".").last.map(String.init) ?? "" } ?? []
    }
}