import Darwin
import Foundation

// The condition guards every access to the four mutable properties. A wait releases
// that lock and rechecks the registration after reacquiring it. Factories execute
// in Container, and replaced registrations are kept alive until after unlocking.
final class ContainerStorage: @unchecked Sendable {
    enum Resolution {
        case cached(Any)
        case create(Registration.Factory, Creation?)
    }

    private struct Wait {
        let key: ServiceKey
        let creation: Creation
    }

    private let condition = NSCondition()
    private var registrations: [ServiceKey: Registration] = [:]
    private var activePaths: [pthread_t: [ServiceKey]] = [:]
    private var waits: [pthread_t: Wait] = [:]
    private var frozen = false

    var isFrozen: Bool { condition.withLock { frozen } }
    var registrationCount: Int { condition.withLock { registrations.count } }

    func freeze() {
        condition.withLock { frozen = true }
    }

    func contains(_ key: ServiceKey) -> Bool {
        condition.withLock { registrations[key] != nil }
    }

    func register(_ registration: Registration, for key: ServiceKey, overwrite: Bool) throws {
        let retired = try condition.withLock {
            guard !frozen else { throw InjectError.containerFrozen }
            if registrations[key] != nil && !overwrite {
                throw InjectError.duplicateRegistration(service: key.debugName)
            }

            let retired = registrations.updateValue(registration, forKey: key)
            if case .creating? = retired?.state {
                condition.broadcast()
            }
            return retired
        }
        // A service or factory capture can call back into the container from deinit.
        withExtendedLifetime(retired) {}
    }

    func resolution(for key: ServiceKey) throws -> Resolution? {
        let thread = pthread_self()
        return try condition.withLock {
            while case .creating(let creation)? = registrations[key]?.state {
                try checkLocalCycle(for: key, on: thread)
                try wait(for: Wait(key: key, creation: creation), on: thread)
            }

            guard let registration = registrations[key] else { return nil }
            if case .cached(let instance) = registration.state {
                return .cached(instance)
            }
            try checkLocalCycle(for: key, on: thread)
            activePaths[thread, default: []].append(key)

            if case .idle = registration.state {
                let creation = Creation(owner: thread)
                registrations[key] = registration.withState(.creating(creation))
                return .create(registration.factory, creation)
            }
            return .create(registration.factory, nil)
        }
    }

    func complete(_ key: ServiceKey, creation: Creation?, instance: Any?) {
        condition.withLock {
            let thread = pthread_self()
            activePaths[thread]?.removeLast()
            if activePaths[thread]?.isEmpty == true {
                activePaths.removeValue(forKey: thread)
            }

            guard let creation, let registration = registrations[key],
                  case .creating(let active) = registration.state, active === creation else {
                return
            }
            let state = instance.map(Registration.State.cached) ?? .idle
            registrations[key] = registration.withState(state)
            condition.broadcast()
        }
    }

    // The following helpers require the condition lock.

    private func checkLocalCycle(for key: ServiceKey, on thread: pthread_t) throws {
        if let path = activePaths[thread], let start = path.firstIndex(of: key) {
            throw InjectError.circularDependency(path: path[start...].map(\.debugName) + [key.debugName])
        }
    }

    private func wait(for dependency: Wait, on thread: pthread_t) throws {
        if activePaths[thread] != nil, let cycle = dependencyCycle(startingAt: dependency, on: thread) {
            throw InjectError.circularDependency(path: cycle.map(\.debugName))
        }
        waits[thread] = dependency
        condition.wait()
        waits.removeValue(forKey: thread)
    }

    private func dependencyCycle(startingAt first: Wait, on thread: pthread_t) -> [ServiceKey]? {
        var dependency = first
        var cycle: [ServiceKey] = []

        while let path = activePaths[dependency.creation.owner],
              let start = path.firstIndex(of: dependency.key) {
            cycle.append(contentsOf: path[start...])
            if dependency.creation.owner == thread {
                return cycle + [first.key]
            }

            // A notified thread can still be waiting to reacquire the lock.
            guard let next = waits[dependency.creation.owner],
                  case .creating(let active)? = registrations[next.key]?.state,
                  active === next.creation else {
                return nil
            }
            dependency = next
        }
        return nil
    }
}
