# Injectra

[English](README.md)

![Injectra — контейнер внедрения зависимостей для Swift](Media/injectra-readme-banner.png)

Injectra — контейнер внедрения зависимостей для Swift 6 с синхронным API. Он позволяет регистрировать фабрики для протоколов и конкретных типов, управлять временем жизни сервисов и собирать зависимости приложения в одном месте. Контейнер поддерживает параллельное получение зависимостей и сообщает о циклах внутри одного контейнера.

**Требования** — Swift 6.0 или новее и iOS 17.5 или новее. Swift-пакет также поддерживает macOS 15 и новее.

## Подключение

**Xcode.** В проекте приложения выберите **File → Add Package Dependencies → Add Local**, укажите папку Injectra и добавьте продукт `Injectra` к таргету приложения. [Инструкция Apple по локальным пакетам](https://developer.apple.com/documentation/xcode/editing-a-package-dependency-as-a-local-package).

**Swift Package Manager.** Если папка Injectra лежит рядом с вашим пакетом, используйте этот манифест как пример. Укажите путь к зависимости и название таргета вашего проекта.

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

**Фреймворк для iOS.** Соберите схему `Injectra` из проекта `Injectra.xcodeproj` для нужного устройства или симулятора. Подключите и встройте собранный `Injectra.framework` в таргет приложения.

## Быстрый старт

Зарегистрируйте сервис по протоколу, получите его при запуске и передайте в инициализатор модуля. Для примера со SwiftPM поместите код в `Sources/ExampleApp/main.swift`.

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

Выполните `swift run` из корня пакета с примером. В консоли появится `Hello, Taylor!`.

## Время жизни и именные регистрации

| Область | Поведение |
| --- | --- |
| `.transient` (по умолчанию) | Вызывает фабрику при каждом запросе. |
| `.container` | Кэширует первый успешный результат для каждой регистрации в контейнере. |

Укажите `name`, чтобы зарегистрировать несколько значений или реализаций одного типа. При получении сервиса передайте то же имя.

```swift
let settingsContainer = Container()
try settingsContainer.register(String.self, name: "environment") { _ in "production" }
try settingsContainer.register(String.self, name: "region") { _ in "eu" }

let region = try settingsContainer.resolve(String.self, name: "region")
```

Для повторной регистрации того же типа с тем же именем укажите `overwrite: true`. При замене регистрации её кэш сбрасывается. После настройки вызовите `freeze()`, чтобы запретить дальнейшие изменения регистраций.

## Сборка зависимостей приложения

Объединяйте связанные регистрации в типах `ContainerAssembly`. `ContainerAssembler.build` выполняет сборки в порядке передачи, замораживает контейнер и передаёт `Resolver` в фабрику корневого объекта.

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

Для поэтапной настройки создайте `ContainerAssembler` с `autoFreeze: false`, добавьте сборки через `apply(_:)`, затем вызовите `freeze()`. Каждая регистрация вступает в силу в момент её добавления.

## Обёртки свойств и опциональные зависимости

`@Injected` и `@OptionalInjected` получают зависимости при инициализации. В инициализаторе с `throws` присвойте обёртки через свойства с префиксом `_`.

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

`resolve` и `@Injected` выбрасывают ошибку, если нужная регистрация отсутствует. `resolveIfRegistered` и `@OptionalInjected` возвращают `nil` для отсутствующей регистрации и передают ошибки зарегистрированных фабрик, включая ошибки вложенных зависимостей.

## Многопоточность

- Независимые фабрики могут выполняться параллельно. Одновременные запросы к одной регистрации `.container` получают общий успешно созданный результат. После ошибки фабрики следующий запрос может повторить попытку.
- Получайте вложенные зависимости синхронно в потоке, где вызвана фабрика. Injectra обнаруживает циклы между сервисами, которые создаются внутри одного контейнера.
- Для передачи сервисов между областями изоляции используйте типы `Sendable`. Остальные сервисы используйте в той области изоляции, которой они принадлежат.

## Справочник API и тесты

Публичный API описан в [справочнике DocC](Injectra/Injectra.docc/Injectra.md). Тесты пакета запускаются из корня репозитория.

```sh
swift test
```
