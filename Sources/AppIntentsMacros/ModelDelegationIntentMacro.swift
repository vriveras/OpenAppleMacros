import OpenAppleMacrosBase

/// `@_ModelDelegationIntent`: the prompt, conversation and configuration parameters, and a `perform()` that forwards
/// them (with the intent's `responseStream`) to `perform(prompt:conversationIdentifier:responseStream:configuration:)`.
struct ModelDelegationIntentMacro: MemberMacro, ExtensionMacro {
    static var formatMode: FormatMode { .disabled }

    static func expansion(of node: AttributeSyntax, providingMembersOf declaration: some DeclGroupSyntax, conformingTo protocols: [TypeSyntax], in context: some MacroExpansionContext) throws -> [DeclSyntax] {
        [
            "@IntentParameter var prompt: IntentPrompt",
            "@IntentParameter var conversationIdentifier: String?",
            "@IntentParameter var configuration: _ModelDelegationConfiguration",
        ]
    }

    static func expansion(of node: AttributeSyntax, attachedTo declaration: some DeclGroupSyntax, providingExtensionsOf type: some TypeSyntaxProtocol, conformingTo protocols: [TypeSyntax], in context: some MacroExpansionContext) throws -> [ExtensionDeclSyntax] {
        [
            try ext("""
            extension \(type.trimmedDescription): _ModelDelegationIntent {
                func perform() async throws -> some ReturnsValue<_ModelDelegationResult> {
                    let result = try await perform(
                        prompt: prompt,
                        conversationIdentifier: conversationIdentifier,
                        responseStream: self.responseStream,
                        configuration: configuration
                    )
                    return .result(value: result)
                }
            }
            """)
        ]
    }
}