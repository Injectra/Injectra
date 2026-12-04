public enum InjectError: Error, Equatable, CustomStringConvertible, Sendable {
    case serviceNotRegistered(service: String)
    case duplicateRegistration(service: String)
    case invalidServiceType(expected: String, actual: String)
    case circularDependency(path: [String])
    case containerFrozen

    public var description: String {
        switch self {
        case .serviceNotRegistered(let service):            return "Service is not registered: \(service)"
        case .duplicateRegistration(let service):           return "Service is already registered: \(service)"
        case .invalidServiceType(let expected, let actual): return "Factory returned \(actual), expected \(expected)"
        case .circularDependency(let path):                 return "Circular dependency: \(path.joined(separator: " -> "))"
        case .containerFrozen:                              return "Injectra container is frozen and can no longer be modified"
        }
    }
}
