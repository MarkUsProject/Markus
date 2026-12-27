# Authorization target for controllers whose actions are not about a single record: ActionPolicy finds the
# policy to use from policy_class, e.g. implicit_authorization_target returns PolicyTarget.new(policy_class: MainPolicy)
PolicyTarget = Struct.new(:policy_class)
