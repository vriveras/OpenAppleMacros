import OpenAppleMacrosBase
import SwiftDiagnostics

/// `@Model`: backing data, schema metadata, observation, and the PersistentModel/Observable conformances.
struct PersistentModelMacro: MemberMacro, MemberAttributeMacro, ExtensionMacro {
    static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let classDecl = declaration.as(ClassDeclSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: SwiftDataDiagnostic.modelRequiresClass))
            return []
        }
        let type = classDecl.name.trimmed.text
        let access = classDecl.modifiers.publicPrefix
        // The compiler only asks for the conformances the class doesn't have yet. A @Model subclass inherits
        // PersistentModel, so its absence means "subclass of a @Model class" (the macro can't see types).
        let isSubclass = !protocols.contains { $0.trimmedDescription.hasSuffix("PersistentModel") }

        var properties: [String] = []
        var initializers: [String] = []
        var indexes: [String] = []
        var uniques: [String] = []
        for member in classDecl.memberBlock.members {
            if let variable = member.decl.as(VariableDeclSyntax.self), let binding = variable.persistedBinding,
               let name = binding.plainName, let spelled = binding.spelledName {
                let metadata = (variable.attribute(named: "Attribute") ?? variable.attribute(named: "Relationship"))
                    .map(schemaMetadata) ?? "nil"
                let defaultValue = binding.initializer?.value.trimmedDescription ?? "nil"
                properties.append(
                    "SwiftData.Schema.PropertyMetadata(name: \"\(name)\", keypath: \\\(type).\(spelled), defaultValue: \(defaultValue), metadata: \(metadata))"
                )
                initializers.append("  _\(name) = _SwiftDataNoType()")
                if variable.hasUnlabeledOption("ephemeral", in: "Attribute"), binding.initializer == nil, !binding.isOptional {
                    context.diagnose(Diagnostic(node: variable, message: SwiftDataDiagnostic.ephemeralNeedsDefault(name)))
                }
            } else if let macro = member.decl.as(MacroExpansionDeclSyntax.self),
                      ["Index", "Unique"].contains(macro.macroName.text) {
                let generics = macro.genericArgumentClause?.trimmedDescription ?? "<\(type)>"
                let name = "SwiftData.Schema.\(macro.macroName.text)"
                let block = """
                      if #available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *) {
                        otherProperties.append(
                          SwiftData.Schema.PropertyMetadata(name: "\(name)", keypath: \\SwiftData.Schema.encodingVersion, defaultValue: nil, metadata: \(name)\(generics)(\(macro.arguments.trimmedDescription))))
                      }
                    """
                if macro.macroName.text == "Index" { indexes.append(block) } else { uniques.append(block) }
            }
        }

        let list = properties.map { "    \($0)" }.joined(separator: ",\n")
        // Xcode lists the #Index entries, a newline, then the #Unique ones (so a lone kind leaves a blank line).
        let schemaBody = indexes.isEmpty && uniques.isEmpty
            ? "  return [\n\(list)\n  ]"
            : """
                let storedProperties = [
              \(list)
                ]
                var otherProperties = [SwiftData.Schema.PropertyMetadata]()
              \(indexes.joined(separator: "\n"))
              \(uniques.joined(separator: "\n"))
                return storedProperties + otherProperties
              """
        let schema: DeclSyntax = """
            \(raw: access)\(raw: isSubclass ? "override " : "")class var schemaMetadata: [SwiftData.Schema.PropertyMetadata] {
            \(raw: schemaBody)
            }
            """

        let assignments = initializers.joined(separator: "\n")
        let backingInit: DeclSyntax
        if isSubclass {
            backingInit = """
                \(raw: access)required init(backingData: any SwiftData.BackingData<Root>) {
                \(raw: assignments)
                  _$backingData = backingData._generateCurrentClassBackingData()
                  super.init(backingData: backingData._superClassBackingData(of: \(raw: type).self))
                }
                """
        } else {
            let required = classDecl.modifiers.contains(.final) ? "" : "required "
            backingInit = """
                \(raw: access)\(raw: required)init(backingData: any SwiftData.BackingData<\(raw: type)>) {
                \(raw: assignments)
                  self.persistentBackingData = backingData
                }
                """
        }

        var members: [DeclSyntax] = [
            """
            @Transient
            private var _$backingData: any SwiftData.BackingData<\(raw: type)> = \(raw: type).createBackingData()
            """,
        ]
        if !isSubclass {
            members.append(
                """
                public var persistentBackingData: any SwiftData.BackingData<\(raw: type)> {
                    get {
                        return _$backingData
                    }
                    set {
                        _$backingData = newValue
                    }
                }
                """
            )
        }
        members += [
            schema,
            backingInit,
            "@Transient private let _$observationRegistrar = Observation.ObservationRegistrar()",
            """
            internal nonisolated func access<_M>(
                keyPath: KeyPath<\(raw: type), _M>
            ) {
              _$observationRegistrar.access(self, keyPath: keyPath)
            }
            """,
            """
            internal nonisolated func withMutation<_M, _MR>(
              keyPath: KeyPath<\(raw: type), _M>,
              _ mutation: () throws -> _MR
            ) rethrows -> _MR {
              try _$observationRegistrar.withMutation(of: self, keyPath: keyPath, mutation)
            }
            """,
            "struct _SwiftDataNoType {\n}",
        ]
        return members
    }

    static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingAttributesFor member: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [AttributeSyntax] {
        guard declaration.is(ClassDeclSyntax.self),
              let variable = member.as(VariableDeclSyntax.self), variable.persistedBinding != nil else {
            return []
        }
        return [variable.isTransformable ? "@_TransformablePersistedProperty" : "@_PersistedProperty"]
    }

    static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard declaration.is(ClassDeclSyntax.self) else { return [] }
        let type = type.trimmedDescription
        let wanted = protocols.map(\.trimmedDescription)
        func wants(_ name: String) -> Bool { wanted.contains { $0 == name || $0.hasSuffix(".\(name)") } }

        var extensions: [ExtensionDeclSyntax] = []
        if wants("PersistentModel") {
            extensions.append(extensionDecl("extension \(type): nonisolated SwiftData.PersistentModel {\n}"))
        }
        if wants("Observable") {
            extensions.append(extensionDecl("extension \(type): nonisolated Observation.Observable {\n}"))
        }
        if wants("Sendable") {
            let message = "PersistentModels are not Sendable, consider utilizing a ModelActor or use \(type)'s persistentModelID instead"
            extensions.append(extensionDecl(
                """
                @available(swift, deprecated: 5.9, message: "\(message)")
                @available(*, unavailable, message: "\(message)")
                extension \(type): Sendable {
                }
                """
            ))
        }
        return extensions
    }

    /// `SwiftData.Schema.Attribute(.unique)` from `@Attribute(.unique)`. The attribute name keeps its trailing
    /// trivia, so a bare `@Relationship var x` gives `SwiftData.Schema.Relationship ()`, like Xcode.
    private static func schemaMetadata(_ attribute: AttributeSyntax) -> String {
        let nameToken = attribute.attributeName.lastToken(viewMode: .sourceAccurate)
        let name = (attribute.simpleName ?? "") + (nameToken?.trailingTrivia.description ?? "")
        return "SwiftData.Schema.\(name)(\(attribute.arguments?.trimmedDescription ?? ""))"
    }
}

func extensionDecl(_ source: String) -> ExtensionDeclSyntax {
    DeclSyntax(stringLiteral: source).cast(ExtensionDeclSyntax.self)
}

enum SwiftDataDiagnostic: DiagnosticMessage {
    case modelRequiresClass
    case ephemeralNeedsDefault(String)
    case queryNeedsType
    case modelActorRequiresActor

    var message: String {
        switch self {
        case .modelRequiresClass:
            "'@Model' can only be applied to a class"
        case .ephemeralNeedsDefault(let name):
            "@Attribute(.ephemeral) requires non-optional property '\(name)' to have a default value; this will be an error in a future version"
        case .queryNeedsType:
            "'@Query' requires a stored property with an explicit type, e.g. 'var items: [Item]'"
        case .modelActorRequiresActor:
            "'@ModelActor' can only be applied to an actor"
        }
    }

    var diagnosticID: MessageID {
        MessageID(domain: "SwiftDataMacros", id: "\(self)")
    }

    var severity: DiagnosticSeverity {
        switch self {
        case .ephemeralNeedsDefault: .warning
        default: .error
        }
    }
}
