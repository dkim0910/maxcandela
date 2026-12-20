import AppKit

/// The first-run callout shown in a popover anchored to the menu-bar ☀️ icon.
/// Its whole job is to tell the user "the app lives up here" — menu-bar apps
/// have no window or Dock icon, so first-timers otherwise can't find them.
final class WelcomeViewController: NSViewController {
    private let onDismiss: () -> Void
    private let icon: NSImage?
    private let clickTogglesBoost: Bool
    private let hasWidgets: Bool

    init(icon: NSImage?, clickTogglesBoost: Bool, hasWidgets: Bool, onDismiss: @escaping () -> Void) {
        self.icon = icon
        self.clickTogglesBoost = clickTogglesBoost
        self.hasWidgets = hasWidgets
        self.onDismiss = onDismiss
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func loadView() {
        // The app logo, rounded like a macOS app tile.
        let logo = NSImageView()
        logo.image = icon
        logo.imageScaling = .scaleProportionallyUpOrDown
        logo.wantsLayer = true
        logo.layer?.cornerRadius = 11
        logo.layer?.masksToBounds = true
        logo.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            logo.widthAnchor.constraint(equalToConstant: 52),
            logo.heightAnchor.constraint(equalToConstant: 52),
        ])

        let title = makeLabel("MaxCandela lives up here", size: 15, weight: .semibold)

        let body = makeLabel(Self.bodyText(clickTogglesBoost: clickTogglesBoost, hasWidgets: hasWidgets),
                             size: 13, weight: .regular)
        body.textColor = .secondaryLabelColor
        body.preferredMaxLayoutWidth = 260

        let button = NSButton(title: "Got it", target: self, action: #selector(dismissWelcome))
        button.bezelStyle = .rounded
        button.keyEquivalent = "\r"

        let stack = NSStackView(views: [logo, title, body, button])
        stack.orientation = .vertical
        stack.alignment = NSLayoutConstraint.Attribute.centerX
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            container.widthAnchor.constraint(equalToConstant: 300),
        ])
        view = container
    }

    /// Unit-tested: the popover must describe the click the app actually has,
    /// and only tools the build actually has — it offered window snapping,
    /// which no App Store build shows, until 2026-12-13. The widgets get
    /// their sentence only in a build that has them (`WidgetHelp`): they are
    /// added from the desktop, so nothing in the menu shows they exist.
    static func bodyText(clickTogglesBoost: Bool, hasWidgets: Bool) -> String {
        let intro = "There’s no window or Dock icon — just this sun in your menu bar.\n\n"
        let search = "Looking for something? Choose Search Tools, the first row under "
            + "Tools, and type its name."
            + (hasWidgets ? "\n\n" + WidgetHelp.welcomeLine : "")
        if clickTogglesBoost {
            return intro
                + "Click it to unlock your display’s full brightness, and click "
                + "again to go back.\n\n"
                + "Double-click (or right-click) for everything else: Extra Dim, "
                + "Warmth, Keep Awake, the timer, clipboard tools and more.\n\n"
                + search
        }
        return intro
            + "Click it for your tools: Keep Awake, a timer, Focus sessions, "
            + "clipboard tools, a scratchpad, a color picker, world clocks and "
            + "more, plus the brightness boost, Extra Dim and Warmth for your "
            + "display.\n\n" + search + "\n\n"
            + "The brightness boost, Warmth and the Pro tools — screenshots with "
            + "markup, copying text off the screen, a clipboard manager, "
            + "per-app volume and more — are free to try for 14 days. Extra Dim "
            + "and the everyday tools are free to keep."
    }

    private func makeLabel(_ text: String, size: CGFloat, weight: NSFont.Weight) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: size, weight: weight)
        label.alignment = .center
        label.lineBreakMode = .byWordWrapping
        label.maximumNumberOfLines = 0
        return label
    }

    @objc private func dismissWelcome() {
        onDismiss()
    }
}
