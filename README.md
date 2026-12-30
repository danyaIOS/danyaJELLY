# Jelly

**Jelly** — яркое iOS-приложение для кастомизации iPhone: жидкое стекло, движок [hotd0g](https://github.com/lostfnm/hotd0g) без файла сопряжения, поддержка анимированных обоев `.tendies` и переключение языка **Русский / English** прямо в приложении.

## Возможности

- **Дизайн Liquid Glass** — нативный `glassEffect` на iOS 26+, фолбэк на материалы для iOS 15–25; анимированный фон, стеклянные карточки.
- **Движок hotd0g** — доступ к системным файлам без джейлбрейка и без файла сопряжения (iOS 15.0 – 27.3). Экран активации с диагностикой: модель устройства, версия iOS, состояние движка, доступ к `Library` и контейнерам, журнал.
- **Обои `.tendies`** — импорт паков через «Файлы» или открытие файла в Jelly. Оригинал пака и превью сохраняются в `Application Support/Jelly/TendiesVault`, поэтому загруженные обои остаются в приложении после перезапуска. Установка в PosterBoard выполняется через движок hotd0g.
- **Русский / English** — переключение языка в настройках мгновенно, без перезапуска приложения.

## Сборка

Откройте `Jelly.xcodeproj` в Xcode 26 или соберите из консоли:

```sh
xcodebuild -project Jelly.xcodeproj -scheme Jelly -configuration Release \
  -sdk iphoneos -derivedDataPath build \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO \
  IPHONEOS_DEPLOYMENT_TARGET=15.0 build

mkdir -p Payload
cp -R build/Build/Products/Release-iphoneos/Jelly.app Payload/
codesign --force --deep --sign - --entitlements Jelly.entitlements Payload/Jelly.app
zip -qr Jelly.ipa Payload
```

Готовый IPA также собирается GitHub Actions и публикуется в разделе **Releases** (`v1.0.0`, файл `Jelly.ipa`). Установка — сайдлоадом (SideStore, AltStore, ESign, Sideloadly, TrollStore и т. п.).

Для движка hotd0g подпись должна содержать `application-identifier`, совпадающий с bundle id приложения. IPA уже подписан ad-hoc с `Jelly.entitlements` (для TrollStore), а SideStore/AltStore/Sideloadly создают подходящую подпись сами. В ESign/Feather/Signulous при подписи сертификатом нужно указать Bundle ID равным App ID из сертификата (в Signulous — включить **Match provisioning identifier**); приложение само покажет App ID и подсказку, если подпись не совпала.

## Структура

- `Jelly/` — SwiftUI-приложение (`Core/` локализация и тема, `Engine/` обёртка hotd0g, `Wallpapers/` хранилище `.tendies` и установка в PosterBoard, `Views/`).
- `Hotd0gKit/` — локальный Swift-пакет с Objective-C шимом hotd0g.
- `.github/workflows/build-ipa.yml` — сборка IPA и публикация релиза.

## Лицензии и благодарности

- Jelly распространяется под лицензией **GPL-3.0** (см. [LICENSE](LICENSE)).
- [hotd0g](https://github.com/lostfnm/hotd0g) — Simon Münch (lostfnm), GPL-3.0. Шим `Hotd0gShim` основан на наработках [Samae](https://github.com/Mikasa-san/Samae) (GPL-3.0, AirBeep shim и blobswap carrier); см. [Hotd0gKit/NOTICE.md](Hotd0gKit/NOTICE.md).
- [ZIPFoundation](https://github.com/weichsel/ZIPFoundation) — Thomas Zoechling, MIT.
- Формат и установка `.tendies` вдохновлены [Samae](https://github.com/Mikasa-san/Samae) (Mikasa-san, GPL-3.0).
