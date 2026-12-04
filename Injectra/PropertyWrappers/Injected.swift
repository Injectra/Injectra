/// Resolves a required dependency once during wrapper initialization.
@propertyWrapper
public struct Injected<Service> {
    private let service: Service
    public var wrappedValue: Service { service }

    public init(_ type: Service.Type = Service.self, name: String? = nil, resolver: Resolver) throws {
        self.service = try resolver.resolve(type, name: name)
    }
}

extension Injected: Sendable where Service: Sendable {}
