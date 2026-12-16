# Сборка StudenTravel

Для Windows, Linux и Android нужны Godot 4.7.2 stable и соответствующие
шаблоны экспорта той же версии. Команды ниже рассчитаны на PowerShell 7
в корне проекта. Укажите путь к консольной версии редактора в `$godot`.

```powershell
$godot = (Get-Command godot).Source
$out = (New-Item -ItemType Directory -Force ../StudenTravel-build).FullName
& $godot --headless --import
& $godot --headless --import
```

Первый проход создаёт кэш шрифта и идентификаторов ресурсов. Проверьте,
что второй завершается без ошибок загрузки ресурсов и скриптов.

## Windows и Linux

```powershell
New-Item -ItemType Directory -Force "$out/windows", "$out/linux"
& $godot --headless --export-release "Windows Desktop" "$out/windows/StudenTravel.exe"
& $godot --headless --export-release Linux "$out/linux/StudenTravel.x86_64"
```

Оставьте `StudenTravel.pck` рядом с исполняемым файлом каждой сборки.
Включите в обе папки [LICENSE](../LICENSE) и [licenses](../licenses).
Для Windows используйте ZIP. Для Linux создавайте TAR.GZ с правом на
исполнение у `StudenTravel.x86_64` (`chmod +x StudenTravel.x86_64`).

## Android ARM64

Настройте JDK и Android SDK в редакторе по [инструкции](../StudenTravel-Android.html).
Профиль Android использует идентификатор `com.dobrygyga.StudenTravel`.
Для обновления сохраняйте идентификатор и ключ подписи, а `version/code`
увеличивайте с каждым выпуском.

Задайте в текущем процессе переменные `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`,
`GODOT_ANDROID_KEYSTORE_RELEASE_USER` и `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`.
Храните ключ и пароль за пределами проекта. Проверьте подпись через
Android SDK Build Tools.

```powershell
& $godot --headless --export-release Android "$out/StudenTravel-Android-arm64.apk"
apksigner verify --verbose --print-certs "$out/StudenTravel-Android-arm64.apk"
```

Отпечаток SHA-256 сертификата версии 1.0.0

```text
a92912b9bdfc802edb57486165b6db8d274d17fddd4a99149085a7a333602884
```

## Аврора 5.2.1

См. [инструкции для Авроры](../aurora/README.md). Скрипт
`pwsh -File ./aurora/build.ps1 -Godot $godot` собирает два RPM и проверяет
работу игры с экспортированными ресурсами. Тестовый сертификат regular
подходит только для устройств, разрешающих такую установку.

## Проверка перед публикацией

1. Распакуйте архивы в чистые папки и проверьте запуск, новую игру, загрузку сохранения, бой и управление на мосту.
2. На телефоне проверьте установку, касания, звук и возврат в игру после сворачивания.
3. Проверьте импорт `StudenTravel-Music.zip` через меню «Музыка игры». Сохраните это имя, чтобы игра нашла ZIP автоматически.
4. Вычислите SHA-256 готовых файлов и приложите список к GitHub Release. Сверьте имена и ссылки в README с опубликованными файлами.
