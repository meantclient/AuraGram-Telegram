import Foundation
import UIKit
import TelegramPresentationData
import TelegramUIPreferences

public final class ChatListPresentationData {
    public let theme: PresentationTheme
    public let fontSize: PresentationFontSize
    public let strings: PresentationStrings
    public let dateTimeFormat: PresentationDateTimeFormat
    public let nameSortOrder: PresentationPersonNameOrder
    public let nameDisplayOrder: PresentationPersonNameOrder
    public let disableAnimations: Bool
    
    public init(theme: PresentationTheme, fontSize: PresentationFontSize, strings: PresentationStrings, dateTimeFormat: PresentationDateTimeFormat, nameSortOrder: PresentationPersonNameOrder, nameDisplayOrder: PresentationPersonNameOrder, disableAnimations: Bool) {
        self.theme = theme
        self.fontSize = fontSize
        self.strings = strings
        self.dateTimeFormat = dateTimeFormat
        self.nameSortOrder = nameSortOrder
        self.nameDisplayOrder = nameDisplayOrder
        self.disableAnimations = disableAnimations
    }
}

// Changing one of these values invalidates the row layouts, even when the Telegram theme stays the same.
public final class AuraChatListRefresh {
    private struct Options: Equatable {
        let style = AuraGramAppearance.style
        let font = AuraGramAppearance.fontChoice
        let accent = AuraGramAppearance.accentHex
        let groups = AuraGramAppearance.chatCardsEnabled
        let glow = AuraGramAppearance.modBool("unreadGlow")
        let glowColor = AuraOptions.choice("glowColor")
        let cardShape = AuraOptions.choice("cardShape")
        let cardTone = AuraOptions.choice("cardTone")
        let clock = AuraOptions.choice("dateStyle")
        let locks = UserDefaults.standard.string(forKey: "auragram.lockRevision")
    }

    private var current = Options()
    private var observer: NSObjectProtocol?

    public init(refresh: @escaping () -> Void) {
        self.observer = NotificationCenter.default.addObserver(forName: AuraGramAppearance.changed, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            let options = Options()
            guard self.current != options else { return }
            self.current = options
            refresh()
        }
    }

    deinit {
        if let observer = self.observer { NotificationCenter.default.removeObserver(observer) }
    }
}

public extension ChatListPresentationData {
    func refreshingAuraRows() -> ChatListPresentationData {
        ChatListPresentationData(theme: self.theme, fontSize: self.fontSize, strings: self.strings,
            dateTimeFormat: self.dateTimeFormat, nameSortOrder: self.nameSortOrder,
            nameDisplayOrder: self.nameDisplayOrder, disableAnimations: self.disableAnimations)
    }
}
