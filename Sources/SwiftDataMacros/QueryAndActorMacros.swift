import OpenAppleMacrosBase
import SwiftDiagnostics

/// `@Query var items: [Item]` -> a `SwiftData.Query` stored in `_items`, read through `items`.
struct QueryMacro: AccessorMacro, PeerMacro {
    static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let variable = declaration.as(VariableDeclSyntax.self), variable.bindings.count == 1,
              let binding = variable.bindings.first, let name = binding.plainName else {
            return []
        }
        guard let type = binding.typeAnnotation?.type else {
            context.diagnose(Diagnostic(node: node, message: SwiftDataDiagnostic.queryNeedsType))
            return []
        }
        // SectionedResults<Element, SectionID> names its element; any other result type is a collection.
        let element: String
        if let id = type.as(IdentifierTypeSyntax.self), id.name.text == "SectionedResults",
           let first = id.genericArgumentClause?.arguments.first {
            element = first.argument.trimmedDescription
        } else {
            element = "\(type.trimmedDescription).Element"
        }
        let arguments = node.arguments?.trimmedDescription ?? ""
        return [
            "private(set) var _\(raw: name): SwiftData.Query<\(raw: element), \(raw: type.trimmedDescription)> = .init(\(raw: arguments))"
        ]
    }

    static func expansion(
        of node: AttributeSyntax,
        providingAccessorsOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [AccessorDeclSyntax] {
        guard let variable = declaration.as(VariableDeclSyntax.self), variable.bindings.count == 1,
              let name = variable.bindings.first?.plainName else {
            return []
        }
        return ["get {\n    _\(raw: name).wrappedValue\n}"]
    }
}

/// `@ModelActor actor Worker {}` -> a model executor and container, and the ModelActor conformance.
struct PersistentModelActorMacro: MemberMacro, ExtensionMacro {
    static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let actor = declaration.as(ActorDeclSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: SwiftDataDiagnostic.modelActorRequiresActor))
            return []
        }
        // ponytail: Xcode's output for a public actor isn't in the goldens; public members satisfy ModelActor.
        let access = actor.modifiers.publicPrefix
        return [
            "\(raw: access)nonisolated let modelExecutor: any SwiftData.ModelExecutor",
            "\(raw: access)nonisolated let modelContainer: SwiftData.ModelContainer",
            """
            \(raw: access)init(modelContainer: SwiftData.ModelContainer) {
                let modelContext = ModelContext(modelContainer)
                self.modelExecutor = DefaultSerialModelExecutor(modelContext: modelContext)
                self.modelContainer = modelContainer
            }
            """,
        ]
    }

    static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard declaration.is(ActorDeclSyntax.self), !protocols.isEmpty else { return [] }
        return [extensionDecl("extension \(type.trimmedDescription): SwiftData.ModelActor {\n}")]
    }
}
