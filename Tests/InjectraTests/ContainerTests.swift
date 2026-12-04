import Testing
import Injectra

private protocol Service: Sendable {}
private final class ServiceImpl: Service {}
private final class A: Sendable { init(_ b: B) {} }
private final class B: Sendable { init(_ a: A) {} }

struct ContainerTests {
    @Test func resolvesRegisteredService() throws {
        let container = Container()
        try container.register(Service.self) { _ in ServiceImpl() }
        _ = try container.resolve(Service.self)
        #expect(container.isRegistered(Service.self))
    }

    @Test func containerScopeReturnsSameInstance() throws {
        let container = Container()
        try container.register(ServiceImpl.self, scope: .container) { _ in ServiceImpl() }
        let first = try container.resolve(ServiceImpl.self)
        let second = try container.resolve(ServiceImpl.self)
        #expect(first === second)
    }

    @Test func transientScopeReturnsNewInstance() throws {
        let container = Container()
        try container.register(ServiceImpl.self) { _ in ServiceImpl() }
        let first = try container.resolve(ServiceImpl.self)
        let second = try container.resolve(ServiceImpl.self)
        #expect(first !== second)
    }

    @Test func missingServiceThrows() throws {
        let container = Container()
        #expect(throws: InjectError.self) { try container.resolve(ServiceImpl.self) }
        let optional = try container.resolveIfRegistered(ServiceImpl.self)
        #expect(optional == nil)
    }

    @Test func duplicateRegistrationThrowsUnlessOverwrite() throws {
        let container = Container()
        try container.register(ServiceImpl.self) { _ in ServiceImpl() }
        #expect(throws: InjectError.self) {
            try container.register(ServiceImpl.self) { _ in ServiceImpl() }
        }
        try container.register(ServiceImpl.self, overwrite: true) { _ in ServiceImpl() }
    }

    @Test func frozenContainerRejectsRegistration() {
        let container = Container()
        container.freeze()
        #expect(throws: InjectError.containerFrozen) {
            try container.register(ServiceImpl.self) { _ in ServiceImpl() }
        }
    }

    @Test func circularDependencyIsDetected() throws {
        let container = Container()
        try container.register(A.self) { try A($0.resolve(B.self)) }
        try container.register(B.self) { try B($0.resolve(A.self)) }
        #expect(throws: InjectError.self) { try container.resolve(A.self) }
    }

    @Test func namedRegistrationsAreIndependent() throws {
        let container = Container()
        try container.register(ServiceImpl.self, name: "x") { _ in ServiceImpl() }
        #expect(container.isRegistered(ServiceImpl.self, name: "x"))
        #expect(!container.isRegistered(ServiceImpl.self))
    }

    @Test func injectedWrapperResolves() throws {
        let container = Container()
        try container.register(ServiceImpl.self) { _ in ServiceImpl() }
        let injected = try Injected<ServiceImpl>(resolver: container)
        _ = injected.wrappedValue
    }
}
