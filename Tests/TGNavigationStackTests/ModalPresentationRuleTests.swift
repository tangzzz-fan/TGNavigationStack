import Testing
@testable import TGNavigationStack

struct ModalPresentationRuleTests {
    enum TestRoute: TGRoute {
        case detail
        case cart
    }

    typealias Rule = ModalPresentationRule

    // MARK: - item(for:in:)

    @Test func sheetBindingExposesRouteOnlyWhenPresentedAsSheet() {
        let state = NavigationState<TestRoute>(presentedRoute: .detail, presentationStyle: .sheet)

        #expect(Rule.item(for: .sheet, in: state) == .detail)
        #expect(Rule.item(for: .fullScreenCover, in: state) == nil)
    }

    @Test func nothingPresentedExposesNoItem() {
        let state = NavigationState<TestRoute>()

        #expect(Rule.item(for: .sheet, in: state) == nil)
        #expect(Rule.item(for: .fullScreenCover, in: state) == nil)
    }

    @Test func routeWithoutStyleExposesNoItem() {
        let state = NavigationState<TestRoute>(presentedRoute: .detail, presentationStyle: nil)

        #expect(Rule.item(for: .sheet, in: state) == nil)
        #expect(Rule.item(for: .fullScreenCover, in: state) == nil)
    }

    // MARK: - shouldDismiss(writing:for:in:)

    @Test func userDismissOfActiveModalDispatchesDismiss() {
        let state = NavigationState<TestRoute>(presentedRoute: .detail, presentationStyle: .sheet)

        #expect(Rule.shouldDismiss(writing: nil, for: .sheet, in: state))
    }

    @Test func nonNilWriteDoesNotDismiss() {
        let state = NavigationState<TestRoute>(presentedRoute: .detail, presentationStyle: .sheet)

        #expect(!Rule.shouldDismiss(writing: .detail, for: .sheet, in: state))
    }

    @Test func switchingStyleDoesNotDismissTheNewModal() {
        // Was: sheet. Reducer now holds a fullScreenCover. SwiftUI tearing down the
        // old sheet writes nil into the sheet binding — that must not kill the cover.
        let state = NavigationState<TestRoute>(presentedRoute: .cart, presentationStyle: .fullScreenCover)

        #if os(macOS)
        // On macOS the cover falls back to a sheet, so the sheet binding is the active one.
        #expect(Rule.shouldDismiss(writing: nil, for: .sheet, in: state))
        #else
        #expect(!Rule.shouldDismiss(writing: nil, for: .sheet, in: state))
        #expect(Rule.shouldDismiss(writing: nil, for: .fullScreenCover, in: state))
        #endif
    }

    @Test func staleNilWriteAfterDismissIsIgnored() {
        let state = NavigationState<TestRoute>()

        #expect(!Rule.shouldDismiss(writing: nil, for: .sheet, in: state))
    }

    // MARK: - Platform fallback

    @Test func fullScreenCoverResolvesPerPlatform() {
        #if os(macOS)
        #expect(Rule.resolvedStyle(.fullScreenCover) == .sheet)
        #else
        #expect(Rule.resolvedStyle(.fullScreenCover) == .fullScreenCover)
        #endif
        #expect(Rule.resolvedStyle(.sheet) == .sheet)
    }

    @Test func macOSShowsFullScreenCoverRequestAsSheet() {
        let state = NavigationState<TestRoute>(presentedRoute: .detail, presentationStyle: .fullScreenCover)

        #if os(macOS)
        #expect(Rule.item(for: .sheet, in: state) == .detail)
        #else
        #expect(Rule.item(for: .sheet, in: state) == nil)
        #endif
    }
}
