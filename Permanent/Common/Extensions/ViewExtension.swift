//
//  ViewExtension.swift
//  Permanent
//
//  Created by Lucian Cerbu on 13.11.2023.
//

import SwiftUI
import Combine

extension View {
    /// The dark-blue bar of a metadata sheet: a white title, and a white X at the top right that closes it.
    /// The dark scheme keeps the X's iOS 26 glass dark on the blue, as the app's other bars are.
    func darkBarSheet(title: String, onClose: @escaping () -> Void) -> some View {
        navigationBarTitle(title, displayMode: .inline)
            .toolbarBackground(Color.darkBlue, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .foregroundColor(.white)
                    }
                    .accessibilityLabel("Close".localized())
                }
            }
    }
}

extension View {
    /// A bar that stays at the top or the bottom of a scroll view. From iOS 26 the content scrolls under the
    /// bar and the system blurs that edge. Before iOS 26 the bar stands on white.
    @ViewBuilder
    func scrollEdgeBar<Bar: View>(edge: VerticalEdge, @ViewBuilder bar: () -> Bar) -> some View {
        if #available(iOS 26.0, *) {
            // Soft: the content fades under the bar. The system's own choice here is a white band with a line.
            safeAreaBar(edge: edge, content: bar)
                .scrollEdgeEffectStyle(.soft, for: edge == .top ? .top : .bottom)
        } else {
            safeAreaInset(edge: edge) {
                bar().background(Color.white.ignoresSafeArea(edges: edge == .top ? .top : .bottom))
            }
        }
    }
}

extension View {
    /// A scroll view that does not move when all its content is on the screen. Before iOS 16.4 it bounces as before.
    @ViewBuilder
    func bouncesOnlyWhenContentIsLonger() -> some View {
        if #available(iOS 16.4, *) {
            scrollBounceBehavior(.basedOnSize)
        } else {
            self
        }
    }
}

extension View {
    var keyboardPublisher: AnyPublisher<(isFirstResponder: Bool, aView: any View), Never> {
    Publishers
      .Merge(
        NotificationCenter
          .default
          .publisher(for: UIResponder.keyboardWillShowNotification)
          .map { _ in (true, self) },
        NotificationCenter
          .default
          .publisher(for: UIResponder.keyboardWillHideNotification)
          .map { _ in (false, self) })
      .debounce(for: .seconds(0.1), scheduler: RunLoop.main)
      .eraseToAnyPublisher()
  }
}

extension View {
    func placeholder<Content: View>(
        when shouldShow: Bool,
        alignment: Alignment = .leading,
        @ViewBuilder placeholder: () -> Content) -> some View {
        ZStack(alignment: alignment) {
            placeholder().opacity(shouldShow ? 1 : 0)
            self
        }
    }
}
