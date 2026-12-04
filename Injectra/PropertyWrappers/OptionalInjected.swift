/// Resolves an optional dependency once during wrapper initialization.
///
/// Missing registration becomes `nil`. Other DI errors are propagated.
@propertyWrapper
public struct OptionalInjected<Service> {

    private let service: Service?
    public var wrappedValue: Service? { service }

    public init(_ type: Service.Type = Service.self, name: String? = nil, resolver: Resolver) throws {
        self.service = try resolver.resolveIfRegistered(type, name: name)
    }
}

extension OptionalInjected: Sendable where Service: Sendable {}
