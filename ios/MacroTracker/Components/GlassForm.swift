import SwiftUI

/// A form screen: scrolling input boxes and glass sections over the glow. Use in place of `Form` so every form
/// shares one ground, spacing and keyboard behavior.
struct GlassForm<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: 16) { content }
                .screenMargin()
                .padding(.vertical, 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(GlowBackground())
    }
}

/// One glass card of rows, with an optional caption above and note below. Each child view is a
/// row; hairlines go between rows on their own.
struct FormSection<Content: View>: View {
    var header: String?
    var footer: Text?
    @ViewBuilder var content: Content

    init(_ header: String? = nil, footer: Text? = nil, @ViewBuilder content: () -> Content) {
        self.header = header
        self.footer = footer
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let header { SectionCaption(text: header).padding(.horizontal, 16) }
            Group(subviews: content) { rows in
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        row
                        if row.id != rows.last?.id { Divider().padding(.leading, 16) }
                    }
                }
            }
            .glassCard()
            if let footer {
                footer
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
            }
        }
    }
}

/// A caption over loose input boxes, with no card behind them, such as "Per serving".
struct FieldGroup<Content: View>: View {
    var header: String
    @ViewBuilder var content: Content

    init(_ header: String, @ViewBuilder content: () -> Content) {
        self.header = header
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionCaption(text: header).padding(.horizontal, 4)
            content
        }
    }
}

/// The small grey caption over a section.
private struct SectionCaption: View {
    var text: String

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// One quiet line of guidance on a form, such as "Tap a box to change it."
struct FormHint: View {
    var text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }
}

/// The app's glass button with words on it. It fills a form's width (Delete Entry) and hugs its padded
/// label inside a `ContentUnavailableView` (Add Food, Try Again). Destructive buttons get red text.
struct FormButton: View {
    var title: String
    var role: ButtonRole?
    var action: () -> Void

    init(_ title: String, role: ButtonRole? = nil, action: @escaping () -> Void) {
        self.title = title
        self.role = role
        self.action = action
    }

    var body: some View {
        Button(role: role, action: action) {
            Text(title)
                .fontWeight(.medium)
                .multilineTextAlignment(.center)
                // Where nothing stretches the button, this is all that keeps the label off the capsule's edges.
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 50)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .foregroundStyle(role == .destructive ? Color.red : Theme.accent)
        .liquidGlass(in: .capsule, interactive: true)
    }
}

/// Red text for a failed save or load.
struct FormError: View {
    var message: String

    var body: some View {
        Text(message)
            .font(.subheadline)
            .foregroundStyle(.red)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }
}
