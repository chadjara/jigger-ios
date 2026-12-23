import SwiftUI

// Shared building blocks. Screens compose these; none of them restyle controls on their own.

// MARK: - Layout

/// Side by side normally; stacked at the accessibility text sizes, where a row would run out of room.
struct AdaptiveRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var alignment: VerticalAlignment = .center
    var spacing: CGFloat = 12
    @ViewBuilder var content: () -> Content

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content() }
    }
}

/// Pushes the two sides of an `AdaptiveRow` apart, and disappears when the row stacks.
struct RowSpacer: View {
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
    }
}

/// A one-point rule between rows of a card.
struct Hairline: View {
    var body: some View {
        Rectangle().fill(Theme.line).frame(height: Theme.hairline).accessibilityHidden(true)
    }
}

/// A section's title, with its controls on the right.
struct SectionHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        AdaptiveRow {
            Text(title)
                .font(Theme.section)
                .foregroundStyle(Theme.text)
                .accessibilityAddTraits(.isHeader)
            RowSpacer()
            trailing()
        }
        .frame(maxWidth: .infinity, minHeight: Theme.tapTarget, alignment: .leading)
    }
}

extension SectionHeader where Trailing == EmptyView {
    init(title: String) { self.init(title: title) { EmptyView() } }
}

extension View {
    /// The one card style: a soft surface, no frame.
    func card(padding: CGFloat = Theme.cardPadding) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }

    /// Binds keyboard focus when a focus state is supplied.
    @ViewBuilder
    func focusIf<Value: Hashable>(_ focus: FocusState<Value?>.Binding?, _ value: Value?) -> some View {
        if let focus, let value { self.focused(focus, equals: value) } else { self }
    }
}

// MARK: - Inputs

/// The app's number field. The entry is exactly as wide as its number, so the currency sign or unit always
/// sits right beside it. In a card it's a rounded well; in a form (`plain`) it sits on the row like Apple's own.
struct NumberField<Focus: Hashable>: View {
    @Binding var text: String
    var placeholder = "0"
    var prefix: String?
    var suffix: String?
    var keyboard: UIKeyboardType = .decimalPad
    var invalid = false
    var plain = false
    /// Fills the width it's given instead of hugging the number.
    var expands = false
    var identifier: String
    /// What VoiceOver calls the field.
    var spokenLabel: String
    var focus: FocusState<Focus?>.Binding?
    var focusValue: Focus?

    @FocusState private var active: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            if let prefix { Text(prefix).foregroundStyle(Theme.muted) }
            entry
            if let suffix { Text(suffix).foregroundStyle(Theme.muted) }
        }
        .font(Theme.body)
        .padding(.horizontal, plain ? 0 : 12)
        .padding(.trailing, plain && suffix == nil ? -3 : 0)   // the entry's own inset, so the number meets the margin
        .frame(minWidth: plain ? 96 : 80, maxWidth: expands ? .infinity : nil, minHeight: plain ? 32 : Theme.tapTarget,
               alignment: plain ? .trailing : .center)
        .background { if !plain { well } }
        .contentShape(Rectangle())
        .onTapGesture { active = true }
    }

    /// The hidden text gives the field its width.
    private var entry: some View {
        Text(text.isEmpty ? placeholder : text)
            .lineLimit(1)
            .padding(.horizontal, 3)
            .frame(minWidth: 24)
            .hidden()
            .overlay {
                TextField(placeholder, text: $text)
                    .multilineTextAlignment(.center)
                    .keyboardType(keyboard)
                    .submitLabel(.done)
                    .autocorrectionDisabled()
                    .foregroundStyle(Theme.text)
                    .focused($active)
                    .focusIf(focus, focusValue)
                    .accessibilityLabel(spokenLabel)
                    .accessibilityIdentifier(identifier)
            }
    }

    private var well: some View {
        RoundedRectangle(cornerRadius: Theme.controlCorner, style: .continuous)
            .fill(Theme.well)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.controlCorner, style: .continuous)
                    .strokeBorder(invalid ? Theme.danger : (active ? Theme.text.opacity(0.5) : .clear), lineWidth: 1.5)
            }
    }
}

/// A choice in a form: a menu normally. At the accessibility text sizes a menu cuts its value short, so the
/// choices open on their own page, where they can wrap.
private struct FormPickerStyle: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        if typeSize.isAccessibilitySize {
            content.pickerStyle(.navigationLink)
        } else {
            content.pickerStyle(.menu).tint(Theme.muted)
        }
    }
}

extension View {
    func formPickerStyle() -> some View { modifier(FormPickerStyle()) }
}

/// A form section's title, in the app's warm grey rather than the system's cool one.
struct FormHeader: View {
    let title: String
    init(_ title: String) { self.title = title }

    var body: some View { Text(title).foregroundStyle(Theme.muted) }
}

/// The explanation under a form section.
struct FormNote: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View { Text(text).font(Theme.detail).foregroundStyle(Theme.muted) }
}

// MARK: - Messages and keyboard

/// A message under an input: an error (red) when the entry can't be used, a warning (amber) when it's
/// valid but unusual. VoiceOver reads it with the field.
struct FieldMessage: View {
    enum Kind { case error, warning }
    let text: String?
    var kind: Kind = .error
    var identifier: String?

    var body: some View {
        if let text {
            Label {
                Text(text).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: kind == .error ? "exclamationmark.circle.fill" : "exclamationmark.triangle.fill")
            }
            .font(Theme.detail)
            .foregroundStyle(kind == .error ? Theme.danger : Theme.warn)
            .accessibilityLabel((kind == .error ? "Error: " : "Check: ") + text)
            .accessibilityIdentifier(identifier ?? "")
        }
    }
}

/// Closes the on-screen keyboard from anywhere.
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

extension View {
    /// Every screen and sheet gets the same ways to put the keyboard away: a Done button above it,
    /// dragging the content, and tapping empty space.
    func keyboardDoneBar() -> some View {
        self
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button { hideKeyboard() } label: { Text("Done").fontWeight(.semibold) }
                        .accessibilityIdentifier("keyboardDone")
                }
            }
    }

    /// Tapping blank space behind the content closes the keyboard (controls on top still get their taps).
    func tapBackgroundToDismissKeyboard() -> some View {
        background(Color.clear.contentShape(Rectangle()).onTapGesture { hideKeyboard() })
    }
}

// MARK: - Sheets

extension View {
    /// Gives a sheet a full page on iPad, whose standard sheet is too short for a long form.
    @ViewBuilder
    func pageSheet(_ on: Bool = true) -> some View {
        if #available(iOS 18.0, *), on, UIDevice.current.userInterfaceIdiom == .pad {
            presentationSizing(.page)
        } else {
            self
        }
    }
}

/// One action in a sheet's bottom bar.
struct SheetAction: Identifiable {
    let id: String
    let title: String
    var prominent = true
    var enabled = true
    let action: () -> Void
}

extension View {
    /// On regular-width screens (iPad, iPhone Duo) a sheet has its main actions as full-width buttons along
    /// the bottom. There, iOS can present the sheet without drawing its navigation-bar buttons, and a sheet
    /// must never be left without a visible way to finish. iPhone uses the navigation-bar buttons instead.
    @ViewBuilder
    func sheetActionBar(_ show: Bool, _ actions: [SheetAction]) -> some View {
        if show { modifier(SheetActionBar(actions: actions)) } else { self }
    }
}

private struct SheetActionBar: ViewModifier {
    let actions: [SheetAction]
    /// iPhone Duo keeps a rail for its status area on the right, and a form's cards run right up to it.
    @State private var besideRail = false

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 12) {
                ForEach(actions) { a in
                    Button(action: a.action) { Text(a.title) }
                        .buttonStyle(JButtonStyle(prominent: a.prominent, expands: true))
                        .disabled(!a.enabled)
                        .accessibilityIdentifier(a.id)
                }
            }
            .padding(.leading, Theme.gutter)
            .padding(.trailing, besideRail ? 0 : Theme.gutter)
            .padding(.vertical, 12)
            .background(Theme.bg)
            .onGeometryChange(for: Bool.self) { $0.safeAreaInsets.trailing > 40 } action: { besideRail = $0 }
        }
    }
}

// MARK: - Buttons

/// A quick choice of pour or batch size. The selected one is filled in.
struct Chip: View {
    let title: String
    var selected = false
    /// Shares the row's width equally with its neighbours.
    var expands = false
    var identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.futura(16, selected ? .bold : .medium, relativeTo: .subheadline))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 12)
                .frame(minWidth: 48, maxWidth: expands ? .infinity : nil, minHeight: Theme.tapTarget)
                .foregroundStyle(selected ? Theme.surface : Theme.text)
                .background(selected ? Theme.text : Theme.well,
                            in: RoundedRectangle(cornerRadius: Theme.controlCorner, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressedStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// Dims slightly while pressed.
struct PressedStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Solid brass for a screen's one main action; a quiet fill for everything else.
struct JButtonStyle: ButtonStyle {
    var prominent = false
    var compact = false
    var expands = false
    /// Sits on a card rather than the background.
    var onCard = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? Theme.buttonSmall : Theme.button)
            .multilineTextAlignment(.center)
            .padding(.horizontal, compact ? 16 : 20)
            .padding(.vertical, 8)
            .frame(maxWidth: expands ? .infinity : nil, minHeight: compact ? Theme.tapTarget : 52)
            .foregroundStyle(prominent ? Theme.onBrass : Theme.text)
            .background(prominent ? Theme.brass : (onCard ? Theme.well : Theme.raised),
                        in: RoundedRectangle(cornerRadius: compact ? Theme.controlCorner : Theme.buttonCorner, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
            .contentShape(Rectangle())
    }
}

// MARK: - Figures

/// A price that rolls to its new value (unless Reduce Motion is on).
struct PriceText: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: String
    var font: Font
    var color: Color = Theme.text
    var identifier: String

    var body: some View {
        Text(value)
            .font(font)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .contentTransition(reduceMotion ? .identity : .numericText())
            .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: value)
            .accessibilityIdentifier(identifier)
    }
}

/// Pulls a big figure left by the blank space built into its first character, so the ink lines up with the
/// label above it.
private struct FlushFigure: ViewModifier {
    @ScaledMetric private var inset: CGFloat

    init(size: CGFloat, relativeTo style: Font.TextStyle) {
        _inset = ScaledMetric(wrappedValue: size * 0.07, relativeTo: style)
    }

    func body(content: Content) -> some View { content.padding(.leading, -inset) }
}

extension View {
    /// `size` is the figure's own type size.
    func flushFigure(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> some View {
        modifier(FlushFigure(size: size, relativeTo: style))
    }
}

/// A label and its value on one line.
struct KeyValueRow: View {
    let label: String
    let value: String
    var tone: DisplayTone = .plain
    var identifier: String

    var body: some View {
        AdaptiveRow(alignment: .firstTextBaseline) {
            Text(label).font(Theme.label).foregroundStyle(Theme.muted)
            RowSpacer()
            PriceText(value: value, font: Theme.figure(20, relativeTo: .title3), color: tone.color, identifier: identifier)
        }
    }
}

enum DisplayTone {
    case plain, good, bad

    var color: Color {
        switch self {
        case .plain: return Theme.text
        case .good: return Theme.good
        case .bad: return Theme.danger
        }
    }
}

/// What an empty list says instead: what belongs here, why it's useful, and how to start.
struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(.largeTitle))
                .foregroundStyle(Theme.faint)
                .padding(.bottom, 4)
                .accessibilityHidden(true)
            Text(title).font(Theme.section).foregroundStyle(Theme.text)
            Text(message).font(Theme.label).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(actionTitle, action: action).buttonStyle(.jPrimary).padding(.top, 12)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 360)
        .padding(.vertical, 48)
        .frame(maxWidth: .infinity)
    }
}

extension ButtonStyle where Self == JButtonStyle {
    static var jPrimary: JButtonStyle { JButtonStyle(prominent: true) }
}

/// A small notice that slides up above the bottom bar, sized to its words. Tap or swipe it down to dismiss;
/// Undo when the action can be reversed.
struct ToastView: View {
    let message: String
    let canUndo: Bool
    let undo: () -> Void
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Text(message)
                .font(Theme.label)
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            if canUndo {
                Button(action: undo) {
                    Text("Undo")
                        .font(Theme.buttonSmall)
                        .foregroundStyle(Theme.brass)
                        .frame(minHeight: Theme.tapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Undo")
                .accessibilityIdentifier("toastUndo")
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, canUndo ? 4 : 14)
        .background(Theme.raised, in: RoundedRectangle(cornerRadius: Theme.buttonCorner, style: .continuous))
        .shadow(color: .black.opacity(0.3), radius: 16, y: 6)
        .frame(maxWidth: 400)
        .contentShape(Rectangle())
        .onTapGesture(perform: dismiss)
        .gesture(DragGesture(minimumDistance: 8).onEnded { if $0.translation.height > 10 { dismiss() } })
        .padding(.horizontal, Theme.gutter)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("toast")
    }
}
