import OpenAppleMacrosBase
import SwiftDiagnostics

/// `#Rule(input) { body }` builds a `Tips.Rule` whose body is a predicate over the input's value.
/// With several inputs, the body's top-level `&&` (or `||`) clauses each become one single-input rule, combined
/// with `Tips.Rule(.conjunction, [...])` (or `.disjunction`).
struct RuleMacro: ExpressionMacro {
    static var formatMode: FormatMode { .disabled }

    static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
        var inputs = Array(node.arguments)
        var closure = node.trailingClosure
        if closure == nil, let last = inputs.last?.expression.as(ClosureExprSyntax.self) {
            closure = last
            inputs.removeLast()
        }
        guard let closure else {
            throw DiagnosticsError(diagnostics: [Diagnostic(node: node, message: RuleMessage("#Rule requires a closure"))])
        }
        if let filter = filterCall(in: closure) {
            throw DiagnosticsError(diagnostics: [
                Diagnostic(node: filter, message: RuleMessage("The filter function is not supported in this rule."))
            ])
        }
        guard inputs.count > 1 else {
            let input = inputs.map { $0.expression.trimmedDescription }.joined()
            return "Tips.Rule(\(raw: input)) \(try ruleClosureExpansion(closure))"
        }
        do {
            return try compoundExpansion(inputs: inputs.map(\.expression), closure: closure)
        } catch {
            // On a node of a fresh tree, so the compiler reports it without a location (`<unknown>:0`), as Xcode
            // does. (`node.detached` wouldn't do: the macro node is the plugin's root, so it keeps its identity.)
            throw DiagnosticsError(diagnostics: [
                Diagnostic(node: TokenSyntax.identifier("Rule"), message: RuleMessage("failed to expand compound rule: \(error)"))
            ])
        }
    }

    private static func compoundExpansion(inputs: [ExprSyntax], closure: ClosureExprSyntax) throws -> ExprSyntax {
        let names = parameterNames(closure, count: inputs.count)
        guard closure.statements.count == 1, let body = closure.statements.first?.item.as(ExprSyntax.self) else {
            throw DiagnosticsError(diagnostics: [Diagnostic(node: closure.detached, message: RuleMessage("unable to expand compound rule"))])
        }
        let (operation, clauses) = split(body)
        var rules: [String] = []
        for clause in clauses {
            let detached = clause.detached
            guard let reference = inputReference(detached, names: names), let index = names.firstIndex(of: reference.baseName.text) else {
                let point = firstReference(detached).map(Syntax.init) ?? Syntax(detached)
                throw DiagnosticsError(diagnostics: [
                    Diagnostic(node: point, message: RuleMessage("unable to expand input for \(clause)"))
                ])
            }
            var single: ClosureExprSyntax
            if closure.signature == nil {
                // `$1 > 0` becomes `$0 > 0` in its own rule.
                single = ExprSyntax("{ _ }").cast(ClosureExprSyntax.self)
                single.statements = [CodeBlockItemSyntax(item: .expr(ShorthandRenamer(from: names[index]).rewrite(clause.trimmed).cast(ExprSyntax.self)))]
            } else {
                single = ExprSyntax("{ (\(raw: names[index])) in _ }").cast(ClosureExprSyntax.self)
                single.statements = [CodeBlockItemSyntax(item: .expr(clause.trimmed))]  // keeps the folded operators
            }
            let translated = try ruleClosureExpansion(single, indentLevel: 2)
            rules.append("        Tips.Rule(\(inputs[index].trimmedDescription)) \(translated)")
        }
        return "Tips.Rule(.\(raw: operation), [\n\(raw: rules.joined(separator: ",\n"))\n    ])"
    }

    /// `a, b in` / `(a, b) in`; without a signature, `$0`, `$1`, ...
    private static func parameterNames(_ closure: ClosureExprSyntax, count: Int) -> [String] {
        switch closure.signature?.parameterClause {
        case .simpleInput(let list):
            return list.map(\.name.text)
        case .parameterClause(let clause):
            return clause.parameters.map { ($0.secondName ?? $0.firstName).text }
        case nil:
            return (0..<count).map { "$\($0)" }
        }
    }

    /// The top-level `&&` (or `||`) clauses, left to right. Parenthesized clauses are dropped, as by Xcode 27.3.
    private static func split(_ body: ExprSyntax) -> (String, [ExprSyntax]) {
        guard let infix = body.as(InfixOperatorExprSyntax.self),
              let op = infix.operator.as(BinaryOperatorExprSyntax.self)?.operator.text, op == "&&" || op == "||" else {
            return ("conjunction", [body])
        }
        func flatten(_ expr: ExprSyntax) -> [ExprSyntax] {
            if let infix = expr.as(InfixOperatorExprSyntax.self),
               infix.operator.as(BinaryOperatorExprSyntax.self)?.operator.text == op {
                return flatten(infix.leftOperand) + flatten(infix.rightOperand)
            }
            return expr.is(TupleExprSyntax.self) ? [] : [expr]
        }
        return (op == "&&" ? "conjunction" : "disjunction", flatten(body))
    }

    /// The input a clause is about: its first reference to an input, used as an operand or a member's base.
    private static func inputReference(_ node: some SyntaxProtocol, names: [String]) -> DeclReferenceExprSyntax? {
        if let reference = node.as(DeclReferenceExprSyntax.self), names.contains(reference.baseName.text) {
            let parent = reference.parent
            guard parent?.is(InfixOperatorExprSyntax.self) == true || parent?.is(MemberAccessExprSyntax.self) == true else {
                return nil
            }
            return reference
        }
        for child in node.children(viewMode: .sourceAccurate) {
            if let reference = inputReference(child, names: names) { return reference }
        }
        return nil
    }

    /// The name of the first `.filter` call (donation filters aren't rules).
    private static func filterCall(in node: some SyntaxProtocol) -> TokenSyntax? {
        if let call = node.as(FunctionCallExprSyntax.self),
           let member = call.calledExpression.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "filter" {
            return member.declName.baseName
        }
        for child in node.children(viewMode: .sourceAccurate) {
            if let name = filterCall(in: child) { return name }
        }
        return nil
    }

    private static func firstReference(_ node: some SyntaxProtocol) -> DeclReferenceExprSyntax? {
        if let reference = node.as(DeclReferenceExprSyntax.self) { return reference }
        for child in node.children(viewMode: .sourceAccurate) {
            if let reference = firstReference(child) { return reference }
        }
        return nil
    }
}

/// Renames the shorthand argument `$N` of one rule's input to `$0`.
private final class ShorthandRenamer: SyntaxRewriter {
    let from: String

    init(from: String) {
        self.from = from
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: DeclReferenceExprSyntax) -> ExprSyntax {
        guard node.baseName.text == from else { return ExprSyntax(node) }
        return ExprSyntax(node.with(\.baseName, node.baseName.with(\.tokenKind, .dollarIdentifier("$0"))))
    }
}

struct RuleMessage: DiagnosticMessage {
    let message: String
    var diagnosticID: MessageID { MessageID(domain: "TipKitMacros", id: "Rule") }
    var severity: DiagnosticSeverity { .error }

    init(_ message: String) {
        self.message = message
    }
}
