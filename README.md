# Injectra

[Русский](README.ru.md)

![Injectra — dependency injection container for Swift](Media/injectra-readme-banner.png)

Injectra is a synchronous dependency injection container for Swift 6. Register factories for protocols or concrete types, control how long services live, and assemble your app’s dependencies in one place. The container supports concurrent resolution and reports dependency cycles within a single container.

**Requirements** — Swift 6.0 or later and iOS 17.5 or later. The Swift package also supports macOS 15 and later.

## Installation

**Xcode.** In your app project, choose **File → Add Package Dependencies → Add Local**, select the Injectra folder, and add the `Injectra` library product to your app target. [Apple’s guide to local packages](https://developer.apple.com/documentation/xcode/editing-a-package-dependency-as-a-local-package).

**Swift Package Manager.** With the Injectra directory next to your package, use this manifest as a starting point. Adjust the dependency path and target name to match your project.

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ExampleApp",
    platforms: [.iOS("17.5"), .macOS(.v15)],
    dependencies: [.package(path: "../Injectra")],
    targets: [
        .executableTarget(
            name: "ExampleApp",
            dependencies: [.product(name: "Injectra", package: "Injectra")]
        )
    ]
)
```

**iOS framework.** Build the `Injectra` scheme in `Injectra.xcodeproj` for your app’s destination. Link and embed the resulting `Injectra.framework` in the app target.

## Quick start

Register a service under its protocol, resolve it at startup, and pass it to the feature’s initializer. For the SwiftPM example, place the following code in `Sources/ExampleApp/main.swift`.

```swift
import Injectra

protocol GreetingService: Sendable {
    func greeting(for name: String) -> String
}

struct EnglishGreetingService: GreetingService {
    func greeting(for name: String) -> String { "Hello, \(name)!" }
}

struct GreetingFeature {
    let service: any GreetingService

    func greeting(for name: String) -> String {
        service.greeting(for: name)
    }
}

let container = Container()
try container.register((any GreetingService).self, scope: .container) { _ in
    EnglishGreetingService()
}
container.freeze()

let service = try container.resolve((any GreetingService).self)
let feature = GreetingFeature(service: service)
print(feature.greeting(for: "Taylor"))
```

Run `swift run` from the example package’s root to print `Hello, Taylor!`.

## Service lifetime and names

| Scope | Behavior |
| --- | --- |
| `.transient` (default) | Runs the factory on every request. |
| `.container` | Caches the first successful result per registration in the container. |

Use `name` to register multiple values or implementations of the same type. Use the same name when resolving the service.

```swift
let settingsContainer = Container()
try settingsContainer.register(String.self, name: "environment") { _ in "production" }
try settingsContainer.register(String.self, name: "region") { _ in "eu" }

let region = try settingsContainer.resolve(String.self, name: "region")
```

Registering the same type and name again requires `overwrite: true`. Replacing a registration discards its cached result. Call `freeze()` after configuration to prevent further registration changes.

## Assemble the app’s dependencies

Group related registrations in `ContainerAssembly` types. `ContainerAssembler.build` runs the assemblies in the order you pass them, freezes the container, and gives your root factory a `Resolver`.

```swift
struct GreetingAssembly: ContainerAssembly {
    func assemble(container: Container) throws {
        try container.register((any GreetingService).self, scope: .container) { _ in
            EnglishGreetingService()
        }
    }
}

let assembledFeature = try ContainerAssembler.build(assemblies: [GreetingAssembly()]) { resolver in
    GreetingFeature(service: try resolver.resolve((any GreetingService).self))
}
```

For staged configuration, initialize `ContainerAssembler` with `autoFreeze: false`, call `apply(_:)` for additional assemblies, then call `freeze()`. Registrations take effect as each assembly makes them.

## Property wrappers and optional dependencies

`@Injected` and `@OptionalInjected` resolve during initialization. In a throwing initializer, assign the wrappers through their backing properties.

```swift
struct AppSettings {
    @Injected var environment: String
    @OptionalInjected var analyticsEndpoint: String?

    init(resolver: any Resolver) throws {
        _environment = try Injected(name: "environment", resolver: resolver)
        _analyticsEndpoint = try OptionalInjected(name: "analyticsEndpoint", resolver: resolver)
    }
}

let settings = try AppSettings(resolver: settingsContainer)
```

`resolve` and `@Injected` throw when the requested registration is missing. `resolveIfRegistered` and `@OptionalInjected` return `nil` for a missing registration and propagate errors from registered factories, including errors from nested dependencies.

## Concurrency

- Independent factories can run concurrently. Concurrent requests for the same `.container` registration share its successfully created value. A later request can retry after a factory throws.
- Resolve nested dependencies synchronously on the factory’s calling thread. Injectra detects dependency cycles among services being constructed within one container.
- Share `Sendable` services across isolation domains. Keep other services in their owning isolation domain.

## API reference and tests

See the [DocC overview](Injectra/Injectra.docc/Injectra.md) for the public API topics. Run the package tests from the repository root.

```sh
swift test
```
