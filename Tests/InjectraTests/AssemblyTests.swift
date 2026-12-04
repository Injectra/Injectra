import Injectra
import Testing

struct AssemblyTests {
    @Test func buildsRootFromFrozenContainer() throws {
        let root = try ContainerAssembler.build(assemblies: [IntegerAssembly(42)]) { resolver in
            let container = try #require(resolver as? Container)
            #expect(container.isFrozen)
            return try resolver.resolve(Int.self)
        }

        #expect(root == 42)
    }

    @Test func appliesAssemblyBeforeExplicitFreeze() throws {
        let assembler = try ContainerAssembler(assemblies: [], autoFreeze: false)
        try assembler.apply(IntegerAssembly(42))
        assembler.freeze()

        #expect(try assembler.resolver.resolve(Int.self) == 42)
        #expect(throws: InjectError.containerFrozen) {
            try assembler.apply(IntegerAssembly(43))
        }
    }

    @Test func defaultAssemblerFreezesAfterRegistration() throws {
        let assembler = try ContainerAssembler(assemblies: [IntegerAssembly(42)])
        #expect(throws: InjectError.containerFrozen) {
            try assembler.apply(IntegerAssembly(43))
        }
    }
}

private struct IntegerAssembly: ContainerAssembly {
    let value: Int

    init(_ value: Int) {
        self.value = value
    }

    func assemble(container: Container) throws {
        try container.register(Int.self, scope: .container) { _ in value }
    }
}
