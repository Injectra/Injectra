import Injectra
import Testing

struct ConcurrentResolutionTests {
    @Test func factoriesForIndependentServicesCanOverlap() throws {
        let container = Container()
        let gate = FactoryGate()
        try container.register(Int.self, scope: .container) { _ in
            try gate.pauseFactory()
            return 42
        }
        try container.register(String.self) { _ in "independent" }

        let blocked = BackgroundWork { try container.resolve(Int.self) }
        try gate.waitForFactory()
        let independent = BackgroundWork { try container.resolve(String.self) }
        let completedBeforeRelease = independent.completed(within: 3)
        gate.releaseFactory()

        #expect(completedBeforeRelease)
        #expect(try blocked.value() == 42)
        #expect(try independent.value() == "independent")
    }

    @Test func transientResolutionsForTheSameKeyCanOverlap() throws {
        let container = Container()
        let gate = FactoryGate()
        let calls = TestCounter()
        try container.register(Instance.self) { _ in
            let attempt = calls.increment()
            if attempt == 1 {
                try gate.pauseFactory()
            }
            return Instance(attempt)
        }

        let first = BackgroundWork { try container.resolve(Instance.self) }
        try gate.waitForFactory()
        let second = BackgroundWork { try container.resolve(Instance.self) }
        let completedBeforeRelease = second.completed(within: 3)
        gate.releaseFactory()

        #expect(completedBeforeRelease)
        #expect(try first.value() !== second.value())
        #expect(calls.value == 2)
    }

    @Test func concurrentResolvesShareOneFactoryResult() throws {
        let container = Container()
        let gate = FactoryGate()
        let calls = TestCounter()
        try container.register(Instance.self, scope: .container) { _ in
            let attempt = calls.increment()
            if attempt == 1 {
                try gate.pauseFactory()
            }
            return Instance(attempt)
        }

        let creator = BackgroundWork { try container.resolve(Instance.self) }
        try gate.waitForFactory()
        let reader = BackgroundWork { try container.resolve(Instance.self) }
        let otherReaders = (0..<7).map { _ in BackgroundWork { try container.resolve(Instance.self) } }
        let startedBeforeRelease = reader.started(within: 3)
        let completedBeforeRelease = reader.completed(within: 1)
        gate.releaseFactory()

        #expect(startedBeforeRelease)
        #expect(!completedBeforeRelease)
        let created = try creator.value()
        for reader in [reader] + otherReaders {
            #expect(try reader.value() === created)
        }
        #expect(calls.value == 1)
    }

    @Test func failedFactoryLetsAConcurrentResolverRetry() throws {
        let container = Container()
        let gate = FactoryGate()
        let calls = TestCounter()
        try container.register(Instance.self, scope: .container) { _ in
            let attempt = calls.increment()
            if attempt == 1 {
                try gate.pauseFactory()
                throw FactoryError.firstAttempt
            }
            return Instance(attempt)
        }

        let failing = BackgroundWork { try container.resolve(Instance.self) }
        try gate.waitForFactory()
        let retry = BackgroundWork { try container.resolve(Instance.self) }
        let startedBeforeRelease = retry.started(within: 3)
        let completedBeforeRelease = retry.completed(within: 1)
        gate.releaseFactory()

        #expect(startedBeforeRelease)
        #expect(!completedBeforeRelease)
        #expect(throws: FactoryError.firstAttempt) { try failing.value() }
        let created = try retry.value()
        #expect(try container.resolve(Instance.self) === created)
        #expect(calls.value == 2)
    }

    @Test func detectsCycleAcrossConcurrentFactories() throws {
        let container = Container()
        let rendezvous = FactoryRendezvous()
        try container.register(Int.self, name: "a", scope: .container) { resolver in
            try rendezvous.waitForBothFactories()
            return try resolver.resolve(Int.self, name: "b")
        }
        try container.register(Int.self, name: "b", scope: .container) { resolver in
            try rendezvous.waitForBothFactories()
            return try resolver.resolve(Int.self, name: "a")
        }

        let workers = ["a", "b"].map { name in
            BackgroundWork { try container.resolve(Int.self, name: name) }
        }
        for worker in workers {
            do {
                _ = try worker.value()
                Issue.record("Expected a dependency cycle")
            } catch InjectError.circularDependency(let path) {
                #expect(path == ["Int [a]", "Int [b]", "Int [a]"] || path == ["Int [b]", "Int [a]", "Int [b]"])
            }
        }
    }

    @Test func overwriteWhileFactoryRunsKeepsTheReplacementCached() throws {
        let container = Container()
        let gate = FactoryGate()
        try container.register(Instance.self, scope: .container) { _ in
            try gate.pauseFactory()
            return Instance(1)
        }

        let oldRequest = BackgroundWork { try container.resolve(Instance.self) }
        try gate.waitForFactory()
        let replacement = BackgroundWork {
            try container.register(Instance.self, scope: .container, overwrite: true) { _ in Instance(2) }
            return try container.resolve(Instance.self)
        }
        let replacedBeforeRelease = replacement.completed(within: 3)
        gate.releaseFactory()

        #expect(replacedBeforeRelease)
        let original = try oldRequest.value()
        let current = try replacement.value()
        #expect(original.version == 1)
        #expect(current.version == 2)
        #expect(try container.resolve(Instance.self) === current)
    }

    @Test func freezeWhileFactoryRunsPreventsNewRegistrations() throws {
        let container = Container()
        let gate = FactoryGate()
        try container.register(Instance.self, scope: .container) { _ in
            try gate.pauseFactory()
            return Instance(1)
        }

        let resolving = BackgroundWork { try container.resolve(Instance.self) }
        try gate.waitForFactory()
        let freezing = BackgroundWork {
            container.freeze()
            #expect(throws: InjectError.containerFrozen) {
                try container.register(Instance.self, scope: .container, overwrite: true) { _ in Instance(2) }
            }
        }
        let frozeBeforeRelease = freezing.completed(within: 3)
        gate.releaseFactory()

        #expect(frozeBeforeRelease)
        try freezing.value()
        #expect(try resolving.value() === container.resolve(Instance.self))
    }

    @Test func overwrittenCachedServiceCanReenterContainerFromDeinit() throws {
        let container = Container()
        let deinitializations = TestCounter()
        try container.register(DeinitProbe.self, scope: .container) { [weak container] _ in
            DeinitProbe { [weak container] in
                if container?.isRegistered(DeinitProbe.self) == true {
                    _ = deinitializations.increment()
                }
            }
        }
        _ = try container.resolve(DeinitProbe.self)

        let replacement = BackgroundWork {
            try container.register(DeinitProbe.self, scope: .container, overwrite: true) { _ in
                DeinitProbe {}
            }
        }
        try replacement.value()

        #expect(deinitializations.value == 1)
    }
}

private final class Instance: Sendable {
    let version: Int

    init(_ version: Int) {
        self.version = version
    }
}

private enum FactoryError: Error {
    case firstAttempt
}

private final class DeinitProbe: Sendable {
    let onDeinit: @Sendable () -> Void

    init(_ onDeinit: @escaping @Sendable () -> Void) {
        self.onDeinit = onDeinit
    }

    deinit {
        onDeinit()
    }
}
