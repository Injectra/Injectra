/// Lifetime policy for a registered service.
public enum ObjectScope: Sendable {
    /// A new instance is created for every resolve call.
    case transient

    /// One instance is cached by the container and reused.
    /// The instance lives no longer than the container unless other objects retain it.
    case container
}
