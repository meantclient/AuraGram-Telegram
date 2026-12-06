// AuraGram additions/modifications: 2026-12-06; copyright their respective contributors.
// SPDX-License-Identifier: GPL-3.0-only
// Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
// Upstream/third-party code retains its original terms; see LICENSING.md and NOTICE.

import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramPresentationData
import ItemListUI
import PresentationDataUtils
import AccountContext
import TelegramUIPreferences
import TelegramCore

private let auraGramIcon: UIImage? = {
    guard let image = UIImage(named: "AuraGramLogo.jpg") else { return nil }
    return UIGraphicsImageRenderer(size: CGSize(width: 48, height: 48)).image { _ in
        UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: 48, height: 48), cornerRadius: 12).addClip()
        image.draw(in: CGRect(x: 0, y: 0, width: 48, height: 48))
    }
}()

public func auraGramSettingsIcon() -> UIImage? { return auraGramIcon }

private enum AuraGramDestination: Int32 {
    case appearance
    case storage
    case language
    case liquidGlass
    case material3
    case nothing

    var auraStyle: AuraGramAppearanceStyle? {
        switch self {
        case .liquidGlass: return .liquidGlass
        case .material3: return .material3
        case .nothing: return .nothing
        default: return nil
        }
    }
}

private struct AuraGramSettingsEntry: ItemListNodeEntry {
    let theme: PresentationTheme
    let stableId: Int32
    let title: String
    let subtitle: String
    let destination: AuraGramDestination?
    var checked: Bool = false

    var section: ItemListSectionId {
        return self.destination == nil ? 0 : (self.destination?.auraStyle != nil ? 1 : 2)
    }

    static func == (lhs: AuraGramSettingsEntry, rhs: AuraGramSettingsEntry) -> Bool {
        return lhs.theme === rhs.theme && lhs.stableId == rhs.stableId && lhs.title == rhs.title && lhs.subtitle == rhs.subtitle && lhs.destination == rhs.destination && lhs.checked == rhs.checked
    }

    static func < (lhs: AuraGramSettingsEntry, rhs: AuraGramSettingsEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        guard let destination = self.destination else {
            return ItemListTextItem(presentationData: presentationData, text: .plain(self.subtitle), sectionId: self.section)
        }
        let open = arguments as! (AuraGramDestination) -> Void
        if destination.auraStyle != nil {
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: AuraGramAppearance.style == .liquidGlass ? .glass : .legacy, title: self.title, style: .left, checked: self.checked, zeroSeparatorInsets: false, sectionId: self.section, action: { open(destination) })
        }
        let icon: UIImage?
        switch destination {
        case .appearance:
            icon = PresentationResourcesSettings.appearance
        case .storage:
            icon = PresentationResourcesSettings.dataAndStorage
        case .language:
            icon = PresentationResourcesSettings.language
        case .liquidGlass, .material3, .nothing:
            icon = nil
        }
        return ItemListDisclosureItem(presentationData: presentationData, systemStyle: AuraGramAppearance.style == .liquidGlass ? .glass : .legacy, icon: icon, title: self.title, label: self.subtitle, labelStyle: .multilineDetailText, sectionId: self.section, style: .blocks, action: {
            open(destination)
        })
    }
}

/// Native entry point for AuraGram settings; destinations use the client's existing settings controllers.
public func auraGramSettingsController(context: AccountContext) -> ViewController {
    var push: ((ViewController) -> Void)?
    let open: (AuraGramDestination) -> Void = { destination in
        if let style = destination.auraStyle {
            let _ = (updatePresentationThemeSettingsInteractively(accountManager: context.sharedContext.accountManager, { current in
                var updated = current
                let reference: PresentationThemeReference = style == .nothing ? .builtin(.night) : .builtin(.nightAccent)
                let accent: UInt32 = style == .material3 ? 0xb49eff : (style == .nothing ? 0xe42a34 : 0x5987ff)
                let background: UInt32 = style == .material3 ? 0x15121b : (style == .nothing ? 0x000000 : 0x101827)
                let bubbles: [UInt32] = style == .material3 ? [0x564578, 0x69528d] : (style == .nothing ? [0x242424] : [0x315fc2, 0x5577e8])
                updated.currentModeTheme = reference
                updated.currentModeAutomaticThemeSwitchSetting = AutomaticThemeSwitchSetting(force: false, trigger: .explicitNone, theme: reference)
                updated.themeSpecificAccentColors[reference.index] = PresentationThemeAccentColor(index: -1, baseColor: .custom, accentColor: accent, bubbleColors: bubbles, wallpaper: .color(background))
                updated.themeSpecificChatWallpapers[reference.index] = .color(background)
                return updated
            }) |> deliverOnMainQueue).start(completed: {
                AuraGramAppearance.style = style
            })
            return
        }
        switch destination {
        case .appearance:
            push?(themeSettingsController(context: context))
        case .storage:
            push?(dataAndStorageController(context: context))
        case .language:
            push?(LocalizationListController(context: context))
        case .liquidGlass, .material3, .nothing:
            break
        }
    }
    let styleSignal: Signal<AuraGramAppearanceStyle, NoError> = Signal { subscriber in
        subscriber.putNext(AuraGramAppearance.style)
        let token = NotificationCenter.default.addObserver(forName: AuraGramAppearance.changed, object: nil, queue: .main) { _ in
            subscriber.putNext(AuraGramAppearance.style)
        }
        return ActionDisposable { NotificationCenter.default.removeObserver(token) }
    }
    let signal = combineLatest(context.sharedContext.presentationData, styleSignal)
    |> deliverOnMainQueue
    |> map { presentationData, style -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let russian = presentationData.strings.primaryComponent.languageCode.hasPrefix("ru")
        let entries = [
            AuraGramSettingsEntry(theme: presentationData.theme, stableId: 0, title: "AuraGram", subtitle: russian ? "AuraGram · неофициальный клиент\n\nВыбор пресета меняет общую тему и основной фон чатов. Автосмена темы отключается." : "AuraGram · unofficial client\n\nChoosing a preset changes the app theme and default chat background, and turns off automatic theme switching.", destination: nil),
            AuraGramSettingsEntry(theme: presentationData.theme, stableId: 1, title: "Liquid Glass", subtitle: "", destination: .liquidGlass, checked: style == .liquidGlass),
            AuraGramSettingsEntry(theme: presentationData.theme, stableId: 2, title: "Material 3", subtitle: "", destination: .material3, checked: style == .material3),
            AuraGramSettingsEntry(theme: presentationData.theme, stableId: 3, title: "Nothing", subtitle: "", destination: .nothing, checked: style == .nothing),
            AuraGramSettingsEntry(theme: presentationData.theme, stableId: 4, title: presentationData.strings.Settings_Appearance, subtitle: russian ? "Тема, фон чатов и размер текста" : "Theme, chat background and text size", destination: .appearance),
            AuraGramSettingsEntry(theme: presentationData.theme, stableId: 5, title: presentationData.strings.Settings_ChatSettings, subtitle: russian ? "Память, кэш и загрузка медиа" : "Storage, cache and media downloads", destination: .storage),
            AuraGramSettingsEntry(theme: presentationData.theme, stableId: 6, title: presentationData.strings.Settings_AppLanguage, subtitle: presentationData.strings.primaryComponent.localizedName, destination: .language)
        ]
        let state = ItemListControllerState(presentationData: ItemListPresentationData(presentationData), title: .text(russian ? "Настройки мода" : "Mod Settings"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        let list = ItemListNodeState(presentationData: ItemListPresentationData(presentationData), entries: entries, style: .blocks, animateChanges: false)
        return (state, (list, open))
    }
    let controller = ItemListController(context: context, state: signal)
    push = { [weak controller] destination in
        (controller?.navigationController as? NavigationController)?.pushViewController(destination)
    }
    return controller
}
