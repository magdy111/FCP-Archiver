// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit

struct ReportSheet: View {
    let text: String
    let isDark: Bool
    let rtl: Bool

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            GridBackground(dark: isDark).ignoresSafeArea()

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(tr("report"))
                        .font(Hand.font(24))
                        .foregroundColor(Theme.text(isDark))
                    Spacer()
                    Button(tr("done")) { dismiss() }
                        .paButton(true)
                        .keyboardShortcut(.cancelAction)
                }

                ScrollView {
                    Text(text.isEmpty ? tr("noReport") : text)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(Theme.text(isDark))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(4)
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Theme.card(isDark))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Theme.cardBorder(isDark), lineWidth: 1)
                )
            }
            .padding(20)
        }
        .frame(width: 720, height: 560)
        .preferredColorScheme(isDark ? .dark : .light)
        .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
    }
}
