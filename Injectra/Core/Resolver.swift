/// Read-only access to registered services from a factory or an assembled dependency graph.
public protocol Resolver: AnyObject, Sendable {
    func resolve<Service>(_ type: Service.Type, name: String?) throws -> Service
    func resolveIfRegistered<Service>(_ type: Service.Type, name: String?) throws -> Service?
}

public extension Resolver {
    func resolve<Service>(_ type: Service.Type = Service.self) throws -> Service {
        try resolve(type, name: nil)
    }

    func resolveIfRegistered<Service>(_ type: Service.Type = Service.self) throws -> Service? {
        try resolveIfRegistered(type, name: nil)
    }
}
