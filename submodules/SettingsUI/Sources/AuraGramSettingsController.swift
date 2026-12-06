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

private enum AuraGramDestination: Int32 {
    case appearance
    case storage
    case language
}

private struct AuraGramSettingsEntry: ItemListNodeEntry {
    let theme: PresentationTheme
    let stableId: Int32
    let title: String
    let subtitle: String
    let destination: AuraGramDestination?

    var section: ItemListSectionId {
        return self.destination == nil ? 0 : 1
    }

    static func == (lhs: AuraGramSettingsEntry, rhs: AuraGramSettingsEntry) -> Bool {
        return lhs.theme === rhs.theme && lhs.stableId == rhs.stableId && lhs.title == rhs.title && lhs.subtitle == rhs.subtitle && lhs.destination == rhs.destination
    }

    static func < (lhs: AuraGramSettingsEntry, rhs: AuraGramSettingsEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        guard let destination = self.destination else {
            return ItemListTextItem(presentationData: presentationData, text: .plain(self.subtitle), sectionId: self.section)
        }
        let open = arguments as! (AuraGramDestination) -> Void
        let icon: UIImage?
        switch destination {
        case .appearance:
            icon = PresentationResourcesSettings.appearance
        case .storage:
            icon = PresentationResourcesSettings.dataAndStorage
        case .language:
            icon = PresentationResourcesSettings.language
        }
        return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: icon, title: self.title, label: self.subtitle, labelStyle: .multilineDetailText, sectionId: self.section, style: .blocks, action: {
            open(destination)
        })
    }
}

/// Native entry point for AuraGram settings; destinations use the client's existing settings controllers.
public func auraGramSettingsController(context: AccountContext) -> ViewController {
    var push: ((ViewController) -> Void)?
    let open: (AuraGramDestination) -> Void = { destination in
        switch destination {
        case .appearance:
            push?(themeSettingsController(context: context))
        case .storage:
            push?(dataAndStorageController(context: context))
        case .language:
            push?(LocalizationListController(context: context))
        }
    }
    let signal = context.sharedContext.presentationData
    |> deliverOnMainQueue
    |> map { presentationData -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let russian = presentationData.strings.primaryComponent.languageCode.hasPrefix("ru")
        let entries = [
            AuraGramSettingsEntry(theme: presentationData.theme, stableId: 0, title: "AuraGram", subtitle: russian ? "AuraGram · неофициальный клиент" : "AuraGram · unofficial client", destination: nil),
            AuraGramSettingsEntry(theme: presentationData.theme, stableId: 1, title: presentationData.strings.Settings_Appearance, subtitle: russian ? "Тема, фон чатов и размер текста" : "Theme, chat background and text size", destination: .appearance),
            AuraGramSettingsEntry(theme: presentationData.theme, stableId: 2, title: presentationData.strings.Settings_ChatSettings, subtitle: russian ? "Память, кэш и загрузка медиа" : "Storage, cache and media downloads", destination: .storage),
            AuraGramSettingsEntry(theme: presentationData.theme, stableId: 3, title: presentationData.strings.Settings_AppLanguage, subtitle: presentationData.strings.primaryComponent.localizedName, destination: .language)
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
