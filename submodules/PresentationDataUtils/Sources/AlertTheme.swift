import Foundation
import Display
import AlertUI
import AccountContext
import SwiftSignalKit
import TelegramPresentationData
import AlertComponent
import TelegramCore

public func textAlertController(
    context: AccountContext,
    updatedPresentationData: (initial: PresentationData, signal: Signal<PresentationData, NoError>)? = nil,
    forceTheme: PresentationTheme? = nil,
    title: String?,
    text: String,
    actions: [TextAlertAction],
    actionLayout: TextAlertContentActionLayout = .horizontal,
    allowInputInset: Bool = true,
    parseMarkdown: Bool = false,
    dismissOnOutsideTap: Bool = true,
    linkAction: (([NSAttributedString.Key: Any], Int) -> Void)? = nil
) -> ViewController {
    return textAlertController(sharedContext: context.sharedContext, updatedPresentationData: updatedPresentationData, forceTheme: forceTheme, title: title, text: text, actions: actions, actionLayout: actionLayout, allowInputInset: allowInputInset, parseMarkdown: parseMarkdown, dismissOnOutsideTap: dismissOnOutsideTap, linkAction: linkAction)
}

public func textAlertController(
    sharedContext: SharedAccountContext,
    updatedPresentationData: (initial: PresentationData, signal: Signal<PresentationData, NoError>)? = nil,
    forceTheme: PresentationTheme? = nil,
    title: String?,
    text: String,
    actions: [TextAlertAction],
    actionLayout: TextAlertContentActionLayout = .horizontal,
    allowInputInset: Bool = true,
    parseMarkdown: Bool = false,
    dismissOnOutsideTap: Bool = true,
    linkAction: (([NSAttributedString.Key: Any], Int) -> Void)? = nil
) -> ViewController {
    var presentationData = updatedPresentationData?.initial ?? sharedContext.currentPresentationData.with { $0 }
    if let forceTheme {
        presentationData = presentationData.withUpdated(theme: forceTheme)
    }
    let updatedPresentationDataSignal = (updatedPresentationData?.signal ?? sharedContext.presentationData) |> map {
        presentationData in
        var presentationData = presentationData
        if let forceTheme = forceTheme {
            presentationData = presentationData.withUpdated(theme: forceTheme)
        }
        return presentationData
    }
    
    let mappedActions: [AlertScreen.Action] = actions.map { action in
        let mappedType: AlertScreen.Action.ActionType
        switch action.type {
        case .genericAction:
            mappedType = .generic
        case .defaultAction:
            mappedType = .default
        case .destructiveAction:
            mappedType = .destructive
        case .defaultDestructiveAction:
            mappedType = .defaultDestructive
        }
        return AlertScreen.Action(
            title: action.title,
            type: mappedType,
            action: action.action
        )
    }
    
    let controller = AlertScreen(
        configuration: AlertScreen.Configuration(
            actionAlignment: actionLayout == .vertical ? .vertical : .default,
            dismissOnOutsideTap: dismissOnOutsideTap,
            allowInputInset: allowInputInset
        ),
        title: title,
        text: text,
        textAction: { attributes in
            linkAction?(attributes, 0)
        },
        actions: mappedActions,
        updatedPresentationData: (initial: presentationData, signal: updatedPresentationDataSignal)
    )
    return controller
}

public func richTextAlertController(
    context: AccountContext,
    title: NSAttributedString?,
    text: NSAttributedString,
    actions: [TextAlertAction],
    actionLayout: TextAlertContentActionLayout = .horizontal,
    allowInputInset: Bool = true,
    dismissAutomatically: Bool = true
) -> AlertController {
    return richTextAlertController(alertContext: AlertControllerContext(theme: AlertControllerTheme(presentationData: context.sharedContext.currentPresentationData.with { $0 }), themeSignal: context.sharedContext.presentationData |> map { presentationData in AlertControllerTheme(presentationData: presentationData) }), title: title, text: text, actions: actions, actionLayout: actionLayout, allowInputInset: allowInputInset, dismissAutomatically: dismissAutomatically)
}

public func textWithEntitiesAlertController(
    context: AccountContext,
    title: NSAttributedString?,
    text: NSAttributedString,
    actions: [TextAlertAction],
    actionLayout: TextAlertContentActionLayout = .horizontal,
    allowInputInset: Bool = true,
    dismissAutomatically: Bool = true
) -> AlertController {
    return textWithEntitiesAlertController(
        alertContext: AlertControllerContext(
            theme: AlertControllerTheme(presentationData: context.sharedContext.currentPresentationData.with { $0 }),
            themeSignal: context.sharedContext.presentationData |> map { presentationData in AlertControllerTheme(presentationData: presentationData) }
        ),
        title: title,
        text: text,
        actions: actions,
        actionLayout: actionLayout,
        allowInputInset: allowInputInset,
        dismissAutomatically: dismissAutomatically
    )
}


/// Return true when this action was handled as a preview. Do not call checkout completion with success.
public func auraStarPreview(context: AccountContext, controller: ViewController?, title: String, amount: Int64, gift: StarGift? = nil) -> Bool {
    let account = context.account.peerId.id._internalGetInt64Value()
    guard !AuraStarMode.real(account) else { return false }
    let marked = AuraOptions.markVisuals
    if let gift {
        let balance = AuraStarMode.balance(account)
        let canBuy = amount > 0 && balance >= amount
        let explanation = canBuy
            ? "Останется \(balance - amount) ★. Подарок появится только в твоём профиле на этом устройстве. Получатель его не получит. Звёзды Telegram не спишутся."
            : "Не хватает звёзд. Измени баланс в «Настройки мода → Визуал». Звёзды Telegram не спишутся."
        let caption = marked ? "Баланс Ауры" : "Виртуальный баланс"
        let dialog = AuraDialog(title: title, message: "Цена — \(amount) ★\n\(caption) — \(balance) ★\n\n\(explanation)")
        if canBuy {
            dialog.addAction(AuraDialogAction(title: "Добавить за \(amount) ★", style: .default) { [weak controller] _ in
                guard let controller, context.account.peerId.id._internalGetInt64Value() == account, !AuraStarMode.real(account) else { return }
                let result = AuraGramCloudGifts.purchase(account: context.account, gift: gift, amount: amount)
                let message: String
                switch result {
                case .added: message = "Подарок добавлен в «Мой профиль → Подарки». Осталось \(AuraStarMode.balance(account)) ★."
                case .duplicate: message = "Этот экземпляр уже есть в твоих подарках."
                case .insufficient: message = "Не хватает звёзд."
                case .full: message = "Витрина заполнена. Освободи место в «Визуале»."
                case .unavailable: message = "Не удалось добавить подарок. Баланс не изменился."
                }
                let receipt = AuraDialog(title: "Подарки", message: message)
                receipt.addAction(AuraDialogAction(title: "Понятно", style: .default))
                AuraDialog.show(receipt, from: controller)
            })
        }
        dialog.addAction(AuraDialogAction(title: canBuy ? "Отмена" : "Закрыть", style: .cancel))
        AuraDialog.show(dialog, from: controller)
        return true
    }
    let body = "\(title) · \(amount) ★\n\nЗвёзды не спишутся. Заказ не будет отправлен, доступ к платным материалам не изменится."
    let dialog = AuraDialog(title: marked ? "Примерка в AuraGram" : "Предпросмотр", message: body)
    dialog.addAction(AuraDialogAction(title: "Сохранить в «Визуал»", style: .default) { _ in
        AuraStarMode.remember(account, title: title, amount: amount)
    })
    dialog.addAction(AuraDialogAction(title: "Закрыть", style: .cancel))
    AuraDialog.show(dialog, from: controller)
    return true
}
