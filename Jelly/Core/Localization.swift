//
//  Localization.swift
//  Jelly
//
//  In-app Russian / English localization with instant switching.
//

import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case ru
    case en

    var id: String { rawValue }
    var nativeName: String { self == .ru ? "Русский" : "English" }
}

final class Localizer: ObservableObject {
    static let shared = Localizer()
    private static let storageKey = "jelly.language"

    @Published var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: Self.storageKey) }
    }

    private init() {
        if let saved = UserDefaults.standard.string(forKey: Self.storageKey),
           let lang = AppLanguage(rawValue: saved) {
            language = lang
        } else {
            let preferred = Locale.preferredLanguages.first ?? "en"
            language = preferred.lowercased().hasPrefix("ru") ? .ru : .en
        }
    }

    func t(_ key: String) -> String {
        let table = language == .ru ? Self.ru : Self.en
        if let value = table[key] { return value }
        return Self.en[key] ?? key
    }

    func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: t(key), arguments: args)
    }

    /// Human-readable message for an engine failure code, shared by Home and Settings.
    func engineFailure(key: String?, detail: String?) -> String? {
        guard let key = key else { return nil }
        switch key {
        case "simulator": return t("engine_simulator")
        case "unsupported": return t("engine_unsupported")
        case "no_carrier", "carrier": return t("engine_error_carrier")
        case "need_carrier": return t("engine_error_need_carrier")
        case "carrier_pick": return t("engine_carrier_pick_failed")
        case "signing": return t("engine_error_signing")
        case "siri": return t("engine_error_siri")
        default:
            if let detail = detail, !detail.isEmpty {
                return "\(t("engine_error_prefix")): \(detail)"
            }
            return t("engine_error_prefix")
        }
    }

    // MARK: - Strings

    private static let ru: [String: String] = [
        "app_tagline": "Кастомизация iPhone с характером",
        "tab_home": "Главная",
        "tab_wallpapers": "Обои",
        "tab_settings": "Настройки",

        "home_hello": "Твой iPhone — твои правила",
        "home_subtitle": "Jelly меняет обои, строку состояния, разрешение, иконки и код-пароль — без файла сопряжения.",
        "engine_card_title": "Движок hotd0g",
        "engine_card_note": "Доступ к системным файлам без джейлбрейка и без файла сопряжения. Поддерживается iOS 15.0 – 27.3.",
        "engine_status_active": "Активен",
        "engine_status_idle": "Не активирован",
        "engine_status_working": "Подключение…",
        "engine_status_failed": "Ошибка",
        "engine_activate": "Активировать движок",
        "engine_retry": "Проверить снова",
        "engine_simulator": "В симуляторе движок hotd0g недоступен — откройте Jelly на iPhone.",
        "engine_unsupported": "Эта версия iOS вне диапазона hotd0g (15.0 – 27.3).",
        "engine_library_access": "Доступ к Library",
        "engine_containers_access": "Доступ к контейнерам",
        "engine_granted": "Есть",
        "engine_denied": "Нет",
        "engine_identity_build": "Сборка iOS",
        "engine_identity_uid": "UID",
        "engine_log_title": "Журнал движка",
        "engine_error_prefix": "Ошибка движка",
        "engine_error_no_carrier": "Не найден носитель iCloud Drive. Войдите в iCloud, откройте приложение «Файлы» и повторите попытку.",
        "engine_error_siri": "Служба «Быстрых команд» не отвечает. Включите Siri и поиск в настройках и перезагрузите устройство.",
        "engine_error_carrier": "Не удалось подключить файл-носитель для доступа к файлам. Перезапустите Jelly и нажмите «Активировать движок» ещё раз.",
        "engine_choose_carrier": "Выбрать файл-носитель",
        "engine_carrier_access": "Носитель Files",
        "engine_carrier_pick_failed": "Этот файл не подошёл. Выберите файл Jelly.carrier в папке Jelly на «На iPhone» (не iCloud Drive).",
        "engine_error_signing": "Служба «Быстрых команд» отклонила подключение (ошибка 4097): в подписи другой application-identifier. Переподпишите IPA профилем, у которого App ID совпадает с bundle id приложения, переустановите приложение или перезагрузите iPhone.",
        "engine_error_signing_fmt": "Подпись не совпадает: IPA подписан как %@, а bundle id приложения — %@. Служба «Быстрых команд» пускает только сборки, где App ID сертификата совпадает с bundle id (ошибка 4097). В ESign и подобных установщиках укажи при подписи Bundle ID = %@ (кнопка «Скопировать App ID» ниже), либо подпиши сертификатом с wildcard, либо установи через SideStore/Sideloadly/AltStore на свой Apple ID — и переустанови Jelly.",
        "engine_copy_app_id": "Скопировать App ID",
        "engine_copied": "Скопировано",
        "engine_error_need_carrier": "Файл-носитель ещё не готов. Подождите пару секунд и нажмите «Активировать движок» ещё раз.",
        "engine_carrier_none": "Не выбран",
        "engine_signing": "Подпись приложения",
        "settings_copy_log": "Скопировать журнал",
        "settings_log_copied": "Журнал скопирован",
        "shortcuts_title": "Доступ к Быстрым командам",
        "shortcuts_status": "Доступ Siri",
        "shortcuts_authorized": "Разрешено",
        "shortcuts_denied": "Запрещено",
        "shortcuts_restricted": "Ограничено",
        "shortcuts_not_determined": "Не запрошено",
        "shortcuts_request": "Запросить доступ Siri",
        "shortcuts_open_settings": "Открыть настройки Siri и поиска",
        "shortcuts_note": "Служба «Быстрых команд» используется движком hotd0g. Если она не отвечает, включите Siri и поиск для Jelly в настройках iOS.",
        "engine_need_activation": "Сначала активируйте движок на вкладке «Главная».",

        "home_exploit_section": "Управление эксплойтом",
        "home_exploit_title": "Запустить эксплойт",
        "home_exploit_sub_idle": "Нажмите для инициализации движка hotd0g",
        "home_exploit_sub_working": "Подключение к службе «Быстрых команд»…",
        "home_exploit_sub_active": "Движок активен — откройте подробности и диагностику",
        "home_exploit_sub_failed": "Ошибка движка — нажмите, чтобы посмотреть причину",
        "home_passcode_section": "Код-пароль",
        "home_passcode_title": "Темы экрана пароля",
        "home_passcode_sub": "Создавайте свой стиль кнопок код-пароля",
        "home_wallpapers_section": "Обои .tendies",
        "home_wallpapers_title": "Анимированные обои",
        "home_wallpapers_sub": "Импорт .tendies и установка в галерею обоев",
        "home_resolution_section": "Разрешение экрана",
        "home_resolution_title": "Настройка разрешения",
        "home_resolution_sub": "Пресеты дисплеев и ручной ввод ширины и высоты",
        "home_wallet_section": "Кошелёк",
        "home_wallet_title": "Карты кошелька",
        "home_wallet_sub": "Замена изображения карт и пропусков в приложении «Кошелёк»",
        "coming_soon_badge": "Скоро",
        "coming_soon_title_fmt": "«%@» уже в планах",
        "coming_soon_note": "Функция появится в одном из следующих обновлений Jelly.",

        "home_quick_wallpapers_title": "Анимированные обои",
        "home_quick_wallpapers_sub": "Импортируйте .tendies — паки сохраняются в Jelly и остаются там.",
        "home_quick_wallpapers_action": "Открыть обои",
        "home_tendies_title": "Форматы .tendies",
        "home_tendies_sub": "Анимированные паки PosterBoard с парсингом, превью и установкой в один тап.",
        "home_lang_title": "Русский и English",
        "home_lang_sub": "Язык переключается мгновенно внутри приложения.",

        "device": "Устройство",
        "ios_version": "Версия iOS",
        "device_color_label": "Цвет",
        "device_screen_label": "Экран",
        "device_year_label": "Год выпуска",
        "device_engine_range": "hotd0g · iOS 15.0 – 27.3",
        "status_ready": "Готово",

        "wallpapers_title": "Обои",
        "wallpapers_subtitle": "Твои .tendies-паки для анимированных обоев",
        "wallpapers_import": "Импортировать .tendies",
        "wallpapers_importing": "Импорт…",
        "wallpapers_empty_title": "Пока нет обоев",
        "wallpapers_empty_sub": "Нажмите «Импортировать .tendies». Файл скопируется в хранилище Jelly и останется здесь после перезапуска.",
        "wallpapers_count": "Паков в хранилище: %d",
        "wallpaper_saved_badge": "В хранилище",
        "wallpaper_installed_badge": "Установлено",
        "wallpaper_apply": "Установить",
        "wallpaper_applying": "Установка…",
        "wallpaper_delete": "Удалить",
        "wallpaper_delete_title": "Удалить пак?",
        "wallpaper_delete_message": "Файл будет удалён из хранилища Jelly. Уже установленные обои останутся на устройстве.",
        "wallpaper_import_success": "Пак сохранён в хранилище Jelly",
        "wallpaper_import_failed": "Не удалось импортировать пак",
        "wallpaper_apply_success": "Обои установлены",
        "wallpaper_apply_success_detail": "Откройте выбор обоев iOS — новый пак появится в галерее. Если его не видно, заблокируйте и разблокируйте экран.",
        "wallpaper_apply_failed": "Не удалось установить обои",
        "wallpaper_guide_title": "Обои установлены в PosterBoard",
        "wallpaper_guide_subtitle": "Пак «%@» добавлен в системную галерею обоев",
        "wallpaper_refresh_title": "Jelly сделает быструю перезагрузку",
        "wallpaper_refresh_note": "После «Понятно» экран на пару секунд станет чёрным — это быстрая перезагрузка, приложения и данные останутся на месте. Нажми на крестик, чтобы отменить перезагрузку.",
        "wallpaper_find_title": "Где найти обои",
        "wallpaper_find_note": "После перезагрузки сразу зажми по центру экрана блокировки и открой «+» → «Коллекции» — обои «%@» уже там.",
        "wallpaper_guide_step1_title": "Перезапусти интерфейс",
        "wallpaper_guide_step1": "Заблокируй и разблокируй iPhone — PosterBoard сразу подхватит новый пак.",
        "wallpaper_guide_step2_title": "Открой галерею обоев",
        "wallpaper_guide_step2": "Зажми экран блокировки → «Настроить» → кнопка «+» (Добавить обои). Или Настройки → Обои → «+».",
        "wallpaper_guide_step3_title": "Найди свой пак",
        "wallpaper_guide_step3": "Пролистай галерею до раздела «Коллекции» (Collections) — там будет «%@». Выбери его и нажми «Добавить».",
        "wallpaper_guide_step4_title": "Если пака всё ещё нет",
        "wallpaper_guide_step4": "Перезагрузи iPhone и открой галерею обоев снова. Обои уже записаны в PosterBoard и не пропадут.",
        "wallpaper_guide_details": "Провайдер: %@ · дескрипторов: %d",
        "wallpaper_guide_copy": "Скопировать детали",
        "wallpaper_guide_copied": "Детали скопированы",
        "wallpaper_guide_done": "Понятно",
        "wallpaper_how_to_find": "Как найти обои",
        "wallpaper_find_hint": "Экран блокировки → Настроить → + → Коллекции",
        "wallpaper_provider_collections": "Коллекции",
        "wallpaper_engine_needed": "Чтобы установить обои, активируйте движок hotd0g на вкладке «Главная».",
        "wallpaper_invalid_archive": "Файл не является корректным .tendies-архивом",
        "wallpaper_no_descriptors": "В архиве не найдены описания обоев",
        "wallpaper_descriptors_count": "Описаний: %d",
        "wallpaper_installed_at": "Установлено %@",
        "wallpaper_delete_error": "Не удалось удалить пак",
        "wallpaper_install_note": "Установка пишет пак в PosterBoard через движок hotd0g. Оригинальный файл .tendies хранится в приложении.",

        "common_cancel": "Отмена",
        "common_delete": "Удалить",
        "common_close": "Закрыть",
        "common_ok": "ОК",
        "common_error": "Ошибка",
        "common_done": "Готово",
        "common_back": "Назад",

        "settings_title": "Настройки",
        "subscribe_title": "Подпишись на Jelly",
        "subscribe_subtitle": "Чтобы пользоваться приложением, подпишись на наш Telegram-канал @jellyios.",
        "subscribe_button": "Подписаться на @jellyios",
        "subscribe_confirm": "Я подписался",
        "subscribe_hint": "После перехода в Telegram приложение откроется автоматически.",
        "subscribe_waiting": "Открываем Jelly…",
        "subscribe_settings_title": "Telegram-канал",
        "subscribe_settings_subtitle": "Jelly IOS — новости и обновления",
        "settings_language_choose": "Выбрать",
        "language_picker_title": "Язык приложения",
        "settings_guide_title": "Инструкция по обоям",
        "settings_guide_subtitle": "Как найти установленные обои в iOS",
        "wallpaper_guide_any_pack": "твой пак",
        "settings_language_title": "Язык приложения",
        "settings_language_note": "Язык меняется сразу, без перезапуска приложения.",
        "settings_engine_section": "Движок",
        "settings_diagnostics": "Диагностика движка",
        "settings_about_section": "О приложении",
        "settings_version": "Версия",
        "settings_credits_title": "Благодарности и лицензии",
        "settings_credits_hotd0g": "hotd0g — песочница-эксплойт без файла сопряжения. Автор Simon Münch (lostfnm), лицензия GPL-3.0.",
        "settings_credits_zip": "ZIPFoundation — работа с ZIP-архивами, лицензия MIT.",
        "settings_credits_app": "Jelly распространяется под лицензией GPL-3.0. Исходный код доступен на GitHub.",
        "settings_about_text": "Jelly — яркий набор кастомизации iPhone с собственным движком hotd0g, поддержкой анимированных обоев .tendies и русским/английским интерфейсом.",
        "settings_source_link": "Исходный код на GitHub",
        "settings_engine_state": "Состояние движка",
        "settings_engine_device": "Модель устройства",
        "settings_engine_ios": "iOS",
        "settings_engine_build": "Сборка",
        "settings_engine_identity": "Идентификатор процесса",
        "settings_engine_logs": "Последние записи",
        "settings_logs_empty": "Записей пока нет",
        "settings_footer_version": "Jelly · версия %@"
    ]

    private static let en: [String: String] = [
        "app_tagline": "iPhone customization with character",
        "tab_home": "Home",
        "tab_wallpapers": "Wallpapers",
        "tab_settings": "Settings",

        "home_hello": "Your iPhone, your rules",
        "home_subtitle": "Jelly changes wallpapers, status bar, resolution, icons and passcode — with no pairing file.",
        "engine_card_title": "hotd0g engine",
        "engine_card_note": "System file access without jailbreak and without a pairing file. Supports iOS 15.0 – 27.3.",
        "engine_status_active": "Active",
        "engine_status_idle": "Not activated",
        "engine_status_working": "Connecting…",
        "engine_status_failed": "Failed",
        "engine_activate": "Activate engine",
        "engine_retry": "Check again",
        "engine_simulator": "The hotd0g engine is unavailable in the simulator — open Jelly on an iPhone.",
        "engine_unsupported": "This iOS version is outside the hotd0g range (15.0 – 27.3).",
        "engine_library_access": "Library access",
        "engine_containers_access": "Containers access",
        "engine_granted": "Granted",
        "engine_denied": "Denied",
        "engine_identity_build": "iOS build",
        "engine_identity_uid": "UID",
        "engine_log_title": "Engine log",
        "engine_error_prefix": "Engine error",
        "engine_error_no_carrier": "No iCloud Drive carrier found. Sign in to iCloud, open the Files app and try again.",
        "engine_error_siri": "The Shortcuts service is not responding. Turn on Siri & Search in Settings and reboot the device.",
        "engine_error_carrier": "Could not set up the file carrier for file access. Restart Jelly and tap “Activate engine” again.",
        "engine_choose_carrier": "Choose carrier file",
        "engine_carrier_access": "Files carrier",
        "engine_carrier_pick_failed": "That file did not work. Pick Jelly.carrier inside the Jelly folder under “On My iPhone” (not iCloud Drive).",
        "engine_error_signing": "The Shortcuts service refused the connection (error 4097): the signature carries a different application-identifier. Re-sign the IPA with a profile whose App ID matches the app's bundle id, reinstall the app or reboot the iPhone.",
        "engine_error_signing_fmt": "Signature mismatch: the IPA is signed as %@, while the app's bundle id is %@. The Shortcuts service only allows builds whose certificate App ID matches the bundle id (error 4097). In ESign and similar tools set Bundle ID = %@ when signing (use the “Copy App ID” button below), or sign with a wildcard certificate, or install via SideStore/Sideloadly/AltStore with your own Apple ID — then reinstall Jelly.",
        "engine_copy_app_id": "Copy App ID",
        "engine_copied": "Copied",
        "engine_error_need_carrier": "The file carrier is not ready yet. Wait a moment and tap “Activate engine” again.",
        "engine_carrier_none": "Not selected",
        "engine_signing": "App signature",
        "settings_copy_log": "Copy log",
        "settings_log_copied": "Log copied",
        "shortcuts_title": "Shortcuts access",
        "shortcuts_status": "Siri access",
        "shortcuts_authorized": "Allowed",
        "shortcuts_denied": "Denied",
        "shortcuts_restricted": "Restricted",
        "shortcuts_not_determined": "Not requested",
        "shortcuts_request": "Request Siri access",
        "shortcuts_open_settings": "Open Siri & Search settings",
        "shortcuts_note": "The Shortcuts service powers the hotd0g engine. If it does not respond, turn on Siri & Search for Jelly in iOS Settings.",
        "engine_need_activation": "Activate the engine on the Home tab first.",

        "home_exploit_section": "Exploit control",
        "home_exploit_title": "Run exploit",
        "home_exploit_sub_idle": "Tap to initialize the hotd0g engine",
        "home_exploit_sub_working": "Connecting to the Shortcuts service…",
        "home_exploit_sub_active": "Engine is active — open details and diagnostics",
        "home_exploit_sub_failed": "Engine error — tap to see what happened",
        "home_passcode_section": "Passcode",
        "home_passcode_title": "Lock screen passcode themes",
        "home_passcode_sub": "Create your own style for passcode buttons",
        "home_wallpapers_section": ".tendies wallpapers",
        "home_wallpapers_title": "Animated wallpapers",
        "home_wallpapers_sub": "Import .tendies and install them into the wallpaper gallery",
        "home_resolution_section": "Screen resolution",
        "home_resolution_title": "Resolution settings",
        "home_resolution_sub": "Display presets and custom width and height",
        "home_wallet_section": "Wallet",
        "home_wallet_title": "Wallet cards",
        "home_wallet_sub": "Replace card and pass images in the Wallet app",
        "coming_soon_badge": "Soon",
        "coming_soon_title_fmt": "“%@” is on the roadmap",
        "coming_soon_note": "The feature arrives in one of the next Jelly updates.",

        "home_quick_wallpapers_title": "Animated wallpapers",
        "home_quick_wallpapers_sub": "Import .tendies — packs are stored inside Jelly and stay there.",
        "home_quick_wallpapers_action": "Open wallpapers",
        "home_tendies_title": ".tendies format",
        "home_tendies_sub": "Animated PosterBoard packs with parsing, previews and one-tap install.",
        "home_lang_title": "Russian & English",
        "home_lang_sub": "Switch the language instantly inside the app.",

        "device": "Device",
        "ios_version": "iOS version",
        "device_color_label": "Color",
        "device_screen_label": "Screen",
        "device_year_label": "Released",
        "device_engine_range": "hotd0g · iOS 15.0 – 27.3",
        "status_ready": "Ready",

        "wallpapers_title": "Wallpapers",
        "wallpapers_subtitle": "Your .tendies packs for animated wallpapers",
        "wallpapers_import": "Import .tendies",
        "wallpapers_importing": "Importing…",
        "wallpapers_empty_title": "No wallpapers yet",
        "wallpapers_empty_sub": "Tap “Import .tendies”. The file is copied into Jelly's storage and stays here after relaunch.",
        "wallpapers_count": "Packs in storage: %d",
        "wallpaper_saved_badge": "Saved",
        "wallpaper_installed_badge": "Installed",
        "wallpaper_apply": "Install",
        "wallpaper_applying": "Installing…",
        "wallpaper_delete": "Delete",
        "wallpaper_delete_title": "Delete pack?",
        "wallpaper_delete_message": "The file will be removed from Jelly's storage. Wallpapers already installed on the device stay.",
        "wallpaper_import_success": "Pack saved to Jelly storage",
        "wallpaper_import_failed": "Could not import the pack",
        "wallpaper_apply_success": "Wallpaper installed",
        "wallpaper_apply_success_detail": "Open the iOS wallpaper picker — the new pack appears in the gallery. If it is not visible, lock and unlock the screen.",
        "wallpaper_apply_failed": "Could not install the wallpaper",
        "wallpaper_guide_title": "Wallpaper installed into PosterBoard",
        "wallpaper_guide_subtitle": "Pack “%@” was added to the system wallpaper gallery",
        "wallpaper_refresh_title": "Jelly will do a quick refresh",
        "wallpaper_refresh_note": "After “Got it” the screen turns black for a couple of seconds — it is a quick refresh, apps and data stay. Tap the cross to cancel the refresh.",
        "wallpaper_find_title": "Where to find it",
        "wallpaper_find_note": "After the refresh, long-press the center of the lock screen and open “+” → “Collections” — the “%@” wallpaper is already there.",
        "wallpaper_guide_step1_title": "Refresh the interface",
        "wallpaper_guide_step1": "Lock and unlock the iPhone — PosterBoard picks up the new pack right away.",
        "wallpaper_guide_step2_title": "Open the wallpaper gallery",
        "wallpaper_guide_step2": "Long-press the Lock Screen → Customize → the “+” button (Add New Wallpaper). Or Settings → Wallpaper → “+”.",
        "wallpaper_guide_step3_title": "Find your pack",
        "wallpaper_guide_step3": "Scroll to the Collections section — “%@” is there. Select it and tap Add.",
        "wallpaper_guide_step4_title": "Still can’t see it?",
        "wallpaper_guide_step4": "Reboot the iPhone and open the wallpaper gallery again. The wallpaper is already stored in PosterBoard.",
        "wallpaper_guide_details": "Provider: %@ · descriptors: %d",
        "wallpaper_guide_copy": "Copy details",
        "wallpaper_guide_copied": "Details copied",
        "wallpaper_guide_done": "Got it",
        "wallpaper_how_to_find": "How to find it",
        "wallpaper_find_hint": "Lock Screen → Customize → + → Collections",
        "wallpaper_provider_collections": "Collections",
        "wallpaper_engine_needed": "Activate the hotd0g engine on the Home tab to install wallpapers.",
        "wallpaper_invalid_archive": "The file is not a valid .tendies archive",
        "wallpaper_no_descriptors": "No wallpaper descriptors were found in the archive",
        "wallpaper_descriptors_count": "Descriptors: %d",
        "wallpaper_installed_at": "Installed %@",
        "wallpaper_delete_error": "Could not delete the pack",
        "wallpaper_install_note": "Install writes the pack into PosterBoard through the hotd0g engine. The original .tendies file stays in the app.",

        "common_cancel": "Cancel",
        "common_delete": "Delete",
        "common_close": "Close",
        "common_ok": "OK",
        "common_error": "Error",
        "common_done": "Done",
        "common_back": "Back",

        "settings_title": "Settings",
        "subscribe_title": "Follow Jelly",
        "subscribe_subtitle": "To use the app, subscribe to our Telegram channel @jellyios.",
        "subscribe_button": "Subscribe to @jellyios",
        "subscribe_confirm": "I subscribed",
        "subscribe_hint": "After opening Telegram, the app unlocks automatically.",
        "subscribe_waiting": "Opening Jelly…",
        "subscribe_settings_title": "Telegram channel",
        "subscribe_settings_subtitle": "Jelly IOS — news and updates",
        "settings_language_choose": "Choose",
        "language_picker_title": "App language",
        "settings_guide_title": "Wallpaper guide",
        "settings_guide_subtitle": "How to find installed wallpapers in iOS",
        "wallpaper_guide_any_pack": "your pack",
        "settings_language_title": "App language",
        "settings_language_note": "The language changes instantly, no relaunch needed.",
        "settings_engine_section": "Engine",
        "settings_diagnostics": "Engine diagnostics",
        "settings_about_section": "About",
        "settings_version": "Version",
        "settings_credits_title": "Credits & licenses",
        "settings_credits_hotd0g": "hotd0g — sandbox escape with no pairing file. By Simon Münch (lostfnm), GPL-3.0.",
        "settings_credits_zip": "ZIPFoundation — ZIP archive handling, MIT license.",
        "settings_credits_app": "Jelly is released under GPL-3.0. Source code is available on GitHub.",
        "settings_about_text": "Jelly is a bright iPhone customization toolbox with its own hotd0g engine, .tendies animated wallpaper support and a Russian/English interface.",
        "settings_source_link": "Source code on GitHub",
        "settings_engine_state": "Engine state",
        "settings_engine_device": "Device model",
        "settings_engine_ios": "iOS",
        "settings_engine_build": "Build",
        "settings_engine_identity": "Process identity",
        "settings_engine_logs": "Recent entries",
        "settings_logs_empty": "No entries yet",
        "settings_footer_version": "Jelly · version %@"
    ]
}
