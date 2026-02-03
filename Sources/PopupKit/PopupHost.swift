//
//  PopupHost.swift
//  PopupKit
//
//  Created by Kiefer Wiessler on 14/01/2026.
//

import SwiftUI

/// A container view that hosts popup views and manages their presentation.
///
/// `PopupHost` listens for popup state updates from the environment's `PopupCenter`
/// and displays the popup content accordingly, including handling the background overlay,
/// alignment, transitions, and interaction behavior.
public struct PopupHost<Content: View>: View {
    
    /// The main content view over which popups are presented.
    private let content: () -> Content
    
    @State private var popupCenter: PopupCenter = .init()
    
    // MARK: - Public API
    
    /// Creates a `PopupHost` wrapping the provided content.
    ///
    /// - Parameter content: A view builder that creates the main content.
    public init(@ViewBuilder _ content: @escaping () -> Content) {
        self.content = content
    }
    
    // MARK: - View Composition
    
    public var body: some View {
        ZStack {
            content()
                // Ensure main content is interactive if popup allows background interaction.
                .accessibilityAddTraits(
                    popupCenter.popup?.allowsBackgroundInteraction == true
                    ? .isModal
                    : []
                )
            
            if let popup = popupCenter.popup {
                // Background overlay
                if !popup.allowsBackgroundInteraction {
                    Color.black
                        .opacity(0.7)
                        .ignoresSafeArea()
                        .accessibilityAddTraits(.isModal)
                        .accessibilityHint(Text("Tap to dismiss popup"))
                        .onTapGesture {
                            if popup.dismissOnBackgroundTap {
                                popupCenter.dismiss()
                            }
                        }
                        .transition(.opacity)
                }
                
                // Popup content with alignment and transition
                popup.content
                    .transition(popup.transition)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: popup.alignment)
                    .animation(.default, value: popupCenter.popup)
            }
        }
        .environment(popupCenter)
    }
}
