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
    if let gift {
        let balance = AuraStarMode.balance(account)
        let canBuy = amount > 0 && balance >= amount
        let explanation = canBuy
            ? "Останется \(balance - amount) ★ Ауры. Подарок появится в твоём профиле на этом устройстве. Получатель его не получит. Звёзды Telegram не спишутся."
            : "Недостаточно звёзд Ауры. Измени баланс в «Настройки мода → Визуал». Звёзды Telegram не спишутся."
        var actions = [TextAlertAction(type: .genericAction, title: "Отмена", action: {})]
        if canBuy {
            actions.append(TextAlertAction(type: .defaultAction, title: "Добавить за \(amount) ★ Ауры", action: { [weak controller] in
                guard let controller, context.account.peerId.id._internalGetInt64Value() == account else { return }
                let result = AuraGramCloudGifts.purchase(account: context.account, gift: gift, amount: amount)
                let message: String
                switch result {
                case .added: message = "Подарок добавлен в «Мой профиль → Подарки». Остаток Ауры — \(AuraStarMode.balance(account)) ★."
                case .duplicate: message = "Этот экземпляр уже есть в твоих подарках."
                case .insufficient: message = "Не хватает звёзд Ауры."
                case .full: message = "Витрина заполнена. Освободи место в «Визуале»."
                case .unavailable: message = "Не удалось добавить подарок. Баланс не изменился."
                }
                controller.present(textAlertController(context: context, title: "AuraGram", text: message, actions: [
                    TextAlertAction(type: .defaultAction, title: "Понятно", action: {})
                ]), in: .window(.root))
            }))
        }
        controller?.present(textAlertController(context: context, title: title, text: "Цена — \(amount) ★. Баланс Ауры — \(balance) ★.\n\n\(explanation)", actions: actions, actionLayout: .vertical), in: .window(.root))
        return true
    }
    let body = "\(title) · \(amount) ★\n\nЗвёзды не спишутся. Заказ не будет отправлен, доступ к платным материалам не изменится."
    let dialog = textAlertController(context: context, title: "Примерка в AuraGram", text: body, actions: [
        TextAlertAction(type: .genericAction, title: "Закрыть", action: {}),
        TextAlertAction(type: .defaultAction, title: "Сохранить в «Визуал»", action: {
            AuraStarMode.remember(account, title: title, amount: amount)
        })
    ], actionLayout: .vertical)
    controller?.present(dialog, in: .window(.root))
    return true
}
