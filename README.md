# AppSubsystem

A foundational framework for building iOS apps with structured state management, dependency injection, and reactive observation.

AppSubsystem provides the core architecture that apps build on. It manages the build lifecycle, theming, logging, localization, and developer tools so that app code can focus on features rather than infrastructure.

---

## Table of Contents

- [Overview](#overview)
- [Requirements](#requirements)
- [Installation](#installation)
  - [Bootstrap Script](#bootstrap-script)
  - [Manual Setup](#manual-setup)
- [Module Reference](#module-reference)
- [Architecture](#architecture)
  - [Reducers and View Models](#reducers-and-view-models)
  - [Effects](#effects)
    - [Cancellation](#cancellation)
    - [Combining Effects](#combining-effects)
    - [Dependency Scope](#dependency-scope)
  - [Dependency Injection](#dependency-injection)
    - [Declaring a Dependency](#declaring-a-dependency)
    - [Using Dependencies](#using-dependencies)
    - [Scope Propagation](#scope-propagation)
  - [Reactive Observation](#reactive-observation)
    - [Declaring Shared Values](#declaring-shared-values)
    - [Writing Values and Sending Events](#writing-values-and-sending-events)
    - [Subscribing from View Models](#subscribing-from-view-models)
    - [Subscribing from Services](#subscribing-from-services)
  - [Theming](#theming)
    - [Defining a Theme](#defining-a-theme)
    - [Applying Themes](#applying-themes)
    - [Themed Views](#themed-views)
  - [Localization](#localization)
    - [Localization Sources](#localization-sources)
    - [Defining String Keys](#defining-string-keys)
    - [Resolving Strings](#resolving-strings)
    - [Accessing Subsystem Strings](#accessing-subsystem-strings)
    - [Generating the Property List](#generating-the-property-list)
    - [Dynamic Translation](#dynamic-translation)
  - [Navigation](#navigation)
    - [Defining Navigation State](#defining-navigation-state)
    - [Defining Routes](#defining-routes)
    - [The Navigation Coordinator](#the-navigation-coordinator)
    - [Property Wrappers](#property-wrappers)
  - [Persistence](#persistence)
    - [Defining Keys](#defining-keys)
    - [Reading and Writing Values](#reading-and-writing-values)
    - [Storage Strategy](#storage-strategy)
    - [In-Memory Cache](#in-memory-cache)
  - [Async Work Coalescing](#async-work-coalescing)
    - [Coalescer](#coalescer)
    - [SingleSlotCoalescer](#singleslotcoalescer)
  - [Developer Tools](#developer-tools)
    - [Build-Info Overlay](#build-info-overlay)
    - [Package Versions](#package-versions)
    - [Build Expiry](#build-expiry)
    - [Breadcrumb Capture](#breadcrumb-capture)
    - [Logger](#logger)
    - [Developer Mode Menu](#developer-mode-menu)
- [Delegate Customization](#delegate-customization)
  - [Delegates with Defaults](#delegates-with-defaults)
  - [Optional Delegates](#optional-delegates)
- [Conventions](#conventions)
- [Dependencies](#dependencies)

---

## Overview

AppSubsystem is organized around several key concepts:

- **Reducers and view models.** Each screen defines a [`Reducer`](Sources/Modules/Reducer/Protocols/Reducer.swift) that describes how state changes in response to actions. A [`ViewModel`](Sources/Modules/Reducer/Models/ViewModel.swift) connects that reducer to SwiftUI, publishing state and accepting actions through bindings. Data flows in one direction: from actions, through the reducer, into state, and out to the view.

- **Dependency injection.** Services and configuration are provided through the [`@Dependency`](Sources/Modules/Dependency%20Injection/Models/Dependency.swift) property wrapper rather than singletons or initializer parameters. Dependencies are resolved at the call site and can be overridden for testing or previews.

- **Reactive observation.** Values that cross feature boundaries are expressed as [`EventStream`](Sources/Modules/Shared/Models/EventStream.swift) and [`StateStream`](Sources/Modules/Shared/Models/StateStream.swift) instances. View models subscribe with [`observing(_:_:)`](Sources/Modules/Reducer/Models/ViewModel.swift), which maps each element to a reducer action delivered on the main actor. Consumers without a view lifetime, such as services, iterate the underlying asynchronous streams directly.

- **Theming.** Appearance is driven by a [`UITheme`](Sources/Modules/Theming/Models/UITheme.swift) value that can be swapped at runtime. Views that adopt the theming system update automatically when the active theme changes.

- **Localization.** Multi-language support is built in through property-list-based string tables and an integrated translation pipeline powered by [Translator](https://github.com/grantbrooksgoodman/translator).

- **Navigation.** A coordinator-based navigation system manages stack, sheet, and modal presentation through a single published state value. SwiftUI views bind directly to the coordinator and respond to navigation changes automatically.

- **Developer tools.** Pre-release builds include a build expiry timebomb, a build-info overlay, breadcrumb capture, and a Developer Mode action menu – all of which are disabled or hidden in general-release builds automatically. A domain-scoped logger is available in every build.

---

## Requirements

| Platform | Minimum Version |
| --- | --- |
| iOS | 26.0 |

---

## Installation

### Bootstrap Script

A setup script creates the required files in an existing Xcode project:

```bash
./bootstrap.sh --target /path/to/MyApp.xcodeproj
```

| Flag | Purpose |
|---|---|
| `--target` | Path to the `.xcodeproj` bundle. When omitted, the script searches the current working directory for a `.xcodeproj` and infers the target name from its filename. |

The script creates `AppDelegate.swift`, `ContentView.swift`, `SceneDelegate.swift`, `Info.plist`, and `LocalizedStrings.plist`. It also removes any existing `@main` entry point, adds the AppSubsystem package dependency, configures build settings (`ENABLE_USER_SCRIPT_SANDBOXING`, `GENERATE_INFOPLIST_FILE`, `INFOPLIST_FILE`, `SUPPORTED_PLATFORMS`, `TARGETED_DEVICE_FAMILY`), adds the Run Script build phases, excludes `Info.plist` from Copy Bundle Resources, and sets `OS_ACTIVITY_MODE = disable` in the scheme's environment variables automatically.

See [`bootstrap.sh`](Sources/Resources/bootstrap.sh) for details. To set things up manually instead, follow the steps below.

> **Note:** The script supports projects in the Xcode 27 project format only. For a project in an earlier format, follow the manual steps.

### Manual Setup

#### 0. Add the AppSubsystem Package Dependency

AppSubsystem is distributed as a Swift package. Add it to your project using [Swift Package Manager](https://docs.swift.org/latest/documentation/packagemanagerdocs/).

#### 1. Remove the Existing `@main` Entry Point

If the project was created from Xcode's default SwiftUI template, it contains a file (typically `MyApp.swift` or `<ProjectName>App.swift`) annotated with `@main`. AppSubsystem uses a UIKit-based `AppDelegate` as the entry point instead, so the existing `@main` struct must be removed – only one `@main` type can exist per target.

Delete the file entirely, or remove the `@main` attribute and the `App` conformance to retain other code in the same file.

#### 2. Create `AppDelegate.swift`

Call `AppSubsystem.initialize()` as early as possible, ideally in `application(_:didFinishLaunchingWithOptions:)`:

```swift
import AppSubsystem
import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        AppSubsystem.initialize(
            appStoreBuildNumber: 0,
            buildMilestone: .preAlpha,
            codeName: "Alpine",
            finalName: "My App",
            languageCode: Locale.systemLanguageCode,
            loggingEnabled: true
        )

        return true
    }
}
```

#### 3. Create `SceneDelegate.swift`

Use `RootWindowScene.instantiate(_:rootView:)` to create the window. Pass the root SwiftUI view and forward trait collection changes to the subsystem:

```swift
import AppSubsystem
import SwiftUI
import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        window = RootWindowScene.instantiate(
            scene,
            rootView: ContentView() // Replace with your root view.
        )
    }
    
    func windowScene(
        _ windowScene: UIWindowScene,
        didUpdate previousCoordinateSpace: UICoordinateSpace,
        interfaceOrientation previousInterfaceOrientation: UIInterfaceOrientation,
        traitCollection previousTraitCollection: UITraitCollection
    ) {
        RootWindowScene.traitCollectionChanged()
    }
}
```

#### 4. Create `Info.plist`

The `Info.plist` must include all the keys shown below. Scene configuration values can be customized as long as they match the delegate class names:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBuildDate</key>
    <string>1183100400</string>
    <key>CFBundleExecutable</key>
    <string>$(EXECUTABLE_NAME)</string>
    <key>CFBundleIdentifier</key>
    <string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
    <key>CFBundleName</key>
    <string>$(PRODUCT_NAME)</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.0.0</string>
    <key>CFBundleVersion</key>
    <string>0</string>
    <key>CFFirstCompileDate</key>
    <string>1183100400</string>
    <key>CFTargetName</key>
    <string>$(TARGET_NAME)</string>
    <key>LSRequiresIPhoneOS</key>
    <true/>
    <key>NSPhotoLibraryAddUsageDescription</key>
    <string>Photo library access is requested to save images for Breadcrumbs capture.</string>
    <key>UIApplicationSceneManifest</key>
    <dict>
        <key>UIApplicationSupportsMultipleScenes</key>
        <false/>
        <key>UISceneConfigurations</key>
        <dict>
            <key>UIWindowSceneSessionRoleApplication</key>
            <array>
                <dict>
                    <key>UISceneConfigurationName</key>
                    <string>Default Configuration</string>
                    <key>UISceneDelegateClassName</key>
                    <string>$(PRODUCT_MODULE_NAME).SceneDelegate</string>
                </dict>
            </array>
        </dict>
    </dict>
    <key>UILaunchScreen</key>
    <dict/>
    <key>UISupportedInterfaceOrientations</key>
    <array>
        <string>UIInterfaceOrientationLandscapeLeft</string>
        <string>UIInterfaceOrientationLandscapeRight</string>
        <string>UIInterfaceOrientationPortrait</string>
        <string>UIInterfaceOrientationPortraitUpsideDown</string>
    </array>
</dict>
</plist>
```

> `CFBuildDate` and `CFFirstCompileDate` use a placeholder value (`1183100400`) that is replaced on first build by the run-script phase below.

> **Important:** Verify that `Info.plist` does **not** appear in the target's **Copy Bundle Resources** build phase. Xcode sometimes adds it automatically. If it does appear there, remove it – the property list is read by the build system directly and should not be copied into the app bundle as a resource. The bootstrap script handles this removal automatically.

#### 5. Add a Run Script Build Phase

In the target's **Build Phases**, add a **Run Script** phase. Uncheck *Based on dependency analysis*, and add `$(SRCROOT)/$(INFOPLIST_FILE)` under **Output Files**:

```bash
#!/bin/bash

set -e
PLIST="$INFOPLIST_FILE"

# Increment build number
BUILD_NUMBER=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$PLIST")
BUILD_NUMBER=$((BUILD_NUMBER + 1))

# Current build timestamp
BUILD_DATE=$(date +%s)

# Update CFBuildDate and CFBundleVersion
/usr/libexec/PlistBuddy -c "Set :CFBuildDate $BUILD_DATE" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$PLIST"

# Conditionally set CFFirstCompileDate
PLACEHOLDER_FIRST_COMPILE_DATE="1183100400"
CURRENT_FIRST_COMPILE_DATE=$(/usr/libexec/PlistBuddy -c "Print :CFFirstCompileDate" "$PLIST" 2>/dev/null || echo "")

if [[ "$CURRENT_FIRST_COMPILE_DATE" == "$PLACEHOLDER_FIRST_COMPILE_DATE" ]]; then
  /usr/libexec/PlistBuddy -c "Set :CFFirstCompileDate $BUILD_DATE" "$PLIST"
fi
```

This script automatically increments the build number and records the build date during each build. On the first build, it also records the initial compile date.

> **Important:** The script rewrites `Info.plist` in place, so the phase must declare the file as an output. The build system then runs the script before it processes the property list. Without the declaration, a build can embed the values from the previous build – or, on the first build, the placeholder values.

#### 6. (Optional) Embed Package Versions

In the target's **Build Phases**, add a second **Run Script** phase. Uncheck *Based on dependency analysis*, and add `$(TARGET_BUILD_DIR)/$(UNLOCALIZED_RESOURCES_FOLDER_PATH)/Package.resolved` under **Output Files**:

```bash
#!/bin/bash

set -e
RESOLVED="$PROJECT_FILE_PATH/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"
RESOURCES="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"

# Embed resolved package versions
if [[ -f "$RESOLVED" ]]; then
  mkdir -p "$RESOURCES"
  cp -f "$RESOLVED" "$RESOURCES/Package.resolved"
else
  rm -f "$RESOURCES/Package.resolved"
fi
```

This script copies the project's `Package.resolved` file into the app bundle during each build. AppSubsystem reads the embedded file to report the version of each package the project resolves – see [Package Versions](#package-versions).

> **Note:** Without this phase, `resolvedPackages` is empty, and the build-info overlay does not offer the **Package Versions** button.

> **Note:** If the project belongs to a workspace, Xcode writes `Package.resolved` to the workspace's `xcshareddata/swiftpm` directory instead. Set `RESOLVED` to that path.

#### 7. Adjust Build Settings

Set the following in the target's **Build Settings**:

| Setting | Value | Purpose |
|---|---|---|
| `ENABLE_USER_SCRIPT_SANDBOXING` | `NO` | Allows the run-script phases to modify the property list and to read `Package.resolved`. |
| `GENERATE_INFOPLIST_FILE` | `NO` | Tells Xcode to use the custom `Info.plist` rather than generating one. |
| `INFOPLIST_FILE` | `$(TARGET_NAME)/Info.plist` | Specifies the property list path for the build system – adjust the value if `Info.plist` is in a different location. |
| `SUPPORTED_PLATFORMS` | `iphoneos iphonesimulator` | Restricts the target to iOS. |
| `TARGETED_DEVICE_FAMILY` | `1,2` | Limits the target to iPhone and iPad. |

#### 8. (Optional) Suppress System Log Output

Open the scheme editor (**Product → Scheme → Edit Scheme…**), select the **Run** action, and navigate to the **Arguments** tab. Under **Environment Variables**, add:

| Variable | Value |
|---|---|
| `OS_ACTIVITY_MODE` | `disable` |

This suppresses the default system logging that appears in the Xcode console at launch, keeping the console output focused on app-level messages from the AppSubsystem logger.

#### 9. Run

Build and run. After completing these steps, AppSubsystem is fully active – theming, logging, localization, developer tools, and all supporting infrastructure.

---

## Module Reference

AppSubsystem is composed of nine internal modules, each with a focused responsibility:

| Module | Purpose |
|---|---|
| **Foundation** | Core infrastructure: build lifecycle ([`Build`](Sources/Modules/Foundation/Services/Public/Build.swift)), resolved package versions ([`ResolvedPackage`](Sources/Modules/Foundation/Models/Public/ResolvedPackage.swift)), logging ([`Logger`](Sources/Modules/Foundation/Services/Public/Logger.swift)), caching ([`@Cached`](Sources/Modules/Foundation/Models/Public/Cache.swift), [`CacheDomain`](Sources/Modules/Foundation/Models/Public/Namespaces/CacheDomain.swift)), persistence ([`@Persistent`](Sources/Modules/Foundation/Models/Public/Persistent.swift), [`PersistentStorageKey`](Sources/Modules/Foundation/Models/Public/Namespaces/PersistentStorageKey.swift)), async work coalescing ([`Coalescer`](Sources/Modules/Foundation/Models/Public/Coalescers/Coalescer.swift), [`SingleSlotCoalescer`](Sources/Modules/Foundation/Models/Public/Coalescers/SingleSlotCoalescer.swift)), various property wrappers, [`AppConstants`](Sources/Modules/Foundation/Constants/AppConstants.swift), [`CoreKit`](Sources/Modules/Foundation/Services/Public/CoreKit/CoreKit.swift), UI components, view modifiers, and extensions. |
| **Reducer** | The [`Reducer`](Sources/Modules/Reducer/Protocols/Reducer.swift) protocol, [`ViewModel`](Sources/Modules/Reducer/Models/ViewModel.swift), [`Reduce`](Sources/Modules/Reducer/Models/Reduce.swift), and [`ReducerBuilder`](Sources/Modules/Reducer/Models/ReducerBuilder.swift) for unidirectional state management. |
| **Effect** | The [`Effect`](Sources/Modules/Effect/Public/Effect.swift) type and [`Send`](Sources/Modules/Effect/Public/Send.swift) callback for describing asynchronous work, including cancellation and merge support. |
| **Dependency Injection** | The [`@Dependency`](Sources/Modules/Dependency%20Injection/Models/Dependency.swift) and [`@ObservedDependency`](Sources/Modules/Dependency%20Injection/Models/ObservedDependency.swift) property wrappers, [`DependencyKey`](Sources/Modules/Dependency%20Injection/Protocols/DependencyKey.swift) protocol, [`DependencyValues`](Sources/Modules/Dependency%20Injection/Services/Public/DependencyValues.swift) container, and scope propagation. |
| **Shared** | The [`EventStream`](Sources/Modules/Shared/Models/EventStream.swift) broadcaster for typed occurrences and the [`StateStream`](Sources/Modules/Shared/Models/StateStream.swift) container for values that emit changes, declared on and resolved through the [`SharedEvents`](Sources/Modules/Shared/Models/SharedEvents.swift) and [`SharedStates`](Sources/Modules/Shared/Models/SharedStates.swift) containers for reactive cross-feature communication. |
| **Theming** | [`UITheme`](Sources/Modules/Theming/Models/UITheme.swift) definitions, [`ThemeService`](Sources/Modules/Theming/Services/ThemeService.swift), [`ThemedView`](Sources/Modules/Theming/Views/Public/ThemedView.swift), and convenience color extensions for runtime appearance swapping. |
| **Localization** | Source-based string resolution through [`LocalizationSource`](Sources/Modules/Localization/Models/Public/LocalizationSource.swift), the [`@Localized`](Sources/Modules/Localization/Models/Public/Localized.swift) property wrapper, the [`LocalizedStringKeyRepresentable`](Sources/Modules/Localization/Protocols/LocalizedStringKeyRepresentable.swift) protocol, and the [`Localization`](Sources/Modules/Localization/Services/Public/Localization.swift) property list generation service. |
| **Navigation** | The [`Navigating`](Sources/Modules/Navigation/Protocols/NavigatingProtocol.swift) and [`NavigatorState`](Sources/Modules/Navigation/Protocols/NavigatorStateProtocol.swift) protocols, [`NavigationCoordinator`](Sources/Modules/Navigation/Services/NavigationCoordinator.swift), and the [`@Navigator`](Sources/Modules/Navigation/Models/Navigator.swift) / [`@ObservedNavigator`](Sources/Modules/Navigation/Models/ObservedNavigator.swift) property wrappers for coordinated presentation. |
| **Developer Mode** | [`DevModeService`](Sources/Modules/Developer%20Mode/Services/DevModeService.swift), [`DevModeAction`](Sources/Modules/Developer%20Mode/Models/Public/DevModeAction.swift), and the [`DevModeAppActionDelegate`](Sources/Modules/Developer%20Mode/Protocols/DevModeAppActionDelegate.swift) for pre-release debugging tools. |

All modules are compiled into a single `AppSubsystem` library. There are no separate import targets.

---

## Architecture

### Reducers and View Models

State management follows a unidirectional data flow. Each feature defines a type that conforms to the [`Reducer`](Sources/Modules/Reducer/Protocols/Reducer.swift) protocol. A reducer declares a `State` type, an `Action` type, and a `reduce(into:action:)` method that applies actions to state and returns an [`Effect`](Sources/Modules/Effect/Public/Effect.swift) describing any asynchronous follow-up work.

```swift
struct CounterReducer: Reducer {
    enum Action {
        case increment
        case decrement
    }

    struct State: Equatable {
        var count = 0
    }

    func reduce(into state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .increment: state.count += 1
        case .decrement: state.count -= 1
        }

        return .none
    }
}
```

A [`ViewModel`](Sources/Modules/Reducer/Models/ViewModel.swift) pairs a reducer with its initial state and exposes that state to SwiftUI as a published property. The class adopts `@dynamicMemberLookup`, so state properties are accessible directly on the view model instance. Call `send(_:)` to dispatch an action:

```swift
struct CounterView: View {
    @StateObject var viewModel = ViewModel<CounterReducer>(
        initialState: .init(),
        reducer: CounterReducer()
    )

    var body: some View {
        Text("\(viewModel.count)")
        Button("Increment") { viewModel.send(.increment) }
    }
}
```

Create two-way SwiftUI bindings through `binding(for:sendAction:)`. The binding reads from the current state and dispatches an action whenever the value changes:

```swift
Toggle(
    "Enabled",
    isOn: viewModel.binding(
        for: \.isEnabled,
        sendAction: { .setEnabled($0) }
    )
)
```

For loading flows or other asynchronous sequences, `send(_:while:)` dispatches an action and suspends until a state predicate evaluates to `false`:

```swift
await viewModel.send(.refresh, while: \.isLoading)
```

> **Note:** [`ViewModel`](Sources/Modules/Reducer/Models/ViewModel.swift) is confined to the main actor. State mutations happen synchronously when `send(_:)` is called. The `Task` returned by `send(_:)` represents the lifetime of the resulting effect, not the state change itself.

### Effects

When an action requires asynchronous work, the reducer returns an [`Effect`](Sources/Modules/Effect/Public/Effect.swift) instead of `.none`. The runtime executes the effect after the state change and dispatches any resulting actions back to the reducer.

```swift
case .refresh:
    return .run { send in
        let items = await service.fetchItems()
        await send(.itemsLoaded(items))
    }
```

The effect system provides several type methods:

| Method | Purpose |
|---|---|
| `.none` | No follow-up work. |
| `.run { send in ... }` | General-purpose async work that may send zero or more actions. |
| `.fireAndForget { ... }` | Async work that does not produce actions, such as analytics or logging. |
| `.task { ... }` | Async work that returns a single optional action. Supports an optional `delay` parameter. |
| `.merge(...)` | Runs multiple effects in parallel. |

#### Cancellation

Mark long-running effects with `.cancellable(id:)` and cancel them later with `.cancel(id:)`. This is useful for work that should stop when conditions change, such as polling or observation:

```swift
case .startPolling:
    return .run { send in
        for await _ in clock.timer(interval: .seconds(5)) {
            await send(.poll)
        }
    }
    .cancellable(id: CancelIDs.polling)

case .stopPolling:
    return .cancel(id: CancelIDs.polling)
```

Pass `cancelInFlight: true` to automatically cancel any previously running effect with the same identifier before starting a new one.

#### Combining Effects

Use `merge` to run multiple effects concurrently:

```swift
return .merge(
    .fireAndForget { await analytics.track(.refreshed) },
    .task { await .itemsLoaded(service.fetchItems()) }
)
```

#### Dependency Scope

Effects created with `.run(priority:operation:)` and its variants automatically capture the current dependency scope. Dependencies resolved inside the effect closure see the same values that were active when the effect was created.

### Dependency Injection

Services and configuration are accessed through the [`@Dependency`](Sources/Modules/Dependency%20Injection/Models/Dependency.swift) property wrapper rather than singletons or initializer parameters:

```swift
@Dependency(\.urlSession) var urlSession: URLSession
```

#### Declaring a Dependency

Each dependency is defined in two steps. First, conform a type to the [`DependencyKey`](Sources/Modules/Dependency%20Injection/Protocols/DependencyKey.swift) protocol and implement the `resolve(_:)` method to provide the default value:

```swift
enum UserDefaultsDependency: DependencyKey {
    static func resolve(_ dependencies: DependencyValues) -> UserDefaults {
        .standard
    }
}
```

Then expose the dependency on [`DependencyValues`](Sources/Modules/Dependency%20Injection/Services/Public/DependencyValues.swift) through a computed property. This enables key-path-based access at the call site:

```swift
extension DependencyValues {
    var userDefaults: UserDefaults {
        get { self[UserDefaultsDependency.self] }
        set { self[UserDefaultsDependency.self] = newValue }
    }
}
```

#### Using Dependencies

Use [`@Dependency`](Sources/Modules/Dependency%20Injection/Models/Dependency.swift) in reducers, services, or other non-view code:

```swift
@Dependency(\.userDefaults) var userDefaults: UserDefaults
```

For SwiftUI views that need to observe an `ObservableObject` dependency and update when it changes, use [`@ObservedDependency`](Sources/Modules/Dependency%20Injection/Models/ObservedDependency.swift) instead:

```swift
@ObservedDependency(\.sessionManager) var sessionManager: SessionManager
```

#### Scope Propagation

Each access to a [`@Dependency`](Sources/Modules/Dependency%20Injection/Models/Dependency.swift) property resolves the value from the current dependency scope, which is propagated through Swift's structured concurrency via `@TaskLocal`. Scopes set with `DependencyScopes.withDependencies` are visible to any `@Dependency` access within that task. Effects automatically capture and restore the active scope, so dependencies resolved inside an effect closure see the same values that were active when the effect was created.

### Reactive Observation

Values that need to be shared across feature boundaries are expressed with two primitives, chosen by whether a current value is meaningful:

- [`EventStream`](Sources/Modules/Shared/Models/EventStream.swift) broadcasts occurrences that carry a typed payload – such as a refresh signal or a change delta – and stores nothing.
- [`StateStream`](Sources/Modules/Shared/Models/StateStream.swift) holds a value – such as authentication state or a visibility flag – and shares its changes with subscribers.

#### Declaring Shared Values

Declare events as computed properties on [`SharedEvents`](Sources/Modules/Shared/Models/SharedEvents.swift) using `event()`, and state as computed properties on [`SharedStates`](Sources/Modules/Shared/Models/SharedStates.swift) using `state(_:)`. Use `EventStream<Void>` for signals that carry no payload:

```swift
public extension SharedEvents {
    var sessionDidExpire: EventStream<Void> { event() }
    var storeDidChange: EventStream<StoreChange> { event() }
}

public extension SharedStates {
    var isLoggedIn: StateStream<Bool> { state(false) }
}
```

Each declaration resolves its instance lazily from its container, keyed by the declaring property. Both containers are scoped dependencies, so tests can call `resetSharedValues()` to isolate shared state:

```swift
try await DependencyScopes.withDependencies {
    $0.resetSharedValues()
} operation: {
    // Shared values resolved here are isolated to this scope.
}
```

#### Writing Values and Sending Events

Access a `StateStream` through the [`@SharedState`](Sources/Modules/Shared/Models/SharedState.swift) property wrapper. Reads and writes go through the wrapped value; the projected value (`$`) exposes the underlying `StateStream`:

```swift
@SharedState(\.isLoggedIn) private var isLoggedIn

isLoggedIn = true
```

When a new value depends on the old one, mutate atomically with `withValue(_:)` instead of separate reads and writes:

```swift
$isLoggedIn.withValue { $0.toggle() }
```

Events have their own wrapper – access an `EventStream` through the [`@SharedEvent`](Sources/Modules/Shared/Models/SharedEvent.swift) property wrapper and send with `send(_:)`:

```swift
@SharedEvent(\.sessionDidExpire) private var sessionDidExpire
@SharedEvent(\.storeDidChange) private var storeDidChange

sessionDidExpire.send()
storeDidChange.send(change)
```

All accesses are safe from any isolation context, and every subscriber observes writes and events in the same order.

Each kind has exactly one access path: `@SharedEvent` is the only way to reach an `EventStream`, and `@SharedState` is the only way to reach a `StateStream` – neither container is resolvable through `@Dependency`.

> **Note:** `@SharedState` is not a SwiftUI `DynamicProperty`. Reading a shared value in a view's `body` does not invalidate the view when the value changes – reactivity flows exclusively through `observing(_:_:)` subscriptions and reducer state.

#### Subscribing from View Models

Subscribe a view model with [`observing(_:_:)`](Sources/Modules/Reducer/Models/ViewModel.swift), mapping each element to a reducer action. Each call returns the view model, so subscriptions chain directly after the initializer. In a view initializer, declare the wrappers as locals – a stored property cannot be referenced within the `wrappedValue:` autoclosure:

```swift
init(_ viewModel: ViewModel<SettingsReducer>) {
    @SharedState(\.isLoggedIn) var isLoggedIn
    @SharedEvent(\.sessionDidExpire) var sessionDidExpire

    _viewModel = .init(
        wrappedValue: viewModel
            .observing($isLoggedIn.changes) { .isLoggedInChanged($0) }
            .observing(sessionDidExpire.events) { _ in .sessionExpired }
    )
}
```

Mapped actions are dispatched on the main actor with the element's payload delivered in the stream – there is no need to re-read the shared value. Return `nil` from the mapping closure to skip an element. The subscription tasks are retained by the view model and cancelled when it deinitializes, so subscriptions live exactly as long as the view model.

#### Subscribing from Services

Consumers without a view lifetime – a service that reacts to changing network conditions, for example – iterate the underlying streams directly. Each access creates an independent `AsyncStream`.

A `StateStream`'s `changes` stream yields the current value immediately upon subscription, then each subsequent write. If the consumer suspends while multiple writes occur, only the most recent value is retained:

```swift
for await isLoggedIn in $isLoggedIn.changes {
    guard isLoggedIn else { continue }
    // Handle login
}
```

A `EventStream`'s `events` stream yields only the payloads sent after subscription. Delivery is buffered without bound, so no event is dropped while the consumer is suspended:

```swift
for await change in storeDidChange.events {
    // Handle every change.
}
```

Both streams finish when the shared value they belong to deallocates.

> **Note:** [`EventStream`](Sources/Modules/Shared/Models/EventStream.swift) and [`StateStream`](Sources/Modules/Shared/Models/StateStream.swift) are thread-safe. Values can be read, written, and sent from any isolation context. Subscribers receive elements on whatever isolation they iterate from.

### Theming

Appearance is driven by [`UITheme`](Sources/Modules/Theming/Models/UITheme.swift) values. Each theme defines a set of [`ColoredItem`](Sources/Modules/Theming/Models/UITheme+DataModels.swift) entries that map [`ColoredItemType`](Sources/Modules/Theming/Models/ColoredItemType.swift) values to colors, along with a `UIUserInterfaceStyle` preference.

#### Defining a Theme

Create a [`UITheme`](Sources/Modules/Theming/Models/UITheme.swift) by providing a name, a set of colored items, and an optional interface style:

```swift
let oceanTheme = UITheme(
    name: "Ocean",
    items: [
        .init(.background, set: .init(.systemBlue)),
        .init(.titleText, set: .init(.white)),
    ],
    style: .dark
)
```

Register available themes by providing a [`UIThemeListDelegate`](Sources/Modules/Foundation/Protocols/Public/Delegates/UIThemeListDelegate.swift) to `AppSubsystem.delegates`. The default delegate provides a single theme.

#### Applying Themes

Set the active theme at runtime through [`ThemeService`](Sources/Modules/Theming/Services/ThemeService.swift):

```swift
ThemeService.setTheme(oceanTheme)
```

The current theme is persisted across launches. During initialization, the subsystem restores the last-active theme automatically.

#### Themed Views

Wrap view content in a [`ThemedView`](Sources/Modules/Theming/Views/Public/ThemedView.swift) so that it responds to theme changes:

```swift
var body: some View {
    ThemedView {
        Text("Hello")
            .foregroundStyle(Color.titleText)
    }
}
```

By default, themed views update colors in place without rebuilding the view hierarchy. Set `redrawsOnAppearanceChange` to `true` when the view tree itself depends on values resolved at construction time.

### Localization

Multi-language support is provided through property-list-based string tables and an integrated translation pipeline.

#### Localization Sources

AppSubsystem maintains its own localized strings property list for framework-provided UI strings such as alert titles and button labels. Apps may provide a separate property list for app-specific strings. The two never need to share keys.

The [`LocalizationSource`](Sources/Modules/Localization/Models/Public/LocalizationSource.swift) enum identifies which property list to read from:

| Source | Property List | Bundle |
|---|---|---|
| `.app()` | `LocalizedStrings` (configurable) | Main bundle. |
| `.custom(bundle:plistName:)` | Configurable | Configurable. |
| `.subsystem` | `LocalizedStrings` | AppSubsystem module bundle. |

#### Defining String Keys

Define string keys by conforming an enum to [`LocalizedStringKeyRepresentable`](Sources/Modules/Localization/Protocols/LocalizedStringKeyRepresentable.swift):

```swift
enum StringKey: String, LocalizedStringKeyRepresentable {
    case helloWorld

    var referent: String { rawValue.snakeCased }
}
```

#### Resolving Strings

Use [`@Localized`](Sources/Modules/Localization/Models/Public/Localized.swift) to declare a string property whose value is resolved from a given source by key and language code:

```swift
@Localized(key: StringKey.helloWorld, source: .app())
var greeting: String
```

Define a constrained extension on `Localized` to provide a default source for your key type:

```swift
extension Localized where T == StringKey {
    init(
        _ key: StringKey,
        languageCode: String = RuntimeStorage.languageCode,
        source: LocalizationSource = .app()
    ) {
        self.init(
            key: key,
            languageCode: languageCode,
            source: source
        )
    }
}
```

With this extension in place:

```swift
@Localized(.helloWorld) var greeting: String
```

The lookup is backed by an internal cache, so repeated accesses do not re-read the property list from disk.

#### Accessing Subsystem Strings

AppSubsystem's property list includes localized strings for framework-provided UI elements such as "Cancel" and "Done." Apps can resolve these strings by declaring an available subsystem key in their own [`LocalizedStringKeyRepresentable`](Sources/Modules/Localization/Protocols/LocalizedStringKeyRepresentable.swift)-conforming enum and passing `.subsystem` as the source. For the full list of available keys, see [`SubsystemStringKey.swift`](Sources/Modules/Localization/Models/Internal/SubsystemStringKey.swift).

The following example resolves the `cancel` key from the subsystem's property list and defaults all other keys to the app's:

```swift
extension Localized where T == StringKey {
    init(
        _ key: StringKey,
        languageCode: String = RuntimeStorage.languageCode,
        source: LocalizationSource = .app()
    ) {
        var source = source
        if key == .cancel {
            source = .subsystem
        }

        self.init(
            key: key,
            languageCode: languageCode,
            source: source
        )
    }
}
```

> **Note:** Most apps do not need to reference the subsystem's strings.

#### Generating the Property List

Use [`Localization`](Sources/Modules/Localization/Services/Public/Localization.swift) to translate a string into every supported language and write the results to a property list in the app's temporary directory. If a property list with the specified name exists in the configured bundle, its entries are preserved in the output.

```swift
let filePath = try await Localization.createPLIST(
    translating: "Hello, world!"
)
```

On success, the method returns the file path of the generated property list. Pass a [`PropertyListConfiguration`](Sources/Modules/Localization/Services/Public/Localization.swift) to control the output file name, the bundle searched for existing entries, and the overwrite behavior.

Each set of translations is stored under a top-level dictionary key in the property list. When no key is provided, the method derives one automatically from the first three words of the input, stripped of non-letter characters, lowercased, and joined with underscores. To specify the key explicitly, pass the `withKey` parameter:

```swift
let filePath = try await Localization.createPLIST(
    translating: "Hello, world!",
    withKey: "greeting"
)
```

> **Note:** Non-letter characters are stripped before derivation. For example, `"Hello, world!"` produces the key `hello_world`.

To apply processing to translated strings before they are written – such as capitalization rules, character stripping, or sentinel replacements – pass a [`ProcessingConfiguration`](Sources/Modules/Localization/Services/Public/Localization.swift). When a configuration is provided, operations are applied in order: capitalization, sentinel replacement, then character stripping. All translations are sanitized and trimmed of leading and trailing spaces and non-breaking spaces regardless of whether a processing configuration is provided.

> **Note:** [`ProcessingConfiguration`](Sources/Modules/Localization/Services/Public/Localization.swift) requires at least one non-`nil` parameter. Passing `nil` for all three triggers a runtime assertion failure.

For additional transformation after processing is complete, pass a closure to the `postProcessingTransformation` parameter. The closure receives the fully processed string and returns the transformed result. To provide a custom translation implementation, pass a closure to the `translate` parameter.

#### Dynamic Translation

For runtime translation of content not present in the property list, the `TranslationService` provides asynchronous methods with progress HUD and timeout support. Toast and alert content can be translated at runtime before presentation.

### Navigation

Navigation is coordinated through three protocols and a coordinator class that together manage stack, sheet, and modal presentation from a single published state value.

#### Defining Navigation State

Conform to [`NavigatorState`](Sources/Modules/Navigation/Protocols/NavigatorStateProtocol.swift) to declare the three presentation channels available in the app. Each channel uses a [`Paths`](Sources/Modules/Navigation/Protocols/NavigatorStateProtocol.swift)-conforming type to enumerate its destinations:

```swift
struct AppNavigationState: NavigatorState {
    var modal: ModalPath? = nil
    var sheet: SheetPath? = nil
    var stack: [SeguePath] = []
}
```

#### Defining Routes

Conform to [`Navigating`](Sources/Modules/Navigation/Protocols/NavigatingProtocol.swift) to describe how each route modifies the navigation state:

```swift
struct AppNavigator: Navigating {
    enum Route {
        case dismiss
        case home
        case profile(userID: String)
        case settings
    }

    func navigate(to route: Route, on state: inout AppNavigationState) {
        switch route {
        case .dismiss:
            state.sheet = nil
        case .home:
            state.stack.removeAll()
        case .profile(let userID):
            state.stack.append(.profile(userID: userID))
        case .settings:
            state.sheet = .settings
        }
    }
}
```

#### The Navigation Coordinator

[`NavigationCoordinator`](Sources/Modules/Navigation/Services/NavigationCoordinator.swift) owns the navigation state and publishes changes for SwiftUI. Create a coordinator with an initial state and a [`Navigating`](Sources/Modules/Navigation/Protocols/NavigatingProtocol.swift) instance, then store it in the [`NavigationCoordinatorResolver`](Sources/Modules/Navigation/Services/NavigationCoordinatorResolver.swift) so that property wrappers can find it:

```swift
let navigation = NavigationCoordinator(
    AppNavigationState(),
    navigating: AppNavigator()
)

NavigationCoordinatorResolver.shared.store(navigation)
```

Trigger navigation by calling `navigate(to:)`:

```swift
navigation.navigate(to: .profile(userID: "42"))
```

Use `navigable(_:route:)` to create a two-way binding suitable for SwiftUI presentation modifiers:

```swift
.sheet(item: navigation.navigable(\.sheet, route: { _ in .dismiss })) { path in
    // Destination view for path.
}
```

#### Property Wrappers

Use [`@Navigator`](Sources/Modules/Navigation/Models/Navigator.swift) to access the coordinator in non-view code, and [`@ObservedNavigator`](Sources/Modules/Navigation/Models/ObservedNavigator.swift) to access it in SwiftUI views with automatic observation:

```swift
@ObservedNavigator var navigation: NavigationCoordinator<AppNavigator>
```

### Persistence

The [`@Persistent`](Sources/Modules/Foundation/Models/Public/Persistent.swift) property wrapper persists a `Codable` value across launches through a strongly typed [`PersistentStorageKey`](Sources/Modules/Foundation/Models/Public/Namespaces/PersistentStorageKey.swift). Values are encoded as binary property lists automatically, falling back to JSON when property list coding is not supported. A value that is already stored natively in `UserDefaults` (such as a `Bool`, `Int`, or `String`) is read directly.

#### Defining Keys

Declare keys as static properties on [`PersistentStorageKey`](Sources/Modules/Foundation/Models/Public/Namespaces/PersistentStorageKey.swift):

```swift
extension PersistentStorageKey {
    static let hasCompletedOnboarding = PersistentStorageKey("hasCompletedOnboarding")
    static let lastSyncDate = PersistentStorageKey("lastSyncDate")
}
```

Using a dedicated key type prevents raw-string typos and makes it straightforward to audit every persisted value in the app.

#### Reading and Writing Values

Use [`@Persistent`](Sources/Modules/Foundation/Models/Public/Persistent.swift) to declare a property that reads from and writes to persistent storage:

```swift
@Persistent(.hasCompletedOnboarding) var hasCompletedOnboarding: Bool?
@Persistent(.lastSyncDate) var lastSyncDate: Date?
```

The wrapped value is always optional. Reading returns `nil` when no value has been stored for the key. Assigning `nil` removes the entry entirely.

Custom `Codable` types work the same way:

```swift
@Persistent(.userPreferences) var preferences: UserPreferences?
```

#### Storage Strategy

Small values are stored in `UserDefaults`. When the encoded representation of a value reaches 16 KB, the wrapper compresses the data using LZ4 and writes it to a file in the app's Application Support directory instead. This transition is automatic and transparent – reading and writing through the property wrapper behaves the same regardless of where the value is stored.

#### In-Memory Cache

`@Persistent` maintains a process-wide, write-through in-memory cache. Every write updates the cache, and every read checks it before falling back to disk. Values decoded from the persistent store are cached automatically so that subsequent reads within the same process do not repeat the decoding work.

The persistence cache is registered as a [`CacheDomain`](Sources/Modules/Foundation/Models/Public/Namespaces/CacheDomain.swift), so clearing all cache domains also clears the persistence cache.

> **Note:** Keys registered through the [`PermanentPersistentStorageKeyDelegate`](Sources/Modules/Foundation/Protocols/Public/Delegates/PermanentPersistentStorageKeyDelegate.swift) are preserved by `reset(preserving:)` under its default strategy, ensuring that critical values survive a full reset. Calling `reset(preserving:)` removes values from both `UserDefaults` and the Application Support directory, so filesystem-backed entries are cleaned up automatically.

### Async Work Coalescing

When multiple callers request the same asynchronous work concurrently, a coalescer resolves the overlap so that only one operation runs per key at a time. Callers share the result – or the error – of the operation they ultimately await.

AppSubsystem provides one coalescer actor, [`Coalescer`](Sources/Modules/Foundation/Models/Public/Coalescers/Coalescer.swift), and a single-slot alias of it. All slot management is concurrency-safe without external synchronization. The error an operation can throw is fixed per coalescer by its `Failure` type parameter – typically [`Exception`](Sources/Modules/Foundation/Models/Public/Exception.swift) – so every caller waiting on a key receives the same settlement, and a joined caller only ever receives an error its own signature can throw. Use `Never` for work that cannot fail: such a coalescer's calls need no `try`.

#### Coalescer

[`Coalescer`](Sources/Modules/Foundation/Models/Public/Coalescers/Coalescer.swift) maintains at most one in-flight operation per key. A `Policy`, fixed when the coalescer is created, determines how a call whose key already has work in flight is resolved:

| Policy | Behavior |
|---|---|
| `coalesce` | The caller joins the in-flight operation and receives its result. The default. |
| `replace` | The in-flight operation is cancelled and the caller's operation starts in its place. Every caller already waiting on that key receives the replacement's result. |
| `rerun` | The in-flight operation finishes undisturbed, then the caller's operation runs once more. Calls that arrive during a run collapse into one rerun, using the most recent caller's operation, and receive the rerun's result. |

```swift
// Throwing: callers share the result or the error.
let profiles = Coalescer<UserID, Profile, Exception>()
let profile = try await profiles(userID) { () async throws(Exception) -> Profile in
    try await loadProfile(userID)
}

// Non-throwing: the operation cannot fail, so neither can the call.
let counts = Coalescer<UserID, Int, Never>()
async let a = counts(userID) { await countMessages(userID) }
async let b = counts(userID) { await countMessages(userID) }
let (countA, countB) = await (a, b) // identical result
```

A caller is attached to the lane for its key in the same synchronous step that installs or updates that lane, so no operation can settle, be replaced, or be rerun between the two. The slot for a key is cleared by the operation itself, as its final step, in the same actor turn that delivers the result to every waiting caller. A finished operation is never left in place for a later caller to join.

By default, callers wait for the in-flight operation to settle even when their own task is cancelled. When abandoning the wait is preferable – racing network work against a fallback, for example – use `submitUnlessCancelled(_:_:)` instead. It returns `nil` if the calling task is cancelled before the operation settles, and throws the operation's error if the operation fails first. If the calling task is already cancelled on entry, no operation is started. In every case, the operation itself is never cancelled by an abandoned wait – other waiting callers still receive its result, and the slot is still cleared on completion:

```swift
// nil when the calling task is cancelled; the operation continues
// for any other coalesced callers.
let profile = try await profiles.submitUnlessCancelled(userID) { () async throws(Exception) -> Profile in
    try await loadProfile(userID)
}
```

> **Note:** `replace` relies on cooperative cancellation. The cancelled operation must check `Task.isCancelled` or call cancellation-aware APIs to stop promptly. An operation that ignores cancellation keeps running; its result is discarded, but its side effects are not undone.

#### SingleSlotCoalescer

[`SingleSlotCoalescer`](Sources/Modules/Foundation/Models/Public/Coalescers/SingleSlotCoalescer.swift) is `Coalescer` specialized to a single lane. It is a type alias over a unit key, with the key argument removed from each call, and takes the same `Policy` and `Failure`:

```swift
// Throwing: callers share the result or the error.
let profile = SingleSlotCoalescer<Profile, Exception>()
let current = try await profile { () async throws(Exception) -> Profile in
    try await loadProfile()
}

// Non-throwing: the operation cannot fail, so neither can the call.
let count = SingleSlotCoalescer<Int, Never>()
async let a = count { await countMessages() }
async let b = count { await countMessages() }
let (countA, countB) = await (a, b) // identical result

// Replacing: a newer query cancels the running one, and every
// caller still waiting receives the newer query's result.
let search = SingleSlotCoalescer<[Match], Exception>(policy: .replace)

// Rerunning: a refresh requested mid-refresh lets the current one
// finish, then runs once more so no request is served stale state.
let refresh = SingleSlotCoalescer<Void, Exception>(policy: .rerun)
```

### Developer Tools

Pre-release builds (any milestone before `generalRelease`) automatically include several diagnostic tools. All of them except the logger are disabled or hidden in general-release builds; logging is controlled by the `loggingEnabled` argument passed to `AppSubsystem.initialize`.

#### Build-Info Overlay

A persistent banner displays the build number, version, and milestone. It can be toggled through Developer Mode and is managed automatically by the subsystem.

#### Package Versions

AppSubsystem reports the version that each of the app's Swift package dependencies resolves to. In the build-info overlay, tap the build-info button, choose **View Build Information**, and then choose **Package Versions**. The alert lists each package by name with its version. A package that resolves to a branch or to a specific commit appears with the first seven characters of its commit identifier instead.

To read the same values in code, resolve `resolvedPackages` through the dependency system. Each [`ResolvedPackage`](Sources/Modules/Foundation/Models/Public/ResolvedPackage.swift) provides the package's `identity`, `name`, `location`, `version`, and `revision`, along with a `displayVersion` that describes either a version or a commit:

```swift
@Dependency(\.resolvedPackages) var resolvedPackages: [ResolvedPackage]

let alertKit = resolvedPackages.first { $0.identity == "alert-kit" }
let versionString = alertKit?.displayVersion
```

The values come from the project's `Package.resolved` file, which a Run Script build phase copies into the app bundle. The bootstrap script adds this phase automatically; to add it manually, see [Embed Package Versions](#6-optional-embed-package-versions). If the app bundle does not contain the file, `resolvedPackages` is empty and the **Package Versions** button does not appear.

Unlike the build-info overlay, `resolvedPackages` is available in every build, including general-release builds.

> **Important:** The embedded `Package.resolved` file is part of every build of the app, and it records the location of each package the project resolves.

#### Build Expiry

Pre-release builds enforce a 30-day evaluation period. The expiry date is calculated as the build date (recorded in `CFBuildDate`) plus 30 days. If `CFBuildDate` is absent, unset, or cannot be parsed, the build date is treated as the current date, so the evaluation period never ends. Once the period elapses, the app presents a full-screen gate on launch that requires a six-digit expiration override code to continue. If the correct code is not entered within 30 seconds, the app exits. General-release builds are exempt – the timebomb is never active when the milestone is `generalRelease`. The timebomb can also be toggled at runtime through the Developer Mode action menu.

> **Important:** Keep pre-release builds up to date. After 30 days a build becomes restricted and cannot be used without the expiration override code.

#### Breadcrumb Capture

Automated screenshot capture records the user's path through the app during debugging sessions. Enable or disable capture at runtime, with optional save-to-Photos support. Capture state is persisted between launches for pre-release builds and cleared automatically in general-release builds.

#### Logger

A domain-scoped logging system with session recording and subscriber-based filtering. Subscribe to specific domains through the [`LoggerDomainSubscriptionDelegate`](Sources/Modules/Foundation/Protocols/Public/Delegates/LoggerDomainSubscriptionDelegate.swift), and exclude domains from session records as needed:

```swift
Logger.log(
    .init("User tapped refresh.", metadata: .init(sender: self)),
    domain: .general
)
```

Each session record entry is written to two files in the temporary directory: the full session record at `Logger.sessionRecordFilePath`, whose name ends in `_full`, and a record for the entry's domain at `Logger.sessionRecordFilePath(for:)`, whose name ends in an underscore followed by the domain's identifier. `Logger.recordedDomains` lists the domains that have a session record file. Error reports attach the full session record along with the record of each domain the error was logged to.

Any log call can optionally surface a runtime issue in Xcode by passing `showRuntimeWarning: true`. Runtime issues appear in the issue navigator alongside compiler warnings and errors, making them useful for flagging conditions that merit attention during development.

> **Note:** Runtime issues are not visible when the `OS_ACTIVITY_MODE` environment variable is set to `disable`.

#### Developer Mode Menu

A customizable menu, presented as a sheet from the root view, provides app-specific debugging tasks at runtime. Actions are grouped by domain – app-domain actions above the subsystem's built-in actions – followed by an option to disable Developer Mode. Register actions through [`DevModeService`](Sources/Modules/Developer%20Mode/Services/DevModeService.swift):

```swift
DevModeService.addAction(
    DevModeAction(title: "Clear Caches") {
        @Dependency(\.coreKit) var core: CoreKit
        core.utils.clearCaches()
    }
)
```

An action that toggles a setting can present as an inline switch by passing `interaction: .switch(isOn:)` with the setting's current state. Related actions can be grouped under their own page by creating a destination action with `DevModeAction(title:iconConfiguration:isDestructive:destination:)`. Additional actions can be provided by registering a [`DevModeAppActionDelegate`](Sources/Modules/Developer%20Mode/Protocols/DevModeAppActionDelegate.swift) on `AppSubsystem.delegates`. Present the menu by calling `DevModeService.presentMenu()`; the call has no effect while the menu is already presented, and `DevModeService.isMenuPresented` reports whether it is. The menu refreshes itself after each action performs and whenever an alert is dismissed; an action whose state changes later should call `DevModeService.refreshMenu()` so its title or switch reflects the new value.

---

## Delegate Customization

Default behavior can be replaced or extended by registering delegates on `AppSubsystem.delegates`. Delegates with sensible defaults are provided automatically. Optional delegates start as `nil`. Delegates may be registered before or after calling `AppSubsystem.initialize`. Delegates that the subsystem reads during initialization – such as `loggerDomainSubscription` – should be registered beforehand so their values are available at setup time.

### Delegates with Defaults

| Delegate | Purpose | Default |
|---|---|---|
| `breadcrumbsCapture` | Screenshot capture for debugging. | Built-in [`Breadcrumbs`](Sources/Modules/Foundation/Services/Internal/Breadcrumbs.swift) implementation. |
| `cacheDomainList` | Application-specific cache domains. | The subsystem's built-in cache domains. |
| `loggerDomainSubscription` | Logger domain filtering and session-record exclusions. | Subscribes to the subsystem's built-in domains; excludes none from the session record. |
| `uiThemeList` | Available themes for the theme picker. | Single default theme. |

### Optional Delegates

| Delegate | Purpose |
|---|---|
| `buildInfoOverlayDotIndicatorColor` | Custom color for the build-info overlay indicator dot. |
| `devModeAppActions` | Additional actions in the Developer Mode menu. |
| `exceptionMetadata` | Controls which errors are reportable and provides user-facing descriptions. |
| `forcedUpdateModal` | Enables the forced-update flow and provides the install button's redirect URL. |
| `permanentPersistentStorageKeys` | Keys that are preserved when persistent storage is reset. |

Register delegates individually or in a single call:

```swift
AppSubsystem.delegates.register(
    exceptionMetadataDelegate: MyExceptionDelegate(),
    uiThemeListDelegate: MyThemeListDelegate()
)

AppSubsystem.delegates.registerExceptionMetadataDelegate(MyExceptionDelegate())
```

---

## Conventions

AppSubsystem is an opinionated framework. Adopting it means adopting its conventions:

- **Main-actor isolation.** Reducers, view models, and most UI-facing services are confined to the main actor. The framework asserts at runtime if this invariant is violated. Asynchronous work runs in effects, which execute off the main actor and send results back through a [`Send`](Sources/Modules/Effect/Public/Send.swift) callback.

- **State is always equatable.** Reducer state must conform to `Equatable`. The view model compares the state before and after each action and publishes a change only when the values differ. If a reducer modifies state back to its original value, no view update occurs.

- **Actions over callbacks.** Rather than passing closures between components, the framework favors dispatching actions. This keeps data flow visible, testable, and easy to follow.

- **Constants by extension.** [`AppConstants`](Sources/Modules/Foundation/Constants/AppConstants.swift) provides empty inner enums (`CGFloats`, `Colors`, and `Strings`) that apps extend with domain-scoped values. This keeps constants discoverable through autocompletion and prevents naming collisions.

- **Scene-based window management.** [`RootWindowScene`](Sources/Modules/Foundation/Views/Internal/Root/RootWindowScene.swift) owns the window hierarchy. It creates the main content window, an overlay window for toasts and the build-info overlay, and a status-bar window. Apps should not create their own `UIWindow` instances.

- **Delegate-driven customization.** The framework does not use subclassing for customization. Behavior is adjusted by registering delegate conformances on `AppSubsystem.delegates`. Defaults are provided where possible; override only what is needed.

- **Swift 6 strict concurrency.** The package compiles with full sendability checking enabled. All public types are designed for safe use across isolation boundaries.

---

## Dependencies

AppSubsystem builds on three companion packages:

| Package | Purpose |
|---|---|
| [AlertKit](https://github.com/grantbrooksgoodman/alert-kit) | Structured alert and HUD presentation with integrated translation support. |
| [ComponentKit](https://github.com/grantbrooksgoodman/component-kit) | Reusable SwiftUI component primitives. |
| [Translator](https://github.com/grantbrooksgoodman/translator) | Asynchronous translation pipeline with local archiving and language recognition services. |

---

© NEOTechnica Corporation. All rights reserved.
