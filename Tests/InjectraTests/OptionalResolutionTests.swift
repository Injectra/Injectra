import Injectra
import Testing

struct OptionalResolutionTests {
    @Test func returnsNilWhenTheRequestedRegistrationIsMissing() throws {
        let container = Container()
        let injected = try OptionalInjected<Int>(name: "missing", resolver: container)

        #expect(try container.resolveIfRegistered(Int.self, name: "missing") == nil)
        #expect(injected.wrappedValue == nil)
    }

    @Test func propagatesMissingNestedDependencyThroughOptionalResolution() throws {
        let container = Container()
        try container.register(Int.self, name: "parent") { resolver in
            try resolver.resolve(Int.self, name: "child")
        }

        let missingChild = InjectError.serviceNotRegistered(service: "Int [child]")
        #expect(throws: missingChild) {
            try container.resolveIfRegistered(Int.self, name: "parent")
        }
        #expect(throws: missingChild) {
            try OptionalInjected<Int>(name: "parent", resolver: container)
        }
    }

    @Test func cachesNilFromAnOptionalValuedFactory() throws {
        let container = Container()
        let calls = TestCounter()
        try container.register(Int?.self, scope: .container) { _ in
            _ = calls.increment()
            return nil
        }

        #expect(try container.resolve(Int?.self) == nil)
        let resolved = try container.resolveIfRegistered(Int?.self)
        let value = try #require(resolved)
        #expect(value == nil)
        #expect(calls.value == 1)
    }
}
