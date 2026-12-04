# ``Injectra``

A synchronous dependency injection container for Swift 6.

## Overview

Add the `Injectra` SwiftPM product or link `Injectra.framework`, then use `import Injectra`.
The minimum deployment target is iOS 17.5. The Swift package also supports macOS 15.

### Register and resolve services

Register a factory for a concrete type or protocol. Pass a name to qualify multiple
registrations of the same type. A `.transient` factory runs for every request.
A `.container` factory caches its first successful result per registration.

```swift
import Injectra

let container = Container()
try container.register(String.self, name: "environment", scope: .container) { _ in
    "production"
}
container.freeze()

let environment = try container.resolve(String.self, name: "environment")
```

Registration keys combine the type and the optional name. Use `overwrite: true`
to replace a registration and discard its cached result. Freeze the container
once you have finished registering services.

### Assemble a root object

Use ``ContainerAssembly`` to group related registrations. ``ContainerAssembler``
runs assemblies in order and freezes the container by default. Use `build` to
configure the container and pass dependencies to your root object's initializer.

```swift
import Injectra

struct AppConfiguration {
    let environment: String
}

struct ConfigurationAssembly: ContainerAssembly {
    func assemble(container: Container) throws {
        try container.register(String.self, name: "environment") { _ in "production" }
    }
}

let configuration = try ContainerAssembler.build(assemblies: [ConfigurationAssembly()]) { resolver in
    AppConfiguration(environment: try resolver.resolve(String.self, name: "environment"))
}
```

For staged setup, initialize the assembler with `autoFreeze: false` and call
`apply(_:)` for each additional assembly. Each registration takes effect when the
assembly makes it. Call `freeze()` when setup is complete.

### Resolve optional dependencies

``Injected`` and ``OptionalInjected`` resolve once at initialization. Optional
resolution returns `nil` for a missing registration and propagates errors from
registered factories, including errors from nested dependencies.

### Concurrency

Container operations synchronize access to registrations and cached services.
Independent factories can run concurrently. Concurrent resolutions of one
`.container` registration share its successfully created value. A failed factory
leaves the registration available for a retry. If a registration is overwritten
during factory execution, that factory can finish for its caller while later
resolutions use the replacement.

Keep factories short and resolve dependencies through the provided resolver on
the calling thread. Injectra detects cycles among services being constructed
within one container, including cycles between concurrent factories. Schedule
work on other queues or executors after the factory returns.

Use `Sendable` services when sharing cached instances across isolation domains.
Keep services that lack `Sendable` in the isolation domain that owns them.

## Topics

### Registration and resolution

- ``Container``
- ``Resolver``
- ``ObjectScope``
- ``InjectError``

### Assembly

- ``ContainerAssembly``
- ``ContainerAssembler``

### Property wrappers

- ``Injected``
- ``OptionalInjected``
