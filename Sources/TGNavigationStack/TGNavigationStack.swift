import SwiftUI

/// A wrapper around SwiftUI `NavigationStack` that connects to `NavigationState`
/// and dispatches `NavigationAction`s back into a reducer pipeline.
public struct TGNavigationStack<Route: TGRoute, Root: View, Destination: View, ModalContent: View>: View {
    public typealias ModalDestination = (Route, PresentationStyle, @escaping @MainActor () -> Void) -> ModalContent

    private let state: NavigationState<Route>
    private let dispatch: @MainActor (NavigationAction<Route>) -> Void
    private let root: () -> Root
    private let destination: (Route) -> Destination
    private let modalDestination: ModalDestination?

    /// Creates a stack whose modals are wrapped by `modalDestination`.
    ///
    /// - Parameter modalDestination: Builds the modal view. Receives the route, the
    ///   style it is *actually* shown with (on macOS `.fullScreenCover` falls back to
    ///   `.sheet`), and a `dismiss` callback that dispatches `NavigationAction.dismiss`.
    ///   May return a different view type than `destination`, e.g. a `NavigationStack`
    ///   with a toolbar.
    public init(
        state: NavigationState<Route>,
        dispatch: @escaping @MainActor (NavigationAction<Route>) -> Void,
        @ViewBuilder root: @escaping () -> Root,
        @ViewBuilder destination: @escaping (Route) -> Destination,
        @ViewBuilder modalDestination: @escaping ModalDestination
    ) {
        self.state = state
        self.dispatch = dispatch
        self.root = root
        self.destination = destination
        self.modalDestination = modalDestination
    }

    public var body: some View {
        NavigationStack(path: pathBinding) {
            root()
                .navigationDestination(for: Route.self) { route in
                    destination(route)
                }
        }
        .sheet(item: presentedBinding(matching: .sheet)) { route in
            presentedView(route, style: .sheet)
        }
        #if !os(macOS)
        .fullScreenCover(item: presentedBinding(matching: .fullScreenCover)) { route in
            presentedView(route, style: .fullScreenCover)
        }
        #endif
    }

    @ViewBuilder
    private func presentedView(_ route: Route, style: PresentationStyle) -> some View {
        if let modalDestination {
            modalDestination(route, style, { @MainActor in
                dispatch(.dismiss)
            })
        } else {
            destination(route)
        }
    }

    private var pathBinding: Binding<[Route]> {
        Binding(
            get: { state.path },
            set: { dispatch(.setPath($0)) }
        )
    }

    private func presentedBinding(matching style: PresentationStyle) -> Binding<Route?> {
        Binding(
            get: { ModalPresentationRule.item(for: style, in: state) },
            set: { newValue in
                if ModalPresentationRule.shouldDismiss(writing: newValue, for: style, in: state) {
                    dispatch(.dismiss)
                }
            }
        )
    }
}

public extension TGNavigationStack where ModalContent == Destination {
    /// Creates a stack that renders modals with the same `destination` builder as pushes.
    init(
        state: NavigationState<Route>,
        dispatch: @escaping @MainActor (NavigationAction<Route>) -> Void,
        @ViewBuilder root: @escaping () -> Root,
        @ViewBuilder destination: @escaping (Route) -> Destination
    ) {
        self.state = state
        self.dispatch = dispatch
        self.root = root
        self.destination = destination
        self.modalDestination = nil
    }
}

/// Pure rules for mapping `NavigationState` onto SwiftUI's per-style modal bindings.
enum ModalPresentationRule {
    /// The style a modal is actually shown with on the current platform.
    /// macOS has no `fullScreenCover`, so it falls back to a sheet.
    static func resolvedStyle(_ style: PresentationStyle) -> PresentationStyle {
        #if os(macOS)
        return .sheet
        #else
        return style
        #endif
    }

    /// The item a modal binding for `style` should expose.
    static func item<Route>(for style: PresentationStyle, in state: NavigationState<Route>) -> Route? {
        guard let presented = state.presentationStyle, resolvedStyle(presented) == style else {
            return nil
        }
        return state.presentedRoute
    }

    /// Whether a write into the binding for `style` is a user dismissal of the active modal.
    ///
    /// SwiftUI also writes `nil` when it tears down a modal that the state already replaced
    /// (e.g. switching sheet → fullScreenCover). Those writes must not dismiss the new modal.
    static func shouldDismiss<Route>(
        writing newValue: Route?,
        for style: PresentationStyle,
        in state: NavigationState<Route>
    ) -> Bool {
        newValue == nil && item(for: style, in: state) != nil
    }
}
