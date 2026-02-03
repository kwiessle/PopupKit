//
//  PopupCenter.swift
//  PopupKit
//
//  Created by Kiefer Wiessler on 14/01/2026.
//

import Observation
import SwiftUI


struct AnyPopable: Popable, Equatable, Identifiable {
    let id: UUID = .init()
    let alignment: Alignment
    let dismissOnBackgroundTap: Bool
    let allowsBackgroundInteraction: Bool
    let duration: Duration?
    let transition: AnyTransition
    let content: AnyView
    init<P: Popable>(_ popable: P) {
        self.alignment = popable.alignment
        self.dismissOnBackgroundTap = popable.dismissOnBackgroundTap
        self.allowsBackgroundInteraction = popable.allowsBackgroundInteraction
        self.duration = popable.duration
        self.transition = popable.transition
        self.content = AnyView(popable.content)
    }
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id
    }
}

/// A protocol representing a popup that can be presented.
/// Popups define their alignment, dismissal behavior, duration, transition, and content.
public protocol Popable {
    /// The alignment of the popup on screen.
    var alignment: Alignment { get }

    /// Whether tapping the background dismisses the popup.
    var dismissOnBackgroundTap: Bool { get }
    
    /// Whether background interaction is allowed while this popup is displayed.
    var allowsBackgroundInteraction: Bool { get }

    /// Optional duration for which the popup is displayed.
    var duration: Duration? { get }

    /// The transition animation for the popup.
    var transition: AnyTransition { get }

    /// The content view of the popup.
    var content: AnyView { get }
}

/// A toast popup displayed typically at the bottom of the screen.
public struct Toast: Popable {
    public let alignment: Alignment = .bottom
    public let dismissOnBackgroundTap: Bool = false
    public let allowsBackgroundInteraction: Bool = true
    public let duration: Duration?
    public let transition: AnyTransition
    public let content: AnyView

    /// Creates a Toast popup.
    /// - Parameters:
    ///   - duration: Optional duration after which the toast is dismissed.
    ///   - content: A view builder that creates the content of the toast.
    public init(duration: Duration?, transition: AnyTransition? = nil, @ViewBuilder content: @escaping () -> some View) {
        self.duration = duration
        self.content = AnyView(content())
        self.transition = transition ?? .move(edge: .bottom).combined(with: .opacity)
    }
}

/// A banner popup displayed typically at the top of the screen.
public struct Banner: Popable {
    public let alignment: Alignment = .top
    public let dismissOnBackgroundTap: Bool = false
    public let allowsBackgroundInteraction: Bool = true
    public let duration: Duration? = nil
    public let transition: AnyTransition
    public let content: AnyView

    /// Creates a Banner popup.
    /// - Parameter content: A view builder that creates the content of the banner.
    public init(duration: Duration? = nil, transition: AnyTransition? = nil, @ViewBuilder content: @escaping () -> some View) {
        self.content = AnyView(content())
        self.transition = transition ?? .move(edge: .top).combined(with: .opacity)
    }
}

/// An alert popup typically centered on the screen.
public struct Alert: Popable {
    public let alignment: Alignment = .center
    public let dismissOnBackgroundTap: Bool
    public let allowsBackgroundInteraction: Bool = false
    public let duration: Duration?
    public let transition: AnyTransition = .scale.combined(with: .opacity)
    public let content: AnyView

    /// Creates an Alert popup.
    /// - Parameters:
    ///   - dismissOnBackgroundTap: Whether the alert dismisses when background is tapped.
    ///   - duration: Optional duration after which the alert is dismissed.
    ///   - content: A view builder that creates the content of the alert.
    public init(dismissOnBackgroundTap: Bool, duration: Duration?, @ViewBuilder content: @escaping () -> some View) {
        self.dismissOnBackgroundTap = dismissOnBackgroundTap
        self.duration = duration
        self.content = AnyView(content())
    }
}

/// Manages the presentation and dismissal of popups, maintaining a queue for multiple popups.
/// Ensures only one popup is presented at a time and handles automatic dismissal.
@MainActor
@Observable
public final class PopupCenter {

    /// The currently displayed popup, if any.
    private(set) var popup: AnyPopable?
    
    /// The queue of pending popups to be displayed.
    private var queue: [AnyPopable] = []
    
    /// The task responsible for automatic dismissal after a popup's duration.
    private var dismissTask: Task<Void, Never>?

    /// Presents a popup.
    /// If a popup is already displayed, this popup is appended to the queue.
    /// - Parameters:
    ///   - popable: The popup to present.
    ///   - animation: The animation to use for presentation (default is `.easeInOut`).
    public func present(_ popable: any Popable, animation: Animation = .easeInOut) {
        if popup != nil {
            queue.append(AnyPopable(popable))
        } else {
            withAnimation(animation) {
                display(popable)
            }
        }
    }

    /// Dismisses the currently displayed popup.
    /// If there is a queued popup, it will be displayed next.
    /// - Parameter animation: The animation to use for dismissal (default is `.easeInOut`).
    public func dismiss(animation: Animation = .easeInOut) {
        withAnimation(animation) {
            popup = nil
        }
        dismissTask?.cancel()
        dismissTask = nil
        showNextIfNeeded()
    }

    /// Removes all pending popups and dismisses any currently displayed popup.
    /// - Parameter animation: The animation to use for dismissal (default is `.easeInOut`).
    public func dismissAll(animation: Animation = .easeInOut) {
        queue.removeAll()
        dismiss(animation: animation)
    }

    // MARK: - Private Methods

    /// Displays the given popup and schedules its automatic dismissal if needed.
    /// - Parameter popable: The popup to display.
    private func display(_ popable: any Popable) {
        popup = AnyPopable(popable)
        scheduleDismissIfNeeded(popable)
    }

    /// Shows the next popup in the queue if available.
    private func showNextIfNeeded() {
        guard popup == nil, !queue.isEmpty else { return }
        let nextPopup = queue.removeFirst()
        withAnimation(.easeInOut) {
            display(nextPopup)
        }
    }

    /// Schedules automatic dismissal of the popup after its duration, if specified.
    /// Cancels any existing dismiss task before scheduling a new one.
    /// - Parameter popable: The popup to schedule dismissal for.
    private func scheduleDismissIfNeeded(_ popable: any Popable) {
        dismissTask?.cancel()
        guard let duration = popable.duration else { return }
        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                self?.dismiss()
            }
        }
    }
}
