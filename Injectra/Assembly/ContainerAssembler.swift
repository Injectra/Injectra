/// Runs assemblies in order and exposes the configured container as a resolver.
public final class ContainerAssembler: Sendable {
    private let container: Container

    public var resolver: Resolver {
        container
    }

    public init(assemblies: [ContainerAssembly], autoFreeze: Bool = true) throws {
        let container = Container()
        self.container = container

        for assembly in assemblies {
            try assembly.assemble(container: container)
        }

        if autoFreeze {
            container.freeze()
        }
    }

    /// Applies an assembly. Individual registrations take effect as the assembly makes them.
    public func apply(_ assembly: ContainerAssembly) throws {
        try assembly.assemble(container: container)
    }

    public func freeze() {
        container.freeze()
    }

    public static func build<Root>(
        assemblies: [ContainerAssembly],
        makeRoot: (Resolver) throws -> Root
    ) throws -> Root {
        let assembler = try ContainerAssembler(assemblies: assemblies, autoFreeze: true)

        return try makeRoot(assembler.resolver)
    }
}
