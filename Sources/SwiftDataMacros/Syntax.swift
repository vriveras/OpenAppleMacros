import OpenAppleMacrosBase

extension AttributeSyntax {
    /// `Attribute` for `@Attribute(...)` and `@SwiftData.Attribute(...)`.
    var simpleName: String? {
        if let id = attributeName.as(IdentifierTypeSyntax.self) { return id.name.text }
        if let member = attributeName.as(MemberTypeSyntax.self) { return member.name.text }
        return nil
    }
}

extension WithAttributesSyntax {
    func attribute(named name: String) -> AttributeSyntax? {
        for element in attributes {
            if case .attribute(let attribute) = element, attribute.simpleName == name {
                return attribute
            }
        }
        return nil
    }
}

extension DeclModifierListSyntax {
    func contains(_ keyword: Keyword) -> Bool {
        contains { $0.name.tokenKind == .keyword(keyword) }
    }

    /// `public ` when the type is public or open, else "" (internal and below need no spelling).
    var publicPrefix: String {
        contains(.public) || contains(.open) ? "public " : ""
    }
}

extension PatternBindingSyntax {
    /// The property name without backticks, e.g. `default` for `` `default` ``.
    var plainName: String? {
        pattern.as(IdentifierPatternSyntax.self).map { $0.identifier.text.trimmingBackticks }
    }

    /// The property name as written, for key paths (`\.name`).
    var spelledName: String? {
        pattern.as(IdentifierPatternSyntax.self)?.identifier.trimmed.text
    }

    /// Stored: no accessors, or only observers (willSet/didSet).
    var isStored: Bool {
        guard let accessorBlock else { return true }
        switch accessorBlock.accessors {
        case .getter:
            return false
        case .accessors(let list):
            return list.allSatisfy {
                [.keyword(.willSet), .keyword(.didSet)].contains($0.accessorSpecifier.tokenKind)
            }
        }
    }

    var isOptional: Bool {
        guard let type = typeAnnotation?.type else { return false }
        if type.is(OptionalTypeSyntax.self) || type.is(ImplicitlyUnwrappedOptionalTypeSyntax.self) { return true }
        if let id = type.as(IdentifierTypeSyntax.self), id.name.text == "Optional", id.genericArgumentClause != nil {
            return true
        }
        return false
    }
}

extension VariableDeclSyntax {
    var isStatic: Bool { modifiers.contains(.static) || modifiers.contains(.class) }
    var isLet: Bool { bindingSpecifier.tokenKind == .keyword(.let) }

    /// A property `@Model` persists: an instance stored property that isn't `@Transient`.
    /// Only the first binding counts (`var x: Int, y: Int` persists `x`; the compiler rejects the rest).
    var persistedBinding: PatternBindingSyntax? {
        guard !isStatic, !modifiers.contains(.lazy), attribute(named: "Transient") == nil,
              let binding = bindings.first, binding.plainName != nil, binding.isStored else {
            return nil
        }
        return binding
    }

    /// `@Attribute(.transformable(by: ...))` stores through a value transformer.
    var isTransformable: Bool {
        guard let attribute = attribute(named: "Attribute"),
              case .argumentList(let arguments) = attribute.arguments else {
            return false
        }
        return arguments.contains { argument in
            guard argument.label == nil else { return false }
            let call = argument.expression.as(FunctionCallExprSyntax.self)
            return call?.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "transformable"
        }
    }

    func hasUnlabeledOption(_ option: String, in attributeName: String) -> Bool {
        guard let attribute = attribute(named: attributeName),
              case .argumentList(let arguments) = attribute.arguments else {
            return false
        }
        return arguments.contains {
            $0.label == nil && $0.expression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == option
        }
    }
}

extension String {
    var trimmingBackticks: String {
        hasPrefix("`") && hasSuffix("`") && count >= 2 ? String(dropFirst().dropLast()) : self
    }
}
