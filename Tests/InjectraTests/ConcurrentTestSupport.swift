import Dispatch
import Foundation
import os

enum TestSynchronizationError: Error {
    case timedOut
}

struct BackgroundWork<Value: Sendable> {
    private let start = DispatchGroup()
    private let completion = DispatchGroup()
    private let result = OSAllocatedUnfairLock<Result<Value, any Error>?>(initialState: nil)

    init(_ operation: @escaping @Sendable () throws -> Value) {
        start.enter()
        completion.enter()
        // Synchronous factories may intentionally block on a test gate. Run
        // them on dedicated threads so parallel tests can always release it.
        Thread.detachNewThread { [start, completion, result] in
            start.leave()
            let outcome = Result(catching: operation)
            result.withLock { $0 = outcome }
            completion.leave()
        }
    }

    func started(within seconds: Int) -> Bool {
        start.wait(timeout: .now() + .seconds(seconds)) == .success
    }

    func completed(within seconds: Int) -> Bool {
        completion.wait(timeout: .now() + .seconds(seconds)) == .success
    }

    func value() throws -> Value {
        guard completed(within: 10), let outcome = result.withLock({ $0 }) else {
            throw TestSynchronizationError.timedOut
        }
        return try outcome.get()
    }
}

struct FactoryGate: Sendable {
    private let arrival = DispatchSemaphore(value: 0)
    private let departure = DispatchSemaphore(value: 0)

    func pauseFactory() throws {
        arrival.signal()
        guard departure.wait(timeout: .now() + .seconds(10)) == .success else {
            throw TestSynchronizationError.timedOut
        }
    }

    func waitForFactory() throws {
        guard arrival.wait(timeout: .now() + .seconds(10)) == .success else {
            throw TestSynchronizationError.timedOut
        }
    }

    func releaseFactory() {
        departure.signal()
    }
}

struct TestCounter: Sendable {
    private let count = OSAllocatedUnfairLock(initialState: 0)

    var value: Int { count.withLock { $0 } }

    func increment() -> Int {
        count.withLock {
            $0 += 1
            return $0
        }
    }
}

struct FactoryRendezvous: Sendable {
    private let arrivals = TestCounter()
    private let ready = DispatchGroup()

    init() {
        ready.enter()
    }

    // Both initial factories must start before either resolves the other service.
    // Retries proceed after the initial rendezvous.
    func waitForBothFactories() throws {
        if arrivals.increment() == 2 {
            ready.leave()
        }
        guard ready.wait(timeout: .now() + .seconds(3)) == .success else {
            throw TestSynchronizationError.timedOut
        }
    }
}
