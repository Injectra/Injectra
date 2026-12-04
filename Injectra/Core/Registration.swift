import Darwin

struct Registration {
    typealias Factory = @Sendable (Resolver) throws -> Any

    enum State {
        case transient
        case idle
        case creating(Creation)
        case cached(Any)
    }

    let factory: Factory
    let state: State

    init(scope: ObjectScope, factory: @escaping Factory) {
        self.init(factory: factory, state: scope == .transient ? .transient : .idle)
    }

    private init(factory: @escaping Factory, state: State) {
        self.factory = factory
        self.state = state
    }

    func withState(_ state: State) -> Registration {
        Registration(factory: factory, state: state)
    }
}

/// An identity for one factory invocation, including retries of the same registration.
final class Creation {
    let owner: pthread_t

    init(owner: pthread_t) {
        self.owner = owner
    }
}
