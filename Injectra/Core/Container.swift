/// A synchronous dependency injection container with named registrations and scoped caching.
public final class Container: Resolver {
    private let storage = ContainerStorage()

    public init() {}

    /// Whether the container is frozen against registration changes.
    public var isFrozen: Bool { storage.isFrozen }

    /// The number of registered service keys.
    public var registrationCount: Int { storage.registrationCount }

    /// Prevents subsequent registrations while keeping existing services available.
    public func freeze() {
        storage.freeze()
    }

    /// Registers a synchronous factory. Factories for independent resolutions can run concurrently.
    ///
    /// - Parameters:
    ///   - type: The service type, which can be a protocol.
    ///   - name: A qualifier for registrations of the same type.
    ///   - scope: The lifetime of the resolved service.
    ///   - overwrite: Whether to replace an existing registration and its cache.
    ///   - factory: The closure that creates the service with a read-only resolver.
    public func register<Service>(
        _ type: Service.Type = Service.self,
        name: String? = nil,
        scope: ObjectScope = .transient,
        overwrite: Bool = false,
        factory: @escaping @Sendable (Resolver) throws -> Service
    ) throws {
        let key = ServiceKey(type, name: name)
        let registration = Registration(scope: scope) { try factory($0) as Any }
        try storage.register(registration, for: key, overwrite: overwrite)
    }

    /// Returns whether the given service is registered without creating it.
    public func isRegistered<Service>(_ type: Service.Type = Service.self, name: String? = nil) -> Bool {
        storage.contains(ServiceKey(type, name: name))
    }

    /// Resolves a registered service, propagating errors from its factory.
    public func resolve<Service>(_ type: Service.Type = Service.self, name: String? = nil) throws -> Service {
        let key = ServiceKey(type, name: name)
        guard let service = try resolveIfRegistered(type, key: key) else {
            throw InjectError.serviceNotRegistered(service: key.debugName)
        }
        return service
    }

    /// Returns `nil` for a missing registration and propagates errors from existing factories.
    public func resolveIfRegistered<Service>(_ type: Service.Type = Service.self, name: String? = nil) throws -> Service? {
        try resolveIfRegistered(type, key: ServiceKey(type, name: name))
    }

    private func resolveIfRegistered<Service>(_ type: Service.Type, key: ServiceKey) throws -> Service? {
        switch try storage.resolution(for: key) {
        case nil:
            return nil
        case .cached(let value):
            return .some(try cast(value, to: type, key: key))
        case .create(let factory, let creation):
            var value: Any?
            defer { storage.complete(key, creation: creation, instance: value) }

            let service = try cast(factory(self), to: type, key: key)
            value = service as Any
            return .some(service)
        }
    }

    private func cast<Service>(_ value: Any, to type: Service.Type, key: ServiceKey) throws -> Service {
        guard let service = value as? Service else {
            throw InjectError.invalidServiceType(
                expected: key.debugName,
                actual: String(describing: Swift.type(of: value))
            )
        }
        return service
    }
}
