import OpenAppleMacrosBase

package var all: [Macro.Type] {
    [
        AppEntityMacro.self,
        AppEnumMacro.self,
        AppIntentMacro.self,
        AssistantEntityMacros.self,
        AssistantEnumMacros.self,
        AssistantIntentMacros.self,
        EntityPropertyMacro.self,
        ModelDelegationIntentMacro.self,
        _UnionValueMacro.self,
    ]
}