# Проверка подарков AuraGram

До записи ожидается одна кнопка подключения в настройках мода. При открытии лист поднимается снизу с системной анимацией UIKit примерно за 0,3–0,6 с. Заголовок, значок и кнопка движутся вместе. На закрытии движение обратное. Не должно быть двойных надписей, растяжения, обрезания или скачков.

В первом состоянии видны кнопка подключения и описание данных. После смены тестовой роли без анимации должны появиться три поля выдачи и отдельное поле отзыва. Длинное содержимое доступно прокруткой. Запись settings.mp4 проверяет только интерфейс настроек. Отдельно нужны два подключённых аккаунта для проверки выдачи, карточки и скрытия в профиле. У настоящего подарка должны сохраниться прежние действия, у визуального должна быть метка AuraGram.

Первая запись 49183336506 в диапазоне 6,0–10,5 с показала пустую подпись при смене роли на кадрах 74–78. При повторной проверке ожидается мгновенная смена подписи с «Подключить» на «Отключить» без пустой кнопки. Затем тест переключается в светлый режим и прокручивает страницу вниз. Пояснение о данных должно быть доступно полностью.

В записи 49184494056 кадры 88–91 (5,612–5,875 с) показали краткий возврат предыдущего состояния при синхронном снимке, а с кадра 142 (7,513 с) при закрытии виден пустой лист. Повторить без снимков в момент смены роли и с фиксированной областью прокрутки. Проверить, что поля движутся вниз вместе с заголовком и остаются видны вплоть до выхода за край экрана.

В новой версии на первом экране ожидается одна компактная строка «Профиль Telegram». Карточка пользователя, дублирующее имя и рынок отсутствуют. После подключения появляются действия публикации и удаления оформления. При прокрутке они не перекрывают поля выдачи и отзыва.

## Проверка ff3da3c6

Запись GitHub Actions 49210819525, диапазон 29,7–41 с с индексами от первого кадра диапазона. На кадрах 16–70 (31,120–31,692 с) видна одна строка профиля без паспорта и рынка. На кадрах 71–82 (31,817–32,363 с) лист открывается снизу, заголовок и кнопки движутся вместе. На кадре 127 (33,113 с) появилась форма создателя с действиями публикации. На кадрах 134–199 (33,762–34,793 с) в светлом режиме видны поля отзыва и пояснение внизу. На кадрах 200–213 (34,952–35,307 с) лист уходит вниз вместе с полями. На кадрах 243–261 список бейджей без дублирующей карточки. На части видео системное уведомление перекрывает заголовок, на отдельном снимке hub-top.png его видно полностью.

Симулятор проверяет UI настроек на тестовой роли. Запись не включает авторизацию через Telegram, обычный экран пользователя и обмен между двумя телефонами.

## Проверка разделов и выдачи

До записи ожидается отдельная группа профиля сверху, ниже инструменты создателя и настройки общения. В списке нет повторяющихся плиток. Лист поднимается и опускается за 0,3–0,6 с, без пустых кадров. До подключения видна информация о входе. После смены тестовой роли открывается «Выдать» с тремя полями и двумя быстрыми действиями. На «Выдано» в светлой теме отображаются две тестовые записи с отдельными кнопками заполнения и отзыва. Кнопки не должны перекрывать текст. Лист не должен терять содержимое при закрытии.

## Проверка 6bf55702

На записи 49218964995 в диапазоне 4,4–12,7 с проверено 246 кадров. На кадрах 24–52 (5,265–6,133 с) видны группы профиля, создателей и общения без повторяющихся плиток. Лист открывается на кадрах 53–64 (6,225–6,660 с). До подключения доступны описание и вход. На кадрах 101–134 (7,520–8,102 с) видна форма из трёх полей с кнопками «Себе» и «Вставить». На кадрах 135–201 (8,183–9,318 с) показаны две тестовые выдачи и кнопки отзыва. Лист закрывается вместе с содержимым на кадрах 202–224 (9,352–9,728 с). На кадрах 235–237 видны настройки внешнего вида и ссылки проекта. Перекрытия полей и подписей в этой записи не обнаружены. Настоящие выдачи на телефоне не проверялись.

## Проверка связи и MAX

До записи ожидается отдельная группа «Связь» под инструментами создателя. На первом экране подбора прокси нет соединений и результатов до нажатия кнопки. Имя «Иван» должно быть справа от значка MAX в списке сохранённых чатов. Системные листы появляются снизу и уходят вниз за 0,3–0,6 с, без пустых кадров. Сценарий использует тестовую ссылку и не открывает реальные аккаунты или прокси.

## Проверка 961ba608

На записи 49221080395 проверены 162 кадра из диапазона 9–16 с. На кадрах 12–27 (9,765–9,838 с) видна группа «Связь». Лист «Telegram без VPN» поднимается на кадрах 28–36 (10,053–10,730 с), на кадрах 37–60 видна кнопка подбора без результатов до нажатия. Закрытие занимает кадры 61–66 (11,332–11,722 с). Лист MAX появляется на кадрах 83–91 (12,008–12,498 с), на кадрах 92–126 значок слева от имени «Иван», обе кнопки доступны. Лист уходит на кадрах 127–132 (13,138–13,510 с). Перекрытий нет. Участки записи с редкими кадрами не позволяют точно замерить длительность анимации.

Симулятор показывает экран управления ссылками с тестовой записью. Общий список диалогов на реальном аккаунте, вход в MAX и соединения с прокси в эту проверку не входят.

## Конструктор подарка

До записи ожидается карточка с тестовым медвежонком, номером 77 и тремя названиями. Через 0,7 с после открытия формы тест меняет модель, фон и номер. На второй карточке должны появиться корона, бирюзовый фон и номер 321. Узор со звёздами остаётся на месте. Проверяем, что вкладки и ряд миниатюр доступны, данные получателя видны при вертикальной прокрутке. Тестовые символы используются только в автономном симуляторе. Версия для устройства берёт изображения из Telegram.

## Проверка a9161a41

На записи 49225141588 из диапазона 2–10 с лист появляется на кадрах 36–42 (5,508–5,945 с). На кадрах 76–123 (7,007–7,700 с) видны медвежонок, номер 77, название модели, фона, узора и горизонтальный ряд миниатюр. С кадра 124 (7,733 с) видны корона, бирюзовый фон, прежние звёзды и номер 321. После скрытия поиска поле номера и кнопка подтверждения смещаются вверх вместе. На кадре 159 (8,410 с) открылась светлая история выдач. Наложений полей на просмотренных кадрах не видно. Для теста использованы системные значки, без аккаунта и загрузки анимаций Telegram.

## Проверка 0.9

Под поиском ожидается одна тёмная карточка с оформлением, палитрой и кнопкой настроек. У выбранного Material 3 галочка и заливка. Под ней профиль, облако и панель создателя без второго блока выбора темы. В оформлении видны три плитки и переключатель положения профиля при прокрутке. В значках видно имя и две основные кнопки. В подключениях автоподбор изначально выключен. На истории выдач и связи переходы должны сохранять содержимое листа до его исчезновения за 0,3–0,6 с. На экране защиты видны три отдельных переключателя. Системные параметры и реальные подключения не меняются.

## Карточки чатов

В автономном примере на экране чатов у двух верхних строк ожидается более светлая заливка, у остальных графитовая. Время в капсуле справа, имя и строка сообщения слева от неё, круглый аватар у левого края. На кадрах в районе 9–10 секунд проверить Material 3, при прокрутке в конце проверить проход карточек под таббаром. Пример использует общие размеры и палитру AuraRowStyle. Проверка настоящих данных, папок, активации чата и скрытия превью остаётся на устройстве.

## Записи перед следующей правкой

- eea016f8 · GitHub Actions 49257119791, Intel, тестовый список. Проверки геометрии реального таббара прошли для 36 комбинаций. На листе 3,45–4,42 с подпись «Контакты» занимает место у значка, шестерёнка остаётся справа в отдельном круге. На кадре 9,730 с видны светлые закреплённые строки, графитовые остальные и капсулы времени. В диапазоне 17,983–18,320 с строки идут под панелью. Отмеченные интервалы между кадрами не позволяют оценить плавность на физическом устройстве. Имена, аватары и количество непрочитанных тестовые. Папок в первом макете нет.
- 2e2e4e7b · GitHub Actions 49258225625, Intel, отдельный экран настроек. На кадрах 0–13 листа 4–10 с под поиском виден единый переключатель темы, на кадрах 14–27 появляется подключение. На снимках разделов видны три плитки оформления, три положения профиля, бейджи и три переключателя защиты экрана. В просмотренных кадрах наложений текста нет. На записи есть разрывы более 40 мс. Это изолированные экраны без настоящего аккаунта.

## Объединённые чаты и быстрые настройки

На Material 3 сравнить снимок «Приватность» с тестовым списком. Два закреплённых чата образуют верхний блок, следующие строки соединены без зазоров. Тонкие разделители начинаются под текстом. Время без подложки, счётчик справа, текст обрезается перед ним. При прокрутке края блоков уходят под старый таббар. В главном меню под карточкой оформления проверить два неравных ряда с переключателями, ниже три компактные кнопки. Проверить синхронизацию с подробными настройками и отсутствие обрезанных надписей.

## Проверка 0eb18d28 · GitHub Actions 49272450431

В записи автономного списка на 9,733 с две закреплённые строки соединены в верхний блок, следующие в отдельный нижний. Длинное превью обрезано до счётчика, время без плашки. Кадры 12–16 на 17,433–17,493 с показывают прокрутку под неподвижной капсулой и шестерёнкой. На кадрах 36–38 записи настроек видны два ряда разной ширины и три малые плитки. Названия читаются, свечение включено, режим стримера выключен. Проверка переключателей в SettingsPreview прошла. Реальные чаты и правки обновления списка 2b150a13 требуют проверки на устройстве.

## Визуал и Мои бейджи

После быстрых настроек две плитки в одном ряду. Слева «Визуал», справа «Мои бейджи». Aura ID и синхронизация ниже. При переходе с бейджей на визуал вкладки «Мои значки» и «Получить» исчезают. Сверху должны быть кнопки подарков, ниже звезда Premium, частицы, подпись, звёзды и аватар. Длинные названия не пересекаются со значениями.

## Режим примерки

Вверху «Визуала» должны быть две строки в одном блоке. На чистом аккаунте первая включена, вторая выключена. Если включение реальной оплаты отменено, состояние остаётся выключенным. При включении отображается предупреждение о списании. Никаких реальных платежей при проверке.

В записи 794973f5 видны две раздельные плитки под быстрыми настройками и отдельный раздел значков. К 57-й секунде симулятор ещё показывал «Мои бейджи», к концу записи открыл «Приватность». Для медленного запуска увеличено время ожидания. Проверку самого «Визуала» повторяем.

Проверка отмены. После касания первой строки подпись меняется на Premium. После касания второй строки появляется подтверждение в центре экрана, текст и обе кнопки должны помещаться в карточку. Во время закрытия по «Отмена» фон светлеет вместе с исчезновением окна, без вспышки активного переключателя. В конце обе строки выключены.

Проверка 94137ad7, запуск 49469205461. В hub-top под быстрыми настройками две отдельные плитки. В section-badges видны вкладки, градиент и список бейджей, в section-visual две верхние строки полностью помещаются. На кадрах 192–196 (42,133–44,433 с) название меняется с Aura Premium на Premium, вторая строка остаётся выключенной. С 44,510 с видны обе кнопки подтверждения. С 45,597 до 45,830 с карточка исчезает вместе с затемнением, после отмены реальные платежи выключены. Обе проверки состояния в симуляторе прошли. Проверялся отдельный экран настроек, реальных платежей не было.

## Визуальный баланс и выдача

До записи проверяем, что на section-visual видны «Обозначать Ауру», «Тратить настоящие звёзды» и отдельный баланс. При отмене реальная оплата остаётся выключенной. На cloud-creator и cloud-design кнопка выдачи целиком над нижним краем, вне прокручиваемого контента, на остальных вкладках она скрыта. Проверки в памяти проверяют перенос прежнего числа, исключение повторяющихся значков и меню при нехватке места. Реальный профиль Telegram, чат и платёжные экраны требуют проверки на устройстве.

Запуск 49543429496. Кадры 135–139 (38,458–39,737 с) показывают смену страниц «Мои бейджи» и «Визуал». В разделе баланса видна сумма 1000000 и выключенный переключатель реальной оплаты. На cloud-creator кнопка целиком видна, снизу выглядывает следующее поле. На section-badges рядом с именем нет выбранного значка. На cloud-design уже открыта история с тёмным заголовком. Для следующего прогона добавлены значки в превью, фон под кнопкой и явный цвет заголовка. Повторно проверить, что дизайнер записан до истории.

Проверка d251504e, запуск 49546184590. На кадрах 166–169 видны звезда и Bug Hunter справа от ника. На кадрах 170–174 в «Визуале» виден баланс. На 175–181 показано подтверждение реальных платежей. После отмены на 187–194 переключатель выключен. На cloud-design видны фон Aqua, номер 321 и кнопка выдачи целиком. На cloud-bottom-light заголовок истории светлый на тёмном фоне. Проверялся отдельный экран настроек с тестовыми данными. Открытие реального профиля и чатов, работу двух аккаунтов и оплату на этой записи не проверяли.

## Visual toggle, dialog and chat motion
- Compare section-visual and section-cancel. With marking off the balance uses «Мои звёзды» and the premium badge reads Premium. Cancelling leaves real payments disabled.
- section-confirm must show the custom rounded confirmation with legible copy and both buttons fully visible. Check transitions in the labelled menu frames.
- section-chats should show two bubbles above a three-part selector with «Пружина» active. Inspect arrival frames and check that rows keep their height and margins. This fixture does not test Telegram network delivery.

## #39 review and next capture
7b1da0ea, settings film. Frames 143–173 show the label change and the custom payment card closing with real spending off. Frames 178–195 show both bubbles entering. Frames 245–261 leave the central onboarding area empty while the next page is rebuilt. The effect chooser was being replaced while it moved.

For the next capture, the current onboarding page should stay visible until its neighbour slides in from the right. Navigation stays fixed and the ornament rotates over 0.36 s. No empty page or double-printed titles. Expect one smooth 0.34 s slider move per selection without the list scrolling, a blue/green background and the outgoing reply rising into position. Balance presets must fit a single row without truncation. The chat card editor should keep the time and unread count separate, with the selected shape and tint visible after the transition. Verify that the imported visual theme leaves the test wallet unchanged.

## #40 review and next capture
4a3a572b, settings film. Frames 315-328 keep content in view during the slide. The chat card, visual balance and animation controls fit the available space.

Check that the welcome button returns to full size, the ornament turns while the two pages slide, and no title or button overlaps. Check the contrast of the selected chips and the spacing of the chat, wallet and MAX controls. The MAX screen should allow pasting several links. Live phone entry, chat-specific bubble shapes, the activity chart and shared pet need a signed client with an account.

## #42 planned capture
In the dock film, compare glass, material and Nothing. Glass should let the chat pass through both platters with a thin light edge, retain a detached gear and show no black footer. Material should remain opaque. Watch the highlight follow the active label without squeezing the icon.
In the settings film, expect the existing style selector followed by an Appearance tile instead of Streamer. The badges landing page has two tabs and exactly three actions. Visual Premium must toggle twice without altering real spending. The account display fields should stay separate from the gift actions. Watch for title clipping and unexpected content jumps. This fixture does not test Telegram purchases or a live server.

## #43 planned capture
In Visual, verify that Premium can be turned on and off, that switching the Aura label changes the caption and title without two pages overlapping, and cancelling a purchase keeps spending off. Check the custom dialog entrance and exit and the separate gear in the dock movie. The fixture cannot test a live conversation, system notifications or two accounts.

## #44 planned capture
Check chat settings for proper spacing and the new video wallpaper row beside the parallax preference. Confirm that changing the Aura label keeps the balance card and Premium row aligned. Verify the detached gear in dock transitions. Wallpaper playback, cloud restoration and background delivery require the full iPhone app.

## #45 planned capture
Check the separate Interface and profile appearance entries, Visual without duplicate avatar controls, badge preview and compressed names. Check dock transitions and the creator fixture. Actual photo selection, account permissions, chat reuse and real profile geometry require on-device verification.

## #46 planned capture
Expect section-decor.png with the try-on above placement and gallery controls. Confirm the test account can select every unlocked badge, then deselect all. In cloud-creator the authenticated fixture should show the designer. Verify that the account page starts without it.

## #47 loader
Before the hub, expect a centered 44 pt A loop on a dark background for one full cycle in the fixture only. Verify changing frames, no native spinner underneath, and a clean transition to the hub. Production loaders respect the existing operation duration. Also capture section-decor.png.

## #47 chat branding
In the loader fixture, inspect a white AURAGRAM label inside a 106 x 24 blue pill below the safe area and the white A silhouette at bottom right. The fixture checks the artwork, not the live conversation navigation stack. On device check pinned messages, rotation, and edit/schedule icons separately.

## #49 chat tools and creator cards
Check hub-bottom for two equal cards followed by a wider third card, full handles, readable names and no overlap with the channel. The simulator fixture cannot open live chat messages. Run timeline tests separately and verify selection, dismissal and protected messages on a phone.

## Profile, dock and message settings
Check the single profile styling page for preview, both tabs and readable heading. Check the real two-part dock preview above icon choices. Chat preview should remain still on wallpaper selection and replay on tap. Check for duplicate settings. Live MAX links, status area screenshot, status picker and streak tap need authenticated device tests.

Default chat mode uses Telegram rows and folders. Settings tests explicitly enable custom styling for the replay and chat card fixtures.

## 1.0 release candidate
Check the quick links for Update and Advanced, profile selector alignment, the anonymous sync page and the creator-only designer. Look for clipping in narrow tiles. In the authenticated device flow the flame must stay in the navigation title, never on a message. The banner brightness control only affects the image. Verify shared progress and pending consent with two accounts.

## Profile card
The visual balance preview must show a patterned blue card and legible white labels. The editor must show a card crafting action and still accept the +1000 and Save actions. The live profile chip and the gallery strip require a signed-in device. With a saved track the strip sits below music. No chip on another account or in real payment mode.

## Telegram mode
With the Aura label disabled the balance becomes a Telegram Stars row. The amount editor stays separate and no crafting card is mounted. After enabling labels again verify the card studio and debit of 350 virtual stars. The native transaction screen requires a signed-in device.
