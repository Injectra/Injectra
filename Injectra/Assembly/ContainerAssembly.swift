/// Configures a group of registrations in a container.
public protocol ContainerAssembly {
    func assemble(container: Container) throws
}
