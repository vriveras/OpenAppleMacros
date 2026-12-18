import OpenAppleMacrosBase

/// `@_PersistedProperty`, added by `@Model` to each persisted stored property.
struct PersistedPropertyMacro: AccessorMacro, PeerMacro {
    static func expansion(
        of node: AttributeSyntax,
        providingAccessorsOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [AccessorDeclSyntax] {
        persistedAccessors(declaration, transformable: false)
    }

    static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        persistedPeer(declaration)
    }
}

/// `@_TransformablePersistedProperty`, for `@Attribute(.transformable(by:))` properties.
struct TransformablePersistedPropertyMacro: AccessorMacro, PeerMacro {
    static func expansion(
        of node: AttributeSyntax,
        providingAccessorsOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [AccessorDeclSyntax] {
        persistedAccessors(declaration, transformable: true)
    }

    static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        persistedPeer(declaration)
    }
}

/// `_<name>` placeholder storage, so `init` accessors have something to initialize.
private func persistedPeer(_ declaration: some DeclSyntaxProtocol) -> [DeclSyntax] {
    // Multiple bindings: like Xcode, the first binding names the storage (the compiler then rejects the decl).
    guard let variable = declaration.as(VariableDeclSyntax.self),
          let binding = variable.bindings.first, let name = binding.plainName else {
        return []
    }
    let optional = binding.isOptional ? "?" : ""
    let initial = binding.initializer != nil ? " = _SwiftDataNoType()" : ""
    return ["@Transient\nprivate var _\(raw: name): _SwiftDataNoType\(raw: optional)\(raw: initial)"]
}

private func persistedAccessors(_ declaration: some DeclSyntaxProtocol, transformable: Bool) -> [AccessorDeclSyntax] {
    guard let variable = declaration.as(VariableDeclSyntax.self), variable.bindings.count == 1,
          let binding = variable.bindings.first, let name = binding.plainName, let spelled = binding.spelledName else {
        return []
    }
    let kind = transformable ? "TransformableValue" : "Value"
    var accessors: [AccessorDeclSyntax] = [
        """
        @storageRestrictions(accesses: _$backingData, initializes: _\(raw: name))
        init(initialValue) {
            _$backingData.set\(raw: kind)(forKey: \\.\(raw: spelled), to: initialValue)
            _\(raw: name) = _SwiftDataNoType()
        }
        """,
        """
        get {
            _$observationRegistrar.access(self, keyPath: \\.\(raw: spelled))
            return self.get\(raw: kind)(forKey: \\.\(raw: spelled))
        }
        """,
    ]
    if !variable.isLet {
        accessors.append(
            """
            set {
                _$observationRegistrar.withMutation(of: self, keyPath: \\.\(raw: spelled)) {
                    self.set\(raw: kind)(forKey: \\.\(raw: spelled), to: newValue)
                }
            }
            """
        )
    }
    return accessors
}

/// `@Attribute`, `@Relationship` and `@Transient` are markers: `@Model` reads them, they expand to nothing.
struct AttributePropertyMacro: PeerMacro {
    static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        []
    }
}

struct RelationshipPropertyMacro: PeerMacro {
    static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        []
    }
}

struct TransientPropertyMacro: PeerMacro {
    static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        []
    }
}

/// `#Unique` and `#Index` are markers too: `@Model` folds them into `schemaMetadata`.
struct UniqueConstraintsMacro: DeclarationMacro {
    static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        []
    }
}

struct IndexMacro: DeclarationMacro {
    static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        []
    }
}
