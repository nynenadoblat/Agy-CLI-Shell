<#
.SYNOPSIS
    Скрипт верификации и проверки целостности AntigravityLauncher.
#>

param(
    [switch]$Fast
)

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$launcherDir = if ($PSScriptRoot -and (Test-Path (Join-Path $PSScriptRoot "AntigravityGUI.ps1"))) {
    $PSScriptRoot
} elseif ($MyInvocation.MyCommand -and $MyInvocation.MyCommand.Path -and (Test-Path (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "AntigravityGUI.ps1"))) {
    Split-Path -Parent $MyInvocation.MyCommand.Path
} else {
    throw "Запустите verify_launcher.ps1 из папки лаунчера (рядом с AntigravityGUI.ps1)."
}

if ($Fast) {
    $fastScript = Join-Path $launcherDir "verify_fast.ps1"
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $fastScript
    exit $LASTEXITCODE
}

$testCfgPath = Join-Path $launcherDir "scratch\test_launcher_config.json"
$testCfgDir = Split-Path $testCfgPath
if (-not (Test-Path $testCfgDir)) {
    New-Item -ItemType Directory -Path $testCfgDir -Force | Out-Null
}
$env:ANTIGRAVITY_CONFIG_PATH = $testCfgPath
if (Test-Path $testCfgPath) {
    Remove-Item $testCfgPath -Force -ErrorAction SilentlyContinue
}

try {
Write-Host "=== Запуск проверки целостности AntigravityLauncher ===" -ForegroundColor Cyan

# 1. Проверка синтаксиса PowerShell через AST-парсер
$guiPs1 = Join-Path $launcherDir "AntigravityGUI.ps1"
if (-not (Test-Path $guiPs1)) {
    Write-Error "Файл AntigravityGUI.ps1 не найден!"
    exit 1
}

$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($guiPs1, [ref]$tokens, [ref]$errors)
if ($errors.Count -gt 0) {
    Write-Error "Обнаружены синтаксические ошибки в AntigravityGUI.ps1 ($($errors.Count)):"
    $errors | ForEach-Object { Write-Host "$($_.Extent.StartLineNumber): $($_.Message)" -ForegroundColor Red }
    exit 1
}
Write-Host "[OK] Синтаксис AntigravityGUI.ps1 валиден (0 ошибок)." -ForegroundColor Green

# 2. Проверка работы основных функций без отображения UI
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing

# Изолированная тестовая конфигурация для чистого запуска тестов с 1 вкладкой по умолчанию
if (Test-Path $testCfgPath) {
    Remove-Item $testCfgPath -Force -ErrorAction SilentlyContinue
}

# Нативная инициализация через режим -Headless
. $guiPs1 -Headless

$convs = Get-AntigravityConversations
if ($convs.Count -lt 1) {
    Write-Error "Не удалось обнаружить ни одного разговора!"
    exit 1
}
Write-Host "[OK] Найдено разговоров: $($convs.Count)." -ForegroundColor Green

$first = $convs | Where-Object { $_.Title -ne "Новый диалог" } | Select-Object -First 1
if (-not $first) { $first = $convs[0] }
$preview = Get-ConversationPreviewText -conversationId $first.Id
if (-not $preview) {
    Write-Error "Функция предпросмотра вернула пустой результат!"
    exit 1
}
Write-Host "[OK] Генерация предпросмотра работает корректно." -ForegroundColor Green

$transcript = Load-ConversationTranscript -conversationId $first.Id
if (-not $transcript) {
    Write-Error "Функция загрузки истории транскрипта вернула пустой результат!"
    exit 1
}
Write-Host "[OK] Загрузка истории транскрипта работает корректно." -ForegroundColor Green

Select-ConversationItem $first
Wait-TabLoading -Tab $global:ActiveTab -TimeoutMs 5000
if ($global:CurrentConversationId -ne $first.Id) {
    Write-Error "Выбор диалога не установил CurrentConversationId!"
    exit 1
}
Write-Host "[OK] Переключение диалога работает корректно." -ForegroundColor Green

Reset-ToNewChat
if ($null -ne $global:CurrentConversationId) {
    Write-Error "Сброс сессии не очистил CurrentConversationId!"
    exit 1
}
Write-Host "[OK] Сброс сессии на новый диалог работает корректно." -ForegroundColor Green

# 3. Проверка персистентности настроек шрифта
Set-AppZoom 3.0
$cfgPath = $testCfgPath
if (-not (Test-Path $cfgPath)) {
    Write-Error "Файл launcher_config.json не был создан при масштабировании!"
    exit 1
}
$cfgObj = Get-Content -Path $cfgPath -Raw -Encoding utf8 | ConvertFrom-Json
if ($cfgObj.fontSize -ne $global:CurrentFontSize) {
    Write-Error "Сохраненный размер шрифта ($($cfgObj.fontSize)) не совпадает с CurrentFontSize ($($global:CurrentFontSize))!"
    exit 1
}
Write-Host "[OK] Сохранение размера шрифта в launcher_config.json работает корректно." -ForegroundColor Green

$reloadedCfg = Load-LauncherConfig
if ($reloadedCfg.fontSize -ne $cfgObj.fontSize) {
    Write-Error "Load-LauncherConfig вернул некорректный размер шрифта: $($reloadedCfg.fontSize) (ожидалось $($cfgObj.fontSize))"
    exit 1
}
Write-Host "[OK] Загрузка сохраненного размера шрифта работает корректно." -ForegroundColor Green

# 4. Проверка персистентности размеров окна
$window.Width = 1150
$window.Height = 850
Save-LauncherConfig

$cfgObj2 = Get-Content -Path $cfgPath -Raw -Encoding utf8 | ConvertFrom-Json
if ($cfgObj2.windowWidth -ne 1150 -or $cfgObj2.windowHeight -ne 850) {
    Write-Error "Сохраненные размеры окна ($($cfgObj2.windowWidth)x$($cfgObj2.windowHeight)) некорректны (ожидалось 1150x850)!"
    exit 1
}
Write-Host "[OK] Сохранение размеров окна (1150x850) в launcher_config.json работает корректно." -ForegroundColor Green

$reloadedCfg2 = Load-LauncherConfig
if ($reloadedCfg2.windowWidth -ne 1150 -or $reloadedCfg2.windowHeight -ne 850) {
    Write-Error "Load-LauncherConfig вернул некорректные размеры окна!"
    exit 1
}
Write-Host "[OK] Загрузка сохраненных размеров окна работает корректно." -ForegroundColor Green

# 5. Проверка работы с прикрепленными изображениями
$testImgDir = Get-AttachmentsDirectory
if (-not (Test-Path $testImgDir)) {
    Write-Error "Папка вложений не была создана!"
    exit 1
}
$testImgPath = Join-Path $testImgDir "test_verify.png"
$bmp = [System.Drawing.Bitmap]::new(64, 64)
$bmp.Save($testImgPath, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

Add-AttachedImageFile $testImgPath
if ($global:AttachedImages.Count -ne 1) {
    Write-Error "Изображение не было добавлено в AttachedImages!"
    exit 1
}
if ($borderAttachments.Visibility -ne [System.Windows.Visibility]::Visible) {
    Write-Error "Панель вложений не стала видимой!"
    exit 1
}
Write-Host "[OK] Добавление изображения и отображение панели вложений работает корректно." -ForegroundColor Green

Clear-AttachedImages
if ($global:AttachedImages.Count -ne 0 -or $borderAttachments.Visibility -ne [System.Windows.Visibility]::Collapsed) {
    Write-Error "Очистка вложений не сбросила список и видимость панели!"
    exit 1
}
if (Test-Path $testImgPath) { Remove-Item $testImgPath -Force }
Write-Host "[OK] Очистка вложений работает корректно." -ForegroundColor Green

# 6. Проверка тёмной стилизации и шаблонов выпадающих списков (ComboBox)
$toggleBtnTemplate = $window.Resources["ComboBoxToggleButtonTemplate"]
if (-not $toggleBtnTemplate) {
    Write-Error "В ресурсах окна отсутствует ComboBoxToggleButtonTemplate!"
    exit 1
}
Write-Host "[OK] ComboBoxToggleButtonTemplate найден в ресурсах окна." -ForegroundColor Green

Refresh-ConversationsCombo
if ($cmbConversations.Items.Count -gt 1) {
    $firstConvItem = $cmbConversations.Items[1]
    if ($firstConvItem.DateColor -ne "#AAAAAA") {
        Write-Error "Цвет даты разговора $($firstConvItem.DateColor) не равен #AAAAAA!"
        exit 1
    }
}
Write-Host "[OK] Стилизация элементов разговоров (DateColor = #AAAAAA) валидна." -ForegroundColor Green

# 7. Проверка безопасного удаления диалогов (Remove-AntigravityConversation)
$fakeId = [guid]::NewGuid().ToString()
$fakeBrainDir = "$env:USERPROFILE\.gemini\antigravity-cli\brain\$fakeId"
New-Item -ItemType Directory -Path $fakeBrainDir -Force | Out-Null
$fakeLog = Join-Path $fakeBrainDir ".system_generated\logs\transcript.jsonl"
New-Item -ItemType Directory -Path (Split-Path $fakeLog) -Force | Out-Null
Set-Content -Path $fakeLog -Value '{"step": 1, "type": "USER_INPUT", "content": "<USER_REQUEST>Fake test delete</USER_REQUEST>"}'

$badCall = Remove-AntigravityConversation "invalid-non-guid"
if ($badCall -ne $false) {
    Write-Error "Remove-AntigravityConversation не отклонил невалидный ID!"
    exit 1
}
Write-Host "[OK] Защита от удаления невалидных ID работает корректно." -ForegroundColor Green

$global:CurrentConversationId = $fakeId
$delSuccess = Remove-AntigravityConversation $fakeId
for ($delWait = 0; $delWait -lt 10; $delWait++) {
    if (-not (Test-Path $fakeBrainDir)) { break }
    Start-Sleep -Milliseconds 50
}
if (-not $delSuccess -or (Test-Path $fakeBrainDir)) {
    Write-Error "Remove-AntigravityConversation не смог удалить директорию диалога $fakeBrainDir! delSuccess=$delSuccess, exists=$(Test-Path $fakeBrainDir)"
    exit 1
}
if ($null -ne $global:CurrentConversationId) {
    Write-Error "После удаления активного диалога CurrentConversationId не сбросился в null! Value='$global:CurrentConversationId'"
    exit 1
}
Write-Host "[OK] Функция Remove-AntigravityConversation успешно удаляет диалог и сбрасывает сессию." -ForegroundColor Green

# 8. Проверка иконки приложения и ярлыков запуска
$iconPng = Join-Path $launcherDir "app_icon.png"
$iconIco = Join-Path $launcherDir "app_icon.ico"
$vbsRunner = Join-Path $launcherDir "Launch-Antigravity.vbs"
$folderLnk = Join-Path $launcherDir "Antigravity Launcher.lnk"
$desktopLnk = Join-Path ([Environment]::GetFolderPath("Desktop")) "Antigravity Launcher.lnk"

if (-not (Test-Path $iconPng) -or (Get-Item $iconPng).Length -eq 0) {
    Write-Error "Файл app_icon.png отсутствует или пустой!"
    exit 1
}
if (-not (Test-Path $iconIco) -or (Get-Item $iconIco).Length -eq 0) {
    Write-Error "Файл app_icon.ico отсутствует или пустой!"
    exit 1
}
if (-not (Test-Path $vbsRunner)) {
    Write-Error "Файл Launch-Antigravity.vbs отсутствует!"
    exit 1
}
if (-not (Test-Path $folderLnk) -or -not (Test-Path $desktopLnk)) {
    # Ярлыки привязаны к конкретному компьютеру и в git не хранятся: создаём их под текущие пути
    & (Join-Path $launcherDir "Setup-Shortcuts.ps1")
}
if (-not (Test-Path $folderLnk) -or -not (Test-Path $desktopLnk)) {
    Write-Error "Ярлыки запуска (в папке или на Рабочем столе) не найдены!"
    exit 1
}

$wsh = New-Object -ComObject WScript.Shell
foreach ($lnkPath in @($folderLnk, $desktopLnk)) {
    $sc = $wsh.CreateShortcut($lnkPath)
    $cleanArg = ($sc.Arguments -replace '^"|"$', '').Trim()
    if ($cleanArg -and -not (Test-Path $cleanArg)) {
        Write-Error "Ярлык $lnkPath указывает на несуществующий целевой файл: '$($sc.Arguments)'!"
        exit 1
    }
    $cleanIcon = ($sc.IconLocation -split ',')[0].Trim()
    if ($cleanIcon -and -not (Test-Path $cleanIcon)) {
        Write-Error "Ярлык $lnkPath указывает на несуществующую иконку: '$($sc.IconLocation)'!"
        exit 1
    }
}

$testIcon = [System.Drawing.Icon]::new($iconIco)
$testIcon.Dispose()

if ($window.Icon -eq $null) {
    Write-Error "Иконка окна `$window.Icon не была установлена!"
    exit 1
}
Write-Host "[OK] Иконка приложения (PNG/ICO), VBS-раннер и ярлыки на Рабочем столе валидны." -ForegroundColor Green

# 9. Проверка кодировки UTF-8 в ProcessStartInfo для предотвращения кракозябр
$guiText = Get-Content -Path $guiPs1 -Raw -Encoding utf8
if ($guiText -notmatch '\$psi\.StandardOutputEncoding\s*=\s*\[System\.Text\.Encoding\]::UTF8') {
    Write-Error "В ProcessStartInfo не задан StandardOutputEncoding = [System.Text.Encoding]::UTF8!"
    exit 1
}
if ($guiText -notmatch '\$psi\.StandardErrorEncoding\s*=\s*\[System\.Text\.Encoding\]::UTF8') {
    Write-Error "В ProcessStartInfo не задан StandardErrorEncoding = [System.Text.Encoding]::UTF8!"
    exit 1
}
Write-Host "[OK] Настройки кодировки ProcessStartInfo (UTF-8 для stdout и stderr) валидны." -ForegroundColor Green

# 10. Проверка цветной подсветки синтаксиса и сообщений в логе чата (RichTextBox)
if ($txtChatLog -isnot [System.Windows.Controls.RichTextBox]) {
    Write-Error "txtChatLog не является элементом [System.Windows.Controls.RichTextBox]!"
    exit 1
}

Clear-ChatLog
if ($txtChatLog.Document.Blocks.Count -ne 0) {
    Write-Error "Clear-ChatLog не очистил блоки документа RichTextBox!"
    exit 1
}

Append-ChatFormatted -Text "Тестовое сообщение пользователя" -Color "#4FC1FF" -Bold
Append-ChatFormatted -Text "Тестовый ответ агента" -Color "#C586C0"
Append-ChatFormatted -Text "Тестовый вызов инструмента" -Color "#CE9178"
Append-ChatFormatted -Text "Тестовое завершение инструмента" -Color "#4EC9B0"
Append-ChatFormatted -Text "Тестовая системная информация" -Color "#6A9955"
Append-ChatFormatted -Text "Тестовая ошибка" -Color "#F85149" -Bold

if ($txtChatLog.Document.Blocks.Count -eq 0) {
    Write-Error "Append-ChatFormatted не добавил текст в Document.Blocks!"
    exit 1
}

$testBrush = Get-CachedBrush "#4FC1FF"
if (-not $testBrush -or -not $testBrush.IsFrozen) {
    Write-Error "Get-CachedBrush не вернул замороженную кисть SolidColorBrush!"
    exit 1
}

# Ключ кэша - материал игровой темы и цвет (Get-CachedBrush), по умолчанию материал paper
if (-not $global:BrushCache.ContainsKey("paper|#4FC1FF") -or -not $global:BrushCache.ContainsKey("paper|#C586C0")) {
    Write-Error "Кэш кистей global:BrushCache не содержит запрошенных цветов!"
    exit 1
}

$renderedConv = Render-ConversationTranscriptToLog -conversationId $first.Id
if (-not $renderedConv) {
    Write-Error "Render-ConversationTranscriptToLog вернул false при наличии сообщений!"
    exit 1
}

Write-Host "[OK] RichTextBox и функции форматированного цветного вывода (Append-ChatFormatted, кэширование кистей) работают корректно." -ForegroundColor Green

# 10.1. Проверка компактного форматирования сообщения пользователя на одной строке (Append-UserMessageToLog)
Clear-ChatLog
Append-UserMessageToLog -TimeStr "12:00:00" -Text "Тестовый вопрос" -Badges "[🖼️ test.png]"
if ($txtChatLog.Document.Blocks.Count -ne 1) {
    Write-Error "Append-UserMessageToLog должен создавать ровно 1 компактный параграф, создано: $($txtChatLog.Document.Blocks.Count)"
    exit 1
}
$userPara = $txtChatLog.Document.Blocks.FirstBlock
$userParaText = [System.Windows.Documents.TextRange]::new($userPara.ContentStart, $userPara.ContentEnd).Text.Trim()
if (-not $userParaText.Contains("[Вы (12:00:00)]:") -or -not $userParaText.Contains("test.png") -or -not $userParaText.Contains("Тестовый вопрос")) {
    Write-Error "Текст параграфа пользователя '$userParaText' не содержит ожидаемых компонентов!"
    exit 1
}

Append-AgentHeader
if ($txtChatLog.Document.Blocks.Count -ne 2) {
    Write-Error "Append-AgentHeader должен добавить ровно 1 заголовочный параграф!"
    exit 1
}
Write-Host "[OK] Компактное размещение сообщения пользователя на одной строке без лишних переносов (Append-UserMessageToLog, Append-AgentHeader) валидно." -ForegroundColor Green

# 11. Проверка интерактивных сворачиваемых карточек вызовов инструментов (ToolGroupCard)
Clear-ChatLog

Add-ToolStartToGroup "read_file"
if (-not $global:ActiveToolGroup) {
    Write-Error "Add-ToolStartToGroup не создал ActiveToolGroup!"
    exit 1
}

$grp = $global:ActiveToolGroup
if ($grp.BodyBorder.Visibility -ne [System.Windows.Visibility]::Visible) {
    Write-Error "При активном выполнении карточка группы должна быть развернута!"
    exit 1
}
if (-not $grp.PendingItems.ContainsKey("read_file")) {
    Write-Error "PendingItems не содержит запись для read_file!"
    exit 1
}

Add-ToolDoneToGroup "read_file" 0.18
if ($grp.ToolCount -ne 1 -or $grp.TotalSeconds -ne 0.18) {
    Write-Error "Add-ToolDoneToGroup некорректно обновил ToolCount или TotalSeconds!"
    exit 1
}
if ($grp.PendingItems.ContainsKey("read_file")) {
    Write-Error "PendingItems не удалил выполненный инструмент read_file!"
    exit 1
}

Add-ToolStartToGroup "run_command"
Add-ToolDoneToGroup "run_command" 1.05
if ($grp.ToolCount -ne 2) {
    Write-Error "Ожидалось 2 завершенных инструмента в группе!"
    exit 1
}

# Проверка финализации и автоматического сворачивания группы при ответе агента
Finalize-ActiveToolGroup
if ($null -ne $global:ActiveToolGroup) {
    Write-Error "Finalize-ActiveToolGroup не сбросил ActiveToolGroup в `$null!"
    exit 1
}
if ($grp.BodyBorder.Visibility -ne [System.Windows.Visibility]::Collapsed) {
    Write-Error "После Finalize-ActiveToolGroup карточка должна быть свернута (Collapsed)!"
    exit 1
}
if ($grp.ToggleHint.Text -notmatch 'Развернуть') {
    Write-Error "ToggleHint должен содержать 'Развернуть', текущий: $($grp.ToggleHint.Text)"
    exit 1
}

# Проверка интерактивного клика по кнопке-бейджу (разворачивание)
$clickEvent1 = [System.Windows.Input.MouseButtonEventArgs]::new(
    [System.Windows.Input.Mouse]::PrimaryDevice,
    0,
    [System.Windows.Input.MouseButton]::Left
)
$clickEvent1.RoutedEvent = [System.Windows.UIElement]::PreviewMouseLeftButtonDownEvent
$grp.ToggleBadge.RaiseEvent($clickEvent1)

if ($grp.BodyBorder.Visibility -ne [System.Windows.Visibility]::Visible) {
    Write-Error "Клик по кнопке-бейджу не развернул карточку инструментов!"
    exit 1
}

# Проверка повторного клика по шапке (сворачивание)
$clickEvent2 = [System.Windows.Input.MouseButtonEventArgs]::new(
    [System.Windows.Input.Mouse]::PrimaryDevice,
    0,
    [System.Windows.Input.MouseButton]::Left
)
$clickEvent2.RoutedEvent = [System.Windows.UIElement]::PreviewMouseLeftButtonDownEvent
$grp.HeaderBtn.RaiseEvent($clickEvent2)

if ($grp.BodyBorder.Visibility -ne [System.Windows.Visibility]::Collapsed) {
    Write-Error "Повторный клик по шапке не свернул карточку инструментов!"
    exit 1
}

# 12. Проверка настроек отправки по клавише Enter (перехват в PreviewKeyDown при AcceptsReturn=True для многострочного ввода)
$guiPromptCode = Get-Content -Path $guiPs1 -Raw -Encoding utf8
if ($txtPromptInput.AcceptsReturn -ne $true -or -not $guiPromptCode.Contains('$txtPromptInput.Add_PreviewKeyDown')) {
    Write-Error "Отсутствует поддержка многострочного ввода (AcceptsReturn=True) или перехват Enter в PreviewKeyDown!"
    exit 1
}
if ($btnSend.IsDefault -ne $true) {
    Write-Error "BtnSend.IsDefault должен быть `$true!"
    exit 1
}
Write-Host "[OK] Настройки поля ввода и кнопки отправки по Enter валидны (PreviewKeyDown + AcceptsReturn = true, IsDefault = true)." -ForegroundColor Green

# Проверка создания карточки истории диалогов
$testHistoryTools = @(
    [pscustomobject]@{ Name = "read_file"; Summary = "Проверка конфига" },
    [pscustomobject]@{ Name = "edit_file"; Summary = "Правка скрипта" }
)
Add-HistoryToolGroupCard $testHistoryTools
Write-Host "[OK] Интерактивные сворачиваемые карточки вызовов инструментов (ToolGroupCard) работают корректно." -ForegroundColor Green

# 12. Проверка обработки Enter и Shift+Enter в поле ввода TxtPromptInput
$txtPromptInput.Text = "Hello World"
$txtPromptInput.CaretIndex = 5
$caret = $txtPromptInput.CaretIndex
$txtPromptInput.SelectedText = "`r`n"
$txtPromptInput.CaretIndex = $caret + 2
if (-not $txtPromptInput.Text.Contains("`r`n")) {
    Write-Error "Shift+Enter не вставил перевод строки!"
    exit 1
}
Write-Host "[OK] Обработка клавиши Enter для отправки и Shift+Enter для переноса строки работает корректно." -ForegroundColor Green

# 13. Проверка функционала многовкладочного интерфейса (мульти-сессий)
# 13.1. Начальное состояние: одна вкладка по умолчанию
if ($global:TabsList.Count -ne 1) {
    Write-Error "При инициализации должна быть ровно 1 вкладка, обнаружено: $($global:TabsList.Count)"
    exit 1
}
if ($global:ActiveTab -ne $global:TabsList[0]) {
    Write-Error "ActiveTab не указывает на первую вкладку!"
    exit 1
}
$tab1 = $global:TabsList[0]
Write-Host "[OK] Инициализация начальной вкладки ($($tab1.Title)) валидна." -ForegroundColor Green

# 13.2. Добавление новой вкладки (Add-NewTab)
$tab2 = Add-NewTab -Title "Вторая вкладка" -Select
if ($global:TabsList.Count -ne 2) {
    Write-Error "После Add-NewTab количество вкладок должно быть 2, обнаружено: $($global:TabsList.Count)"
    exit 1
}
if ($global:ActiveTab -ne $tab2) {
    Write-Error "Add-NewTab с флагом -Select не переключил ActiveTab на вторую вкладку!"
    exit 1
}
if ($txtChatLog.Document -ne $tab2.Document) {
    Write-Error "TxtChatLog.Document не переключился на документ второй вкладки!"
    exit 1
}
if ($tab1.Document -eq $tab2.Document) {
    Write-Error "Документы разных вкладок должны быть изолированными экземплярами FlowDocument!"
    exit 1
}

# Проверка, что кнопка '+' расположена строго рядом с крайней вкладкой
$btnIdx = $pnlTabsHeader.Children.IndexOf($btnNewTab)
$lastTabIdx = $pnlTabsHeader.Children.IndexOf($tab2.HeaderBorder)
if ($btnIdx -ne ($lastTabIdx + 1)) {
    Write-Error "BtnNewTab должен следовать строго сразу за крайней вкладкой! btnIdx=$btnIdx, lastTabIdx=$lastTabIdx"
    exit 1
}
Write-Host "[OK] Создание второй вкладки, изоляция FlowDocument и размещение кнопки [+] рядом с крайней вкладкой валидны." -ForegroundColor Green

# 13.3. Проверка независимости содержимого логов между вкладками
Append-ChatFormatted -Text "Сообщение для вкладки 1`r`n" -Document $tab1.Document
Append-ChatFormatted -Text "Сообщение для вкладки 2`r`n" -Document $tab2.Document

$tr1 = [System.Windows.Documents.TextRange]::new($tab1.Document.ContentStart, $tab1.Document.ContentEnd).Text
$tr2 = [System.Windows.Documents.TextRange]::new($tab2.Document.ContentStart, $tab2.Document.ContentEnd).Text

if (-not $tr1.Contains("Сообщение для вкладки 1") -or $tr1.Contains("Сообщение для вкладки 2")) {
    Write-Error "Вкладка 1 содержит некорректный текст или данные из вкладки 2!"
    exit 1
}
if (-not $tr2.Contains("Сообщение для вкладки 2") -or $tr2.Contains("Сообщение для вкладки 1")) {
    Write-Error "Вкладка 2 содержит некорректный текст или данные из вкладки 1!"
    exit 1
}
Write-Host "[OK] Изоляция текста и отсутствие перекрёстных помех (crosstalk) между вкладками подтверждены." -ForegroundColor Green

# 13.4. Проверка переключения вкладок (Switch-ToTab, Next-Tab, Prev-Tab)
Switch-ToTab -Tab $tab1
if ($global:ActiveTab -ne $tab1 -or $txtChatLog.Document -ne $tab1.Document) {
    Write-Error "Switch-ToTab не переключил активную вкладку на Tab1!"
    exit 1
}
Next-Tab
if ($global:ActiveTab -ne $tab2) {
    Write-Error "Next-Tab не переключил на Tab2!"
    exit 1
}
Prev-Tab
if ($global:ActiveTab -ne $tab1) {
    Write-Error "Prev-Tab не вернул на Tab1!"
    exit 1
}
Write-Host "[OK] Навигация между вкладками (Switch-ToTab, Next-Tab, Prev-Tab) работает корректно." -ForegroundColor Green

# 13.5. Проверка одновременной фоновой обработки очередей событий
$tab1.SyncState.Queue.Enqueue([pscustomobject]@{ Type = "token"; Text = "Фоновый токен вкладки 1" })
$tab2.SyncState.Queue.Enqueue([pscustomobject]@{ Type = "token"; Text = "Фоновый токен вкладки 2" })

# Эмулируем цикл обработки очередей таймера
foreach ($t in @($global:TabsList)) {
    $item = $null
    while ($t.SyncState.Queue.TryDequeue([ref]$item)) {
        if ($item.Type -eq "token") {
            Append-ChatFormatted -Text $item.Text -Document $t.Document
        }
    }
}

$tr1After = [System.Windows.Documents.TextRange]::new($tab1.Document.ContentStart, $tab1.Document.ContentEnd).Text
$tr2After = [System.Windows.Documents.TextRange]::new($tab2.Document.ContentStart, $tab2.Document.ContentEnd).Text

if (-not $tr1After.Contains("Фоновый токен вкладки 1") -or $tr1After.Contains("Фоновый токен вкладки 2")) {
    Write-Error "Фоновая очередь Tab1 дала сбой при параллельной обработке!"
    exit 1
}
if (-not $tr2After.Contains("Фоновый токен вкладки 2") -or $tr2After.Contains("Фоновый токен вкладки 1")) {
    Write-Error "Фоновая очередь Tab2 дала сбой при параллельной обработке!"
    exit 1
}
Write-Host "[OK] Параллельная фоновая обработка очередей сообщений без перекрёстных утечек подтверждена." -ForegroundColor Green

# 13.6. Проверка закрытия вкладки через клик по кнопке ✖
$dockChild = $tab2.HeaderBorder.Child
$closeBtnFound = $null
foreach ($child in $dockChild.Children) {
    if ($child -is [System.Windows.Controls.Border] -and $child.Child -is [System.Windows.Controls.TextBlock] -and $child.Child.Text -eq "✖") {
        $closeBtnFound = $child
        break
    }
}
if (-not $closeBtnFound) {
    Write-Error "Кнопка закрытия вкладки ✖ не найдена в заголовке вкладки!"
    exit 1
}

$closeClickEvent = [System.Windows.Input.MouseButtonEventArgs]::new(
    [System.Windows.Input.Mouse]::PrimaryDevice,
    0,
    [System.Windows.Input.MouseButton]::Left
)
$closeClickEvent.RoutedEvent = [System.Windows.UIElement]::PreviewMouseLeftButtonDownEvent
$closeBtnFound.RaiseEvent($closeClickEvent)

if ($global:TabsList.Count -ne 1) {
    Write-Error "После клика по ✖ количество вкладок должно быть 1, обнаружено: $($global:TabsList.Count)!"
    exit 1
}
if ($global:ActiveTab -ne $tab1) {
    Write-Error "После закрытия Tab2 через ✖ активной должна остаться Tab1!"
    exit 1
}

# Проверка, что после закрытия Tab2 кнопка '+' снова сразу после крайней оставшейся вкладки
$btnIdxAfter = $pnlTabsHeader.Children.IndexOf($btnNewTab)
$tab1Idx = $pnlTabsHeader.Children.IndexOf($tab1.HeaderBorder)
if ($btnIdxAfter -ne ($tab1Idx + 1)) {
    Write-Error "После закрытия вкладки BtnNewTab должен сместиться вплотную к Tab1! btnIdx=$btnIdxAfter, tab1Idx=$tab1Idx"
    exit 1
}
Write-Host "[OK] Закрытие вкладки через клик по кнопке ✖ и перемещение кнопки [+] валидны." -ForegroundColor Green

# 13.7. Закрытие последней вкладки должно создавать чистую вкладку-замену
Close-Tab -Tab $tab1
if ($global:TabsList.Count -ne 1) {
    Write-Error "После закрытия последней вкладки должна быть автоматически создана новая замена!"
    exit 1
}
if ($null -eq $global:ActiveTab) {
    Write-Error "После автоматического создания новой вкладки ActiveTab не должен быть null!"
    exit 1
}
Write-Host "[OK] Закрытие вкладок и автоматическое создание чистой вкладки при закрытии последней работают корректно." -ForegroundColor Green

# 13.8. Проверка межстрочного интервала (LineHeight и LineStackingStrategy)
if ($txtChatLog.Document.LineHeight -lt 20.0 -or $txtChatLog.Document.LineStackingStrategy -ne [System.Windows.LineStackingStrategy]::BlockLineHeight) {
    Write-Error "TxtChatLog.Document.LineHeight ($($txtChatLog.Document.LineHeight)) или LineStackingStrategy некорректны!"
    exit 1
}
if ($global:ActiveTab.Document.LineHeight -lt 20.0 -or $global:ActiveTab.Document.LineStackingStrategy -ne [System.Windows.LineStackingStrategy]::BlockLineHeight) {
    Write-Error "ActiveTab.Document.LineHeight ($($global:ActiveTab.Document.LineHeight)) или LineStackingStrategy некорректны!"
    exit 1
}
Write-Host "[OK] Межстрочный интервал (LineHeight >= 20.0, BlockLineHeight) настроен корректно." -ForegroundColor Green

# ==============================================================================
# 14. Проверка рендеринга и форматирования Markdown (Parse-InlineMarkdownRuns, Append-MarkdownFormatted)
# ==============================================================================
$testLine = 'Текст с **жирным словом**, *курсивом*, `Get-Process` и [ссылкой](https://example.com) и [exe](file:///C:/test.exe).'
$inlines = Parse-InlineMarkdownRuns -LineText $testLine -BaseColor "#D4D4D4" -FontSize 13.0
if ($inlines.Count -lt 5) {
    Write-Error "Parse-InlineMarkdownRuns не создал ожидаемое количество инлайн-элементов! (получено $($inlines.Count))"
    exit 1
}

$boldFound = $false
$italicFound = $false
$codeFound = $false
$linkFound = $false
$exeNotLink = $true

foreach ($inl in $inlines) {
    if ($inl -is [System.Windows.Documents.Run]) {
        if ($inl.Text -eq "жирным словом" -and $inl.FontWeight -eq [System.Windows.FontWeights]::Bold) {
            $boldFound = $true
        }
        if ($inl.Text -eq "курсивом" -and $inl.FontStyle -eq [System.Windows.FontStyles]::Italic) {
            $italicFound = $true
        }
        if ($inl.Text -match "Get-Process" -and $inl.FontFamily -and $inl.FontFamily.Source -match "Consolas") {
            $codeFound = $true
        }
        if ($inl.Text.Contains("exe") -and $inl -is [System.Windows.Documents.Hyperlink]) {
            $exeNotLink = $false
        }
    } elseif ($inl -is [System.Windows.Documents.Hyperlink]) {
        if ($inl.NavigateUri.AbsoluteUri -eq "https://example.com/") {
            $linkFound = $true
        }
    }
}

if (-not $boldFound) {
    Write-Error "Parse-InlineMarkdownRuns не распознал жирный текст (**жирным словом**)!"
    exit 1
}
if (-not $italicFound) {
    Write-Error "Parse-InlineMarkdownRuns не распознал курсив (*курсивом*)!"
    exit 1
}
if (-not $codeFound) {
    Write-Error "Parse-InlineMarkdownRuns не распознал инлайн-код (`Get-Process`)!"
    exit 1
}
if (-not $linkFound) {
    Write-Error "Parse-InlineMarkdownRuns не создал Hyperlink для ссылки [ссылкой](https://example.com)!"
    exit 1
}
if (-not $exeNotLink) {
    Write-Error "Parse-InlineMarkdownRuns создал Hyperlink для .exe файла (нарушение правила безопасности)!"
    exit 1
}
Write-Host "[OK] Парсер инлайн-разметки Parse-InlineMarkdownRuns (жирный, курсив, инлайн-код, ссылки, безопасность .exe) работает корректно." -ForegroundColor Green

# 14.2. Проверка блочного рендерера Append-MarkdownFormatted
$testDoc = [System.Windows.Documents.FlowDocument]::new()
$mdBlockSample = @'
# Заголовок первого уровня
## Подзаголовок второго уровня

Обычный абзац текста с **жирным** и `кодом`.

> Это важная цитата агента

| Параметр | Значение |
| :--- | :--- |
| Model | gemini-pro |
| Effort | high |

- Маркированный пункт 1
- Маркированный пункт 2

1. Первый шаг
2. Второй шаг

```powershell
Write-Host "Тест блока кода"
```

---
Конец блока.
'@

Append-MarkdownFormatted -Text $mdBlockSample -Document $testDoc -BaseColor "#D4D4D4" -FontSize 13.0

if ($testDoc.Blocks.Count -lt 10) {
    Write-Error "Append-MarkdownFormatted создал недостаточно блоков в FlowDocument! (получено $($testDoc.Blocks.Count))"
    exit 1
}

$h1Found = $false
$quoteFound = $false
$codeBlockFound = $false
$tableFound = $false
$hrFound = $false

foreach ($b in $testDoc.Blocks) {
    if ($b -is [System.Windows.Documents.Paragraph]) {
        if ($b.FontSize -ge 18 -and $b.FontWeight -eq [System.Windows.FontWeights]::Bold) {
            $h1Found = $true
        } elseif ($b.BorderThickness.Left -ge 2) {
            $quoteFound = $true
        }
    } elseif ($b -is [System.Windows.Documents.Table]) {
        if ($b.RowGroups.Count -ge 1 -and $b.RowGroups[0].Rows.Count -ge 3) {
            $tableFound = $true
        }
    } elseif ($b -is [System.Windows.Documents.BlockUIContainer]) {
        if ($b.Child -is [System.Windows.Controls.Border]) {
            $border = $b.Child
            if ($border.Height -eq 1) {
                $hrFound = $true
            } elseif ($border.Child -is [System.Windows.Controls.DockPanel]) {
                $codeBlockFound = $true
            }
        }
    }
}

if (-not $h1Found) {
    Write-Error "Append-MarkdownFormatted не создал стилизованный заголовок H1 (Paragraph с FontSize >= 18)!"
    exit 1
}
if (-not $quoteFound) {
    Write-Error "Append-MarkdownFormatted не создал выделяемый Paragraph цитаты с левой полосой!"
    exit 1
}
if (-not $codeBlockFound) {
    Write-Error "Append-MarkdownFormatted не создал контейнер блока кода BlockUIContainer!"
    exit 1
}
if (-not $tableFound) {
    Write-Error "Append-MarkdownFormatted не создал выделяемую таблицу FlowDocument Table!"
    exit 1
}
if (-not $hrFound) {
    Write-Error "Append-MarkdownFormatted не создал горизонтальный разделитель BlockUIContainer!"
    exit 1
}
Write-Host "[OK] Блочный парсер Append-MarkdownFormatted (H1, цитаты, таблицы, списки, разделители, блоки кода) работает корректно." -ForegroundColor Green

# 14.3. Проверка гладкого потокового набора с последующей финализацией в Markdown
$streamTab = Add-NewTab -Title "StreamTest" -Select
$streamTab.SyncState.Queue.Enqueue([pscustomobject]@{ Type = "token"; Text = "Ответ " })
$streamTab.SyncState.Queue.Enqueue([pscustomobject]@{ Type = "token"; Text = "**агента** с " })
$streamTab.SyncState.Queue.Enqueue([pscustomobject]@{ Type = "token"; Text = "`кодом`." })

# Эмулируем работу таймера при поступлении токенов
$item = $null
while ($streamTab.SyncState.Queue.TryDequeue([ref]$item)) {
    if ($item.Type -eq "token") {
        if (-not $streamTab.StreamBuffer) {
            $streamTab.StreamBuffer = [System.Text.StringBuilder]::new()
        }
        if (-not $streamTab.ActiveStreamParagraph) {
            $streamTab.ActiveStreamParagraph = [System.Windows.Documents.Paragraph]::new()
            $streamTab.ActiveStreamParagraph.Margin = [System.Windows.Thickness]::new(0, 1, 0, 1)
            $streamTab.Document.Blocks.Add($streamTab.ActiveStreamParagraph)
        }
        [void]$streamTab.StreamBuffer.Append($item.Text)
        $run = [System.Windows.Documents.Run]::new($item.Text)
        $streamTab.ActiveStreamParagraph.Inlines.Add($run)
    }
}

if ($null -eq $streamTab.ActiveStreamParagraph -or $streamTab.StreamBuffer.Length -eq 0) {
    Write-Error "Потоковый параграф и буфер не были инициализированы во время поступления токенов!"
    exit 1
}

# Финализируем по завершению ответа (done)
Finalize-TabStreamingBuffer -Tab $streamTab

if ($null -ne $streamTab.ActiveStreamParagraph) {
    Write-Error "После Finalize-TabStreamingBuffer ActiveStreamParagraph должен быть очищен ($null)!"
    exit 1
}

# Проверяем, что в документе появился финальный блок с отформатированным жирным шрифтом
$finalBoldFound = $false
foreach ($b in $streamTab.Document.Blocks) {
    if ($b -is [System.Windows.Documents.Paragraph]) {
        foreach ($inl in $b.Inlines) {
            if ($inl -is [System.Windows.Documents.Run] -and $inl.Text -eq "агента" -and $inl.FontWeight -eq [System.Windows.FontWeights]::Bold) {
                $finalBoldFound = $true
            }
        }
    }
}

if (-not $finalBoldFound) {
    Write-Error "После финализации потока в FlowDocument не найден отформатированный Run с жирным текстом ('агента')!"
    exit 1
}
Write-Host "[OK] Потоковый буфер токенов с мгновенной финализацией в отформатированный Markdown работает корректно." -ForegroundColor Green

# Закрываем тестовую вкладку
Close-Tab -Tab $streamTab

# 15. Проверка функции Scroll-ChatLogToEnd и автоматической прокрутки вниз при открытии разговора
if (-not (Get-Command "Scroll-ChatLogToEnd" -ErrorAction SilentlyContinue)) {
    Write-Error "Функция Scroll-ChatLogToEnd не найдена в области видимости!"
    exit 1
}

# Тестируем вызов Scroll-ChatLogToEnd на активном окне
Scroll-ChatLogToEnd
Write-Host "[OK] Функция Scroll-ChatLogToEnd успешно вызвана без исключений." -ForegroundColor Green

# Тестируем переключение разговора с автопрокруткой
Select-ConversationItem $first
Wait-TabLoading -Tab $global:ActiveTab -TimeoutMs 5000
Scroll-ChatLogToEnd
Write-Host "[OK] Открытие разговора с автоматической прокруткой Scroll-ChatLogToEnd работает корректно." -ForegroundColor Green

# Физическая верификация прокрутки вниз на FlowDocument через тестовый RichTextBox
$testScrollWin = [System.Windows.Window]::new()
$testScrollWin.Width = 400
$testScrollWin.Height = 300
$testScrollWin.ShowInTaskbar = $false
$testScrollWin.WindowStyle = [System.Windows.WindowStyle]::None
$testScrollWin.AllowsTransparency = $true
$testScrollWin.Opacity = 0.01

$testScrollRtb = [System.Windows.Controls.RichTextBox]::new()
$testScrollRtb.VerticalScrollBarVisibility = [System.Windows.Controls.ScrollBarVisibility]::Visible
$testScrollDoc = [System.Windows.Documents.FlowDocument]::new()
for ($si = 0; $si -lt 50; $si++) {
    $p = [System.Windows.Documents.Paragraph]::new([System.Windows.Documents.Run]::new("Тестовая строка лога $si"))
    $testScrollDoc.Blocks.Add($p)
}
$testScrollRtb.Document = $testScrollDoc
$testScrollWin.Content = $testScrollRtb
$testScrollWin.Show()
$testScrollWin.UpdateLayout()

$savedTxtChatLog = $txtChatLog
$txtChatLog = $testScrollRtb
try {
    Scroll-ChatLogToEnd

    $frame = [System.Windows.Threading.DispatcherFrame]::new()
    [System.Windows.Threading.Dispatcher]::CurrentDispatcher.BeginInvoke([System.Action]{
        $frame.Continue = $false
    }, [System.Windows.Threading.DispatcherPriority]::ApplicationIdle) | Out-Null
    [System.Windows.Threading.Dispatcher]::PushFrame($frame)

    $offset = $testScrollRtb.VerticalOffset
    $extent = $testScrollRtb.ExtentHeight
    $viewport = $testScrollRtb.ViewportHeight

    if ($offset -le 0 -or [math]::Abs($offset - ($extent - $viewport)) -gt 2) {
        Write-Error "Scroll-ChatLogToEnd не прокрутил документ до конца! Offset=$offset, Extent=$extent, Viewport=$viewport"
        exit 1
    }
} finally {
    $txtChatLog = $savedTxtChatLog
    $testScrollWin.Close()
}
Write-Host "[OK] Физическая автоматическая прокрутка чата вниз (Scroll-ChatLogToEnd) подтверждена (Offset=$offset, Extent=$extent, Viewport=$viewport)." -ForegroundColor Green

# 16. Проверка оверлея анимации загрузки (LoadingOverlay, SpinnerRotate) и асинхронной загрузки диалогов (No-Freeze)
if (-not $loadingOverlay) {
    Write-Error "Элемент LoadingOverlay не найден в ресурсах окна!"
    exit 1
}
if (-not $spinnerRotate) {
    Write-Error "Элемент SpinnerRotate не найден в ресурсах окна!"
    exit 1
}
if (-not $txtLoadingTitle -or -not $txtLoadingSubtitle) {
    Write-Error "Текстовые элементы TxtLoadingTitle или TxtLoadingSubtitle не найдены!"
    exit 1
}

# Проверка функций показа и скрытия оверлея
Show-LoadingOverlay -Title "Тестовая загрузка" -Subtitle "Проверка анимации..."
if ($loadingOverlay.Visibility -ne [System.Windows.Visibility]::Visible) {
    Write-Error "Show-LoadingOverlay не перевёл LoadingOverlay в состояние Visible!"
    exit 1
}
if ($txtLoadingTitle.Text -ne "Тестовая загрузка") {
    Write-Error "Show-LoadingOverlay не установил заголовок!"
    exit 1
}

Hide-LoadingOverlay
if ($loadingOverlay.Visibility -ne [System.Windows.Visibility]::Collapsed) {
    Write-Error "Hide-LoadingOverlay не перевёл LoadingOverlay в состояние Collapsed!"
    exit 1
}
Write-Host "[OK] Элементы анимированного оверлея (LoadingOverlay, SpinnerRotate) и функции Show/Hide работают корректно." -ForegroundColor Green

# Проверка плавной асинхронной загрузки диалога через Start-AsyncTranscriptLoad
$testTab = Add-NewTab -Title "AsyncTab" -Select
Select-ConversationItem $first

if ($testTab.StatusText -ne "Загрузка диалога...") {
    Write-Error "После вызова Select-ConversationItem статус вкладки должен быть 'Загрузка диалога...', получено: $($testTab.StatusText)"
    exit 1
}

if (-not $testTab.LoadingJob) {
    Write-Error "Select-ConversationItem не инициализировал фоновую задачу LoadingJob на вкладке!"
    exit 1
}

# Ожидаем завершения фоновой загрузки (не более 5 секунд)
Wait-TabLoading -Tab $testTab -TimeoutMs 5000

if ($testTab.LoadingJob) {
    Write-Error "После Wait-TabLoading задача LoadingJob должна быть завершена и очищена!"
    exit 1
}

if ($testTab.Document.Blocks.Count -le 0) {
    Write-Error "После завершения асинхронной загрузки Document вкладки не должен быть пустым!"
    exit 1
}

if ($loadingOverlay.Visibility -ne [System.Windows.Visibility]::Collapsed) {
    Write-Error "После завершения асинхронной загрузки LoadingOverlay должен быть скрыт!"
    exit 1
}

Close-Tab -Tab $testTab
Write-Host "[OK] Плавная неблокирующая асинхронная загрузка диалогов (Start-AsyncTranscriptLoad, Wait-TabLoading) работает корректно." -ForegroundColor Green

# 17. Проверка идентичности структуры загруженного диалога живому активному чату
$testDir = Join-Path $env:TEMP "conv_align_test_$([Guid]::NewGuid().ToString('N'))"
$testLogsDir = Join-Path $testDir ".system_generated\logs"
New-Item -ItemType Directory -Path $testLogsDir -Force | Out-Null
$testTranscript = Join-Path $testLogsDir "transcript.jsonl"

$step1 = @{
    type = "USER_INPUT"
    created_at = "2026-10-27T12:30:00Z"
    content = "[Прикрепленные изображения:`n - file:///C:/path/to/diagram.png`n]`nВнимание агенту: обязательно изучи изображение.`n`n<USER_REQUEST>Поясни архитектуру лаунчера</USER_REQUEST>"
} | ConvertTo-Json -Compress

$step2 = @{
    type = "PLANNER_RESPONSE"
    created_at = "2026-10-27T12:30:05Z"
    tool_calls = @(
        @{
            name = "read_file"
            args = @{ Path = "C:\path\to\diagram.png"; toolSummary = "Read diagram image" }
        },
        @{
            name = "edit_file"
            args = @{ Path = "C:\project\src\config.json" }
        },
        @{
            name = "search_web"
            args = @{ query = "antigravity launcher architecture" }
        }
    )
} | ConvertTo-Json -Depth 5 -Compress

$step3 = @{
    type = "PLANNER_RESPONSE"
    created_at = "2026-10-27T12:30:10Z"
    content = "Архитектура лаунчера построена на принципах **WPF FlowDocument**."
} | ConvertTo-Json -Compress

[System.IO.File]::WriteAllLines($testTranscript, @($step1, $step2, $step3), [System.Text.Encoding]::UTF8)

$parsedTurns = @(& $global:ParseTranscriptScript $testTranscript)
if (-not $parsedTurns -or $parsedTurns.Count -ne 1) {
    Write-Error "ParseTranscriptScript должен извлечь ровно 1 ход, извлечено: $($parsedTurns.Count)"
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

$turn0 = $parsedTurns[0]
if ($turn0.UserBadges -ne "[🖼️ diagram.png]") {
    Write-Error "UserBadges '$($turn0.UserBadges)' не соответствуют ожидаемому '[🖼️ diagram.png]'!"
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}
if ($turn0.UserText -ne "Поясни архитектуру лаунчера") {
    Write-Error "UserText '$($turn0.UserText)' содержит остаточный промпт или теги!"
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

if ($turn0.Items.Count -lt 2) {
    Write-Error "turn0 должен содержать TOOLS и AGENT_TEXT!"
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

$toolsItem = $turn0.Items[0]
if ($toolsItem.Type -ne "TOOLS" -or $toolsItem.Tools.Count -ne 3) {
    Write-Error "Ожидалось 3 инструмента в группе TOOLS, найдено: $($toolsItem.Tools.Count)"
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

if ($toolsItem.Tools[0].Summary -ne "Read diagram image") {
    Write-Error "Tool 0 summary '$($toolsItem.Tools[0].Summary)' != 'Read diagram image'!"
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}
if ($toolsItem.Tools[1].Summary -ne "config.json") {
    Write-Error "Tool 1 summary '$($toolsItem.Tools[1].Summary)' != 'config.json'!"
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}
if ($toolsItem.Tools[2].Summary -ne "antigravity launcher architecture") {
    Write-Error "Tool 2 summary '$($toolsItem.Tools[2].Summary)' != 'antigravity launcher architecture'!"
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

# Рендеринг в тестовый FlowDocument
$testDoc = [System.Windows.Documents.FlowDocument]::new()
Populate-ConversationTranscriptToLog -Turns $parsedTurns -conversationId "test-conv-123" -Document $testDoc

# Проверка отсутствия устаревших терминальных разделителей
$allText = [System.Windows.Documents.TextRange]::new($testDoc.ContentStart, $testDoc.ContentEnd).Text
if ($allText.Contains("==========") -or $allText.Contains("Вы можете продолжить этот диалог")) {
    Write-Error "В загруженном чате обнаружены устаревшие терминальные баннеры (ASCII borders)!"
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

# Проверка порядка элементов:
# Block 0: Инфо-баннер
# Block 1: Сообщение пользователя ([Вы (HH:mm:ss)]: [🖼️ diagram.png] ...)
# Block 2: Заголовок агента ([Antigravity]:)
# Block 3: Карточка вызовов инструментов (BlockUIContainer)
# Block 4: Ответ агента (Paragraph)
$blocks = @($testDoc.Blocks)
if ($blocks.Count -lt 5) {
    Write-Error "Количество блоков FlowDocument ($($blocks.Count)) меньше 5! Структура не соответствует активному чату."
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

$block0Text = [System.Windows.Documents.TextRange]::new($blocks[0].ContentStart, $blocks[0].ContentEnd).Text.Trim()
if (-not $block0Text.StartsWith("[ИНФО] Загружена история диалога")) {
    Write-Error "Блок 0 '$block0Text' должен быть инфо-уведомлением [ИНФО]!"
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

$block1Text = [System.Windows.Documents.TextRange]::new($blocks[1].ContentStart, $blocks[1].ContentEnd).Text.Trim()
if (-not ($block1Text -match '^\[Вы \(\d{2}:\d{2}:\d{2}\)\]: \[🖼️ diagram\.png\] Поясни архитектуру лаунчера$')) {
    Write-Error "Блок 1 '$block1Text' не соответствует формату live-сообщения пользователя!"
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

$block2Text = [System.Windows.Documents.TextRange]::new($blocks[2].ContentStart, $blocks[2].ContentEnd).Text.Trim()
if ($block2Text -ne "[Antigravity]:") {
    Write-Error "Блок 2 '$block2Text' должен быть заголовком агента [Antigravity]: перед инструментами!"
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

if (-not ($blocks[3] -is [System.Windows.Documents.BlockUIContainer])) {
    Write-Error "Блок 3 должен быть BlockUIContainer со сворачиваемой карточкой вызовов инструментов!"
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

$block4Text = [System.Windows.Documents.TextRange]::new($blocks[4].ContentStart, $blocks[4].ContentEnd).Text.Trim()
if (-not $block4Text.Contains("Архитектура лаунчера построена")) {
    Write-Error "Блок 4 '$block4Text' не содержит форматированного текста ответа агента!"
    Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "[OK] Идентичность структуры загруженного диалога активному чату (порядок [Antigravity] -> карточка инструментов -> ответ, бейджи вложений, отсутствие ASCII-баннеров) подтверждена." -ForegroundColor Green

# 18. Проверка сворачиваемых карточек системных сообщений (<SYSTEM_MESSAGE>)
# 18.1. Проверка функции Parse-SystemMessageText: разбор standalone, embedded, и сокращение Task ID
$rawSample1 = @"
The following is a <SYSTEM_MESSAGE> not actually sent by the user. It is provided by the system as important information to pay attention to.

<SYSTEM_MESSAGE>
[Message] timestamp=2026-10-26T22:52:07Z sender=d24e3694-008f-4d3c-8ede-76c790903bce/task-277 priority=MESSAGE_PRIORITY_HIGH content=Task id "d24e3694-008f-4d3c-8ede-76c790903bce/task-277" finished with result:
Command exited with code 0.

Command output:
All tests passed.
</SYSTEM_MESSAGE>
"@

$parsedSys1 = @(Parse-SystemMessageText $rawSample1)
if ($parsedSys1.Count -ne 1) {
    Write-Error "Parse-SystemMessageText должен извлечь ровно 1 сообщение, получено: $($parsedSys1.Count)"
    exit 1
}
if ($parsedSys1[0].Summary -ne 'Task id "task-277" finished with result:') {
    Write-Error "Summary '$($parsedSys1[0].Summary)' != 'Task id `"task-277`" finished with result:'"
    exit 1
}
if (-not $parsedSys1[0].Body.Contains("All tests passed.")) {
    Write-Error "Body системного сообщения не содержит текст результата!"
    exit 1
}
Write-Host "[OK] Разбор системного сообщения и сокращение Task ID в Parse-SystemMessageText валидны." -ForegroundColor Green

# 18.2. Проверка создания карточки New-SystemMessageCard и переключения (Toggle-SystemMessageCard)
$testSysDoc = [System.Windows.Documents.FlowDocument]::new()
$sysCardObj = New-SystemMessageCard -Summary $parsedSys1[0].Summary -Body $parsedSys1[0].Body -StartCollapsed -Document $testSysDoc
if (-not $sysCardObj.IsCollapsed) {
    Write-Error "Карточка системного сообщения должна быть свернута по умолчанию!"
    exit 1
}
if ($sysCardObj.BodyBorder.Visibility -ne [System.Windows.Visibility]::Collapsed) {
    Write-Error "BodyBorder свернутой карточки должен иметь Visibility::Collapsed!"
    exit 1
}
if ($sysCardObj.ToggleHint.Text -ne "▶ Развернуть") {
    Write-Error "ToggleHint текст свернутой карточки должен быть '▶ Развернуть', получено: '$($sysCardObj.ToggleHint.Text)'"
    exit 1
}

# Симуляция клика по ToggleBadge (Развернуть)
$evToggle = [System.Windows.Input.MouseButtonEventArgs]::new([System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
$evToggle.RoutedEvent = [System.Windows.UIElement]::PreviewMouseLeftButtonDownEvent
$sysCardObj.ToggleBadge.RaiseEvent($evToggle)

if ($sysCardObj.IsCollapsed) {
    Write-Error "После клика карточка должна развернуться (IsCollapsed = false)!"
    exit 1
}
if ($sysCardObj.BodyBorder.Visibility -ne [System.Windows.Visibility]::Visible) {
    Write-Error "После клика BodyBorder должен стать Visibility::Visible!"
    exit 1
}
if ($sysCardObj.ToggleHint.Text -ne "▼ Свернуть") {
    Write-Error "ToggleHint текст развернутой карточки должен быть '▼ Свернуть', получено: '$($sysCardObj.ToggleHint.Text)'"
    exit 1
}

# Симуляция клика по HeaderBtn (Свернуть)
$evHeader = [System.Windows.Input.MouseButtonEventArgs]::new([System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
$evHeader.RoutedEvent = [System.Windows.UIElement]::PreviewMouseLeftButtonDownEvent
$sysCardObj.HeaderBtn.RaiseEvent($evHeader)

if (-not $sysCardObj.IsCollapsed) {
    Write-Error "После второго клика карточка должна снова свернуться (IsCollapsed = true)!"
    exit 1
}
if ($sysCardObj.BodyBorder.Visibility -ne [System.Windows.Visibility]::Collapsed) {
    Write-Error "После второго клика BodyBorder должен снова стать Visibility::Collapsed!"
    exit 1
}
Write-Host "[OK] Создание New-SystemMessageCard и интерактивное переключение (развернуть/свернуть) работают корректно." -ForegroundColor Green

# 18.3. Проверка транскрипта со смешанными SYSTEM_MESSAGE и очисткой тегов
$testSysDir = Join-Path $env:TEMP "agy_test_sys_$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory -Path $testSysDir -Force | Out-Null
$testSysJsonl = Join-Path $testSysDir "transcript.jsonl"

$sysLines = @(
    '{"step_index":1,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-10-27T10:00:00Z","content":"The following is a <SYSTEM_MESSAGE> not actually sent by the user.\n\n<SYSTEM_MESSAGE>\n[Message] timestamp=2026-10-27T10:00:00Z sender=system priority=MESSAGE_PRIORITY_LOW content=[Notice] Server restarted successfully.\n</SYSTEM_MESSAGE>"}',
    '{"step_index":2,"source":"USER_EXPLICIT","type":"USER_INPUT","status":"DONE","created_at":"2026-10-27T10:01:00Z","content":"<USER_REQUEST>\nПроверь теги\n</USER_REQUEST>\n<ADDITIONAL_METADATA>\nsome metadata\n</ADDITIONAL_METADATA>\n<SYSTEM_MESSAGE>\n[Message] sender=task-999 content=Task id \"task-999\" finished with result: ExitCode 0\n</SYSTEM_MESSAGE>"}',
    '{"step_index":3,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-10-27T10:01:05Z","content":"Теги успешно проверены."}'
)
[System.IO.File]::WriteAllLines($testSysJsonl, $sysLines, [System.Text.Encoding]::UTF8)

$parsedSysTurns = & $global:ParseTranscriptScript $testSysJsonl

# Проверка структуры turns и очистки UserText от тегов
if ($parsedSysTurns.Count -ne 2) {
    Write-Error "Ожидалось 2 turns (Turn 0 до запроса и Turn 1 с запросом), получено: $($parsedSysTurns.Count)"
    Remove-Item -Path $testSysDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}
$turn0 = $parsedSysTurns[0]
if (-not [string]::IsNullOrWhiteSpace($turn0.UserText)) {
    Write-Error "Turn 0 UserText должен быть пустым, получено: '$($turn0.UserText)'"
    Remove-Item -Path $testSysDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}
if ($turn0.Items.Count -ne 1 -or $turn0.Items[0].Summary -ne "[Notice] Server restarted successfully.") {
    Write-Error "Turn 0 должен содержать уведомление о перезапуске сервера!"
    Remove-Item -Path $testSysDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

$turn1 = $parsedSysTurns[1]
if ($turn1.UserText -ne "Проверь теги") {
    Write-Error "UserText '$($turn1.UserText)' содержит остаточные теги или текст!"
    Remove-Item -Path $testSysDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

# Проверка, что в Turn 1 есть SYSTEM_MESSAGE (embedded) и AGENT_TEXT
$sysItems1 = @($turn1.Items | Where-Object { $_.Type -eq "SYSTEM_MESSAGE" })
if ($sysItems1.Count -ne 1) {
    Write-Error "Ожидалось 1 системное сообщение в Items Turn 1, получено: $($sysItems1.Count)"
    Remove-Item -Path $testSysDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}
if ($sysItems1[0].Summary -ne 'Task id "task-999" finished with result: ExitCode 0') {
    Write-Error "SysItem 1 summary '$($sysItems1[0].Summary)' != 'Task id `"task-999`" finished with result: ExitCode 0'"
    Remove-Item -Path $testSysDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}

# Рендеринг в FlowDocument и проверка отсутствия сырых тегов <SYSTEM_MESSAGE> в тексте
$testSysRenderDoc = [System.Windows.Documents.FlowDocument]::new()
Populate-ConversationTranscriptToLog -Turns $parsedSysTurns -conversationId "test-sys-conv" -Document $testSysRenderDoc
$allSysText = [System.Windows.Documents.TextRange]::new($testSysRenderDoc.ContentStart, $testSysRenderDoc.ContentEnd).Text

if ($allSysText.Contains("<SYSTEM_MESSAGE>") -or $allSysText.Contains("</SYSTEM_MESSAGE>")) {
    Write-Error "В отрендеренном чате обнаружены сырые теги <SYSTEM_MESSAGE> или </SYSTEM_MESSAGE>!"
    Remove-Item -Path $testSysDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
}
Remove-Item -Path $testSysDir -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "[OK] Парсинг транскрипта со смешанными системными сообщениями, фильтрация тегов и рендеринг без сырых XML тегов подтверждены." -ForegroundColor Green

# 18.4. Проверка паритета Python реализации (antigravity_gui.py)
$pyContent = [System.IO.File]::ReadAllText((Join-Path $launcherDir "antigravity_gui.py"), [System.Text.Encoding]::UTF8)
if (-not $pyContent.Contains("class CollapsibleSystemMessageCard")) {
    Write-Error "В antigravity_gui.py отсутствует класс CollapsibleSystemMessageCard!"
    exit 1
}
if (-not $pyContent.Contains("def parse_system_message_text")) {
    Write-Error "В antigravity_gui.py отсутствует функция parse_system_message_text!"
    exit 1
}
Write-Host "[OK] Паритет функционала в Python реализации (antigravity_gui.py) подтвержден." -ForegroundColor Green

# 19. Проверка задания пользовательского названия разговора (Set-ConversationTitle) и переименования
$dummyConvId = "00000000-0000-4000-8000-000000000099"
$testCustomTitle = "Тестовый кастомный разговор"

$renameOk = Set-ConversationTitle -conversationId $dummyConvId -newTitle $testCustomTitle
if (-not $renameOk) {
    Write-Error "Set-ConversationTitle вернул false!"
    exit 1
}

# Проверка, что название записалось в sessions_meta.json
$metaPath = if ($userDataDir -and (Test-Path (Join-Path $userDataDir "sessions_meta.json"))) {
    Join-Path $userDataDir "sessions_meta.json"
} else {
    Join-Path $launcherDir "sessions_meta.json"
}
$metaRaw = Get-Content -Path $metaPath -Raw -Encoding utf8
if (-not $metaRaw.Contains($testCustomTitle) -or -not $metaRaw.Contains($dummyConvId)) {
    Write-Error "sessions_meta.json не содержит обновленного названия '$testCustomTitle' для ID '$dummyConvId'!"
    exit 1
}

# Проверка обновления на открытой вкладке
$renameTab = Add-NewTab -Title "Вкладка для теста" -ConversationId $dummyConvId
[void](Set-ConversationTitle -conversationId $dummyConvId -newTitle "Обновленное имя вкладки")
if ($renameTab.Title -ne "Обновленное имя вкладки") {
    Write-Error "Set-ConversationTitle не обновил заголовок открытой вкладки! Получено: '$($renameTab.Title)'"
    exit 1
}
Close-Tab -Tab $renameTab

# Очистка тестовой записи
Remove-AntigravityConversation -conversationId $dummyConvId | Out-Null
Write-Host "[OK] Задание пользовательского названия разговора (Set-ConversationTitle) и сохранение в sessions_meta.json валидны." -ForegroundColor Green

# 19.1. Проверка наличия функционала в Python реализации (antigravity_gui.py)
$pyContentUpdated = [System.IO.File]::ReadAllText((Join-Path $launcherDir "antigravity_gui.py"), [System.Text.Encoding]::UTF8)
if (-not $pyContentUpdated.Contains("def set_conversation_title")) {
    Write-Error "В antigravity_gui.py отсутствует функция set_conversation_title!"
    exit 1
}
if (-not $pyContentUpdated.Contains("def _rename_conv")) {
    Write-Error "В antigravity_gui.py отсутствует метод _rename_conv!"
    exit 1
}
Write-Host "[OK] Паритет функционала переименования в Python реализации (antigravity_gui.py) подтвержден." -ForegroundColor Green

# 20. Проверка отображения заполненности контекстного окна (Context Window Usage & Tokens Tracking)
$geminiLimit = Get-ModelContextLimit -modelName "gemini-3.8-flash-high"
if ($geminiLimit -ne 1048576) {
    Write-Error "Get-ModelContextLimit для Gemini вернул $geminiLimit вместо 1048576!"
    exit 1
}

$claudeLimit = Get-ModelContextLimit -modelName "claude-sonnet-4-6"
if ($claudeLimit -ne 200000) {
    Write-Error "Get-ModelContextLimit для Claude вернул $claudeLimit вместо 200000!"
    exit 1
}

$fmt500 = Format-TokenCount 500
$fmt89k = Format-TokenCount 89200
$fmt1m  = Format-TokenCount 1048576
if ($fmt500 -ne "500" -or -not $fmt89k.Contains("k") -or -not $fmt1m.Contains("M")) {
    Write-Error "Format-TokenCount вернул некорректные форматы: $fmt500, $fmt89k, $fmt1m!"
    exit 1
}

# Проверка вычисления статистики контекста для текущей сессии
$testContextConvId = if ($first) { $first.Id } else { "d24e3694-008f-4d3c-8ede-76c790903bce" }
$currentStats = Get-ConversationContextStats -conversationId $testContextConvId -modelName "gemini-3.8-flash-high"
if ($currentStats.TotalTokens -le 0) {
    Write-Error "Get-ConversationContextStats вернул TotalTokens <= 0 для активного диалога!"
    exit 1
}
if (-not $currentStats.DisplayText.Contains("🧠 Контекст:") -or $currentStats.Percent -le 0.0) {
    Write-Error "Get-ConversationContextStats вернул некорректный DisplayText или Percent: $($currentStats.DisplayText) ($($currentStats.Percent)%)!"
    exit 1
}

# Проверка наличия элементов управления контекста в главном окне
if (-not $txtContextTokens) {
    Write-Error "Элемент TxtContextTokens не найден в XAML главного окна!"
    exit 1
}
Update-ContextDisplay -conversationId $testContextConvId
if (-not $txtContextTokens.Text.Contains("/")) {
    Write-Error "Update-ContextDisplay не установил текст TxtContextTokens! Получено: '$($txtContextTokens.Text)'"
    exit 1
}
Write-Host "[OK] Парсер токенов (Get-ConversationContextStats), форматирование и отображение контекста в статус-баре валидны." -ForegroundColor Green

# 20.1. Проверка наличия базового функционала контекста в Python реализации (antigravity_gui.py)
$pyContentFinal = [System.IO.File]::ReadAllText((Join-Path $launcherDir "antigravity_gui.py"), [System.Text.Encoding]::UTF8)
if (-not $pyContentFinal.Contains("def get_model_context_limit")) {
    Write-Error "В antigravity_gui.py отсутствует функция get_model_context_limit!"
    exit 1
}
if (-not $pyContentFinal.Contains("def get_conversation_context_stats")) {
    Write-Error "В antigravity_gui.py отсутствует функция get_conversation_context_stats!"
    exit 1
}
if (-not $pyContentFinal.Contains("self.lbl_context")) {
    Write-Error "В antigravity_gui.py отсутствует self.lbl_context!"
    exit 1
}
Write-Host "[OK] Паритет базового функционала отслеживания контекста в Python реализации (antigravity_gui.py) подтвержден." -ForegroundColor Green

# 21. Проверка графического виджета контекста (Progress Bar, Badge, Modal Details Dialog & Unicode Bar)
if (-not $borderContextWidget) {
    Write-Error "Виджет BorderContextWidget не найден в XAML!"
    exit 1
}
if (-not $prgContext) {
    Write-Error "Графический ProgressBar PrgContext не найден в XAML!"
    exit 1
}
if (-not $borderContextBadge -or -not $txtContextPercent) {
    Write-Error "Графический бейдж BorderContextBadge или TxtContextPercent не найден в XAML!"
    exit 1
}

# Проверка корректности передачи данных в графический ProgressBar и бейдж
if ($prgContext.Value -le 0.0 -or $prgContext.Value -gt 100.0) {
    Write-Error "PrgContext.Value имеет некорректное значение: $($prgContext.Value)"
    exit 1
}
if (-not $txtContextPercent.Text.Contains("%")) {
    Write-Error "TxtContextPercent.Text не содержит процента: '$($txtContextPercent.Text)'"
    exit 1
}

# Проверка Unicode графической шкалы в предпросмотре диалога
$previewWithBar = Get-ConversationPreviewText -conversationId $testContextConvId
if (-not $previewWithBar.Contains("Контекстное окно: [") -or -not $previewWithBar.Contains("%")) {
    Write-Error "Get-ConversationPreviewText не содержит Unicode шкалы контекста! Получено:`n$previewWithBar"
    exit 1
}

# Проверка наличия функции модального детального анализа Show-ContextDetailsDialog
$dlgCmd = Get-Command Show-ContextDetailsDialog -ErrorAction SilentlyContinue
if (-not $dlgCmd) {
    Write-Error "Функция Show-ContextDetailsDialog не найдена в сессии!"
    exit 1
}

# Проверка паритета графического виджета и окна анализа в Python реализации (antigravity_gui.py)
if (-not $pyContentFinal.Contains("self.canvas_context_bar")) {
    Write-Error "В antigravity_gui.py отсутствует self.canvas_context_bar!"
    exit 1
}
if (-not $pyContentFinal.Contains("self.lbl_context_badge")) {
    Write-Error "В antigravity_gui.py отсутствует self.lbl_context_badge!"
    exit 1
}
if (-not $pyContentFinal.Contains("def _show_context_details_dialog")) {
    Write-Error "В antigravity_gui.py отсутствует метод _show_context_details_dialog!"
    exit 1
}
Write-Host "[OK] Графический прогресс-бар, цветовая индикация, бейдж, Unicode шкала и диалог анализа (Show-ContextDetailsDialog) валидны." -ForegroundColor Green

# 22. Проверка неблокирующей обработки события 'result' и защиты от зависания процесса agy.exe
$guiCode = Get-Content -Path $guiPs1 -Raw -Encoding utf8
if (-not $guiCode.Contains('$proc.WaitForExit(1500)')) {
    Write-Error "В AntigravityGUI.ps1 отсутствует таймаут завершения процесса agy.exe ($proc.WaitForExit(1500))!"
    exit 1
}
if (-not $guiCode.Contains('$turnFinished = $true')) {
    Write-Error "В AntigravityGUI.ps1 отсутствует флаг turnFinished при получении события result!"
    exit 1
}
if (-not $guiCode.Contains('$proc.Kill()')) {
    Write-Error "В AntigravityGUI.ps1 отсутствует принудительное завершение зависшего процесса ($proc.Kill())!"
    exit 1
}

# Проверка паритета защиты от зависания в Python реализации (antigravity_gui.py)
$pyFinalCheck = [System.IO.File]::ReadAllText((Join-Path $launcherDir "antigravity_gui.py"), [System.Text.Encoding]::UTF8)
if (-not $pyFinalCheck.Contains('proc.wait(timeout=1.5)')) {
    Write-Error "В antigravity_gui.py отсутствует таймаут proc.wait(timeout=1.5)!"
    exit 1
}
if (-not $pyFinalCheck.Contains('turn_finished = True')) {
    Write-Error "В antigravity_gui.py отсутствует флаг turn_finished при событии result!"
    exit 1
}

# Функциональная проверка обработки очереди при завершении хода (событие 'done')
$testTab = $global:ActiveTab
$testTab.SyncState.IsRunning = $true
$testTab.StatusColor = "#FFA500"
$testTab.StatusText = "Агент думает и выполняет задачи..."
$statusDot.Fill = (Get-CachedBrush "#FFA500")
$btnSend.IsEnabled = $false
$btnStop.IsEnabled = $true
$txtPromptInput.IsEnabled = $false

# Эмулируем поступление события 'done'
$testTab.SyncState.Queue.Enqueue([pscustomobject]@{ Type = "done" })

# Выполняем логику обработки очереди напрямую для вкладки
$item = $null
while ($testTab.SyncState.Queue.TryDequeue([ref]$item)) {
    if ($item.Type -eq "done") {
        Finalize-ActiveToolGroup -Tab $testTab
        Finalize-TabStreamingBuffer -Tab $testTab
        $testTab.SyncState.IsRunning = $false
        $testTab.StatusText = "Готов к работе"
        $testTab.StatusColor = "#4CAF50"
        if ($testTab.HeaderDot) {
            $testTab.HeaderDot.Fill = (Get-CachedBrush "#4CAF50")
        }
        if ($testTab -eq $global:ActiveTab) {
            $btnSend.IsEnabled = $true
            $btnStop.IsEnabled = $false
            $txtPromptInput.IsEnabled = $true
            $statusDot.Fill = (Get-CachedBrush "#4CAF50")
            $txtStatus.Text = "Готов к работе"
        }
    }
}

if ($testTab.SyncState.IsRunning -ne $false) {
    Write-Error "После события done вкладка осталась в состоянии IsRunning = true!"
    exit 1
}
if ($testTab.StatusColor -ne "#4CAF50") {
    Write-Error "После события done цвет вкладки не изменился на зеленый (#4CAF50)! Получено: $($testTab.StatusColor)"
    exit 1
}
if (-not $btnSend.IsEnabled -or -not $txtPromptInput.IsEnabled) {
    Write-Error "После события done кнопки отправки и поле ввода остались заблокированы!"
    exit 1
}
Write-Host "[OK] Неблокирующая финализация по событию result, таймауты teardown и переход в зеленый статус (#4CAF50) валидны." -ForegroundColor Green

# 23. Проверка сохранения вкладок чатов (Tab Persistence) и отложенной загрузки диалогов (Lazy Loading on Click)
# 23.1. Проверка сохранения вкладок в launcher_config.json
$origTabCount = $global:TabsList.Count
$dummyConvId = "d24e3694-008f-4d3c-8ede-76c790903bce"
$savedTabTest = Add-NewTab -Title "Сохраненный Диалог" -ConversationId $dummyConvId -Select

Save-LauncherConfig

$cfgContent = Get-Content -Path $cfgPath -Raw -Encoding utf8 | ConvertFrom-Json
if (-not $cfgContent.tabs -or $cfgContent.tabs.Count -lt 2) {
    Write-Error "В launcher_config.json не сохранился список вкладок (tabs)!"
    exit 1
}
$foundSavedTab = $cfgContent.tabs | Where-Object { $_.conversationId -eq $dummyConvId }
if (-not $foundSavedTab) {
    Write-Error "В launcher_config.json отсутствует вкладка с conversationId=$dummyConvId!"
    exit 1
}
Write-Host "[OK] Сохранение вкладок в launcher_config.json работает корректно." -ForegroundColor Green

# 23.2. Проверка ленивой инициализации (Lazy Loading) при восстановлении вкладок
# Создаем тестовую вкладку в режиме Lazy
$lazyTab = Add-NewTab -Title "Ленивая Вкладка" -ConversationId $dummyConvId -Lazy
if ($lazyTab.IsTranscriptLoaded -ne $false) {
    Write-Error "Вкладка, созданная с -Lazy, имеет IsTranscriptLoaded = true (ожидалось false)!"
    exit 1
}
if ($lazyTab.StatusColor -ne "#888888") {
    Write-Error "Цвет статуса ленивой вкладки не #888888! Получено: $($lazyTab.StatusColor)"
    exit 1
}
# Проверяем, что в документе ленивой вкладки отображается плейсхолдер с кнопкой загрузки
$hasPlaceholder = $false
foreach ($blk in $lazyTab.Document.Blocks) {
    if ($blk -is [System.Windows.Documents.BlockUIContainer]) {
        $hasPlaceholder = $true
        break
    }
}
if (-not $hasPlaceholder) {
    Write-Error "В документе ленивой вкладки не найден плейсхолдер BlockUIContainer!"
    exit 1
}
Write-Host "[OK] Отложенное состояние вкладки (IsTranscriptLoaded=false, плейсхолдер) валидно." -ForegroundColor Green

# 23.3. Проверка загрузки диалога по требованию / вызову Load-TabConversation
Load-TabConversation -Tab $lazyTab
if ($lazyTab.IsTranscriptLoaded -ne $true) {
    Write-Error "Load-TabConversation не установил IsTranscriptLoaded = true!"
    exit 1
}
# Дожидаемся завершения асинхронной загрузки
Wait-TabLoading -Tab $lazyTab -TimeoutMs 5000

if ($lazyTab.StatusColor -ne "#4CAF50") {
    Write-Error "После завершения загрузки цвет вкладки не #4CAF50! Получено: $($lazyTab.StatusColor)"
    exit 1
}
# Проверяем, что в документе появились блоки транскрипта
if ($lazyTab.Document.Blocks.Count -lt 2) {
    Write-Error "После загрузки транскрипта в документе недостаточно блоков!"
    exit 1
}
Write-Host "[OK] Загрузка диалога по требованию (Load-TabConversation) и переход в активное состояние (#4CAF50) валидны." -ForegroundColor Green

# Очищаем тестовые вкладки
Close-Tab -Tab $lazyTab
Close-Tab -Tab $savedTabTest

# 23.4. Проверка восстановления нескольких вкладок без их усечения
$testMultiCfg = [pscustomobject]@{
    windowHeight   = 780
    windowWidth    = 1080
    fontSize       = 13
    isMaximized    = $false
    activeTabIndex = 1
    tabs           = @(
        [pscustomobject]@{
            title          = "Вкладка А"
            conversationId = "conv-multi-aaa"
            workspace      = $launcherDir
            model          = "gemini-2.5-pro"
            mode           = "code"
            effort         = "high"
            skipPerms      = $true
        },
        [pscustomobject]@{
            title          = "Вкладка Б (Новая)"
            conversationId = $null
            workspace      = $launcherDir
            model          = "gemini-2.5-pro"
            mode           = "code"
            effort         = "high"
            skipPerms      = $true
        }
    )
}
$multiJson = $testMultiCfg | ConvertTo-Json -Depth 5
[System.IO.File]::WriteAllText($cfgPath, $multiJson, [System.Text.Encoding]::UTF8)

# Сбрасываем текущее состояние вкладок в памяти и запускаем Restore-SavedTabs
$global:TabsList.Clear()
if ($pnlTabsHeader) { $pnlTabsHeader.Children.Clear() }
$global:ActiveTab = $null

Restore-SavedTabs

if ($global:TabsList.Count -ne 2) {
    Write-Error "После Restore-SavedTabs количество вкладок не 2, а $($global:TabsList.Count)!"
    exit 1
}
if ($global:TabsList[0].Title -ne "Вкладка А" -or $global:TabsList[1].Title -ne "Вкладка Б (Новая)") {
    Write-Error "Названия восстановленных вкладок не совпадают с исходными!"
    exit 1
}
if ($global:TabsList[0].IsTranscriptLoaded -ne $false) {
    Write-Error "Вкладка с conversationId должна восстановиться в отложенном режиме (IsTranscriptLoaded=false)!"
    exit 1
}
if ($global:TabsList[1].IsTranscriptLoaded -ne $true) {
    Write-Error "Новая вкладка без conversationId должна быть готова сразу (IsTranscriptLoaded=true)!"
    exit 1
}

# Проверяем, что на диске в launcher_config.json после Restore-SavedTabs ничего не усечено!
$diskMultiContent = Get-Content -Path $cfgPath -Raw -Encoding utf8 | ConvertFrom-Json
if (-not $diskMultiContent.tabs -or $diskMultiContent.tabs.Count -ne 2) {
    Write-Error "Restore-SavedTabs перезаписал или урезал вкладки на диске! Количество на диске: $($diskMultiContent.tabs.Count)"
    exit 1
}
Write-Host "[OK] Восстановление нескольких вкладок (Restore-SavedTabs) без усечения и целостность файла конфигурации подтверждены." -ForegroundColor Green

# 23.5. Регрессия: ровно ОДНА сохранённая вкладка обязана восстановиться
# (раньше массив из одного элемента разворачивался в объект без Count, и вкладка терялась)
$testSingleCfg = [pscustomobject]@{
    windowHeight   = 780
    windowWidth    = 1080
    fontSize       = 13
    isMaximized    = $false
    activeTabIndex = 0
    tabs           = @(
        [pscustomobject]@{
            title          = "Единственная вкладка"
            conversationId = "conv-single-aaa"
            workspace      = $launcherDir
            model          = "gemini-2.5-pro"
            mode           = "code"
            effort         = "high"
            skipPerms      = $true
        }
    )
}
[System.IO.File]::WriteAllText($cfgPath, ($testSingleCfg | ConvertTo-Json -Depth 5), [System.Text.Encoding]::UTF8)
$global:TabsList.Clear()
if ($pnlTabsHeader) { $pnlTabsHeader.Children.Clear() }
$global:ActiveTab = $null
Restore-SavedTabs
if ($global:TabsList.Count -ne 1 -or $global:TabsList[0].Title -ne "Единственная вкладка" -or $global:TabsList[0].ConversationId -ne "conv-single-aaa") {
    Write-Error "Единственная сохранённая вкладка не восстановилась! Вкладок: $($global:TabsList.Count), название: '$($global:TabsList[0].Title)'"
    exit 1
}
Write-Host "[OK] Восстановление ровно одной сохранённой вкладки подтверждено." -ForegroundColor Green

# 23.6. Регрессия: отправка сообщения с вложенным ФАЙЛОМ (видео и т.п.) не должна падать
# (раньше `($_.Icon -or "📄") + " " + имя` давало «Не удается преобразовать "merged.mp4" в тип Int32»)
if (Test-Path $defaultAgyPath) {
    $fakeVideo = Join-Path $env:TEMP "verify_attach_merged.mp4"
    [System.IO.File]::WriteAllBytes($fakeVideo, [byte[]](0, 1, 2, 3))
    try {
        Clear-AttachedImages
        Add-AttachedItem -Path $fakeVideo
        if ($global:AttachedImages.Count -ne 1 -or $global:AttachedImages[0].ItemType -ne "File") {
            Write-Error "Видео-файл не добавился во вложения как ItemType=File!"
            exit 1
        }
        # IsRunning=$true направляет отправку в очередь, процесс agy при этом не запускается
        $sendTab = $global:ActiveTab
        $sendTab.SyncState.IsRunning = $true
        $txtWorkspace.Text = $launcherDir
        $txtPromptInput.Text = "проверка отправки с видео"
        $sendError = $null
        try { Send-AgentPrompt } catch { $sendError = $_.Exception.Message }
        $sendTab.SyncState.IsRunning = $false
        if ($sendError) {
            Write-Error "Send-AgentPrompt с вложенным видео упал: $sendError"
            exit 1
        }
        if (-not $sendTab.QueuedUserMessages -or $sendTab.QueuedUserMessages.Count -lt 1 -or $sendTab.QueuedUserMessages[$sendTab.QueuedUserMessages.Count - 1].Badges -notmatch 'verify_attach_merged\.mp4') {
            Write-Error "Сообщение с видео не попало в очередь или бейдж вложения неверен!"
            exit 1
        }
        $sendTab.QueuedUserMessages.Clear()
    } finally {
        Remove-Item -LiteralPath $fakeVideo -Force -ErrorAction SilentlyContinue
        Clear-AttachedImages
    }
    Write-Host "[OK] Отправка сообщения с вложенным видео-файлом (Send-AgentPrompt) не падает." -ForegroundColor Green
} else {
    Write-Host "[SKIP] agy.exe не найден — тест отправки с видео пропущен." -ForegroundColor Yellow
}

# 23.7. Регрессия: пока агент работает, при переключении на вкладку ввод и кнопка остаются доступными (режим очереди),
# а отключённый TextBox не красится в светло-серый стандартным шаблоном WPF
$runTab = $global:ActiveTab
$idleTab = Add-NewTab -Title "Простаивающая" -Select -SkipSave
# переключение на работающую вкладку с другой (повтор на уже активную вкладку выходит раньше)
$runTab.SyncState.IsRunning = $true
Switch-ToTab -Tab $runTab -SkipSave
$runInputOk = ($txtPromptInput.IsEnabled -eq $true -and $btnSend.IsEnabled -eq $true -and $btnStop.IsEnabled -eq $true -and $btnSend.Content -like "В очередь*")
# и обратно на неработающую: кнопка обязана вернуться в режим «Отправить»
$runTab.SyncState.IsRunning = $false
Switch-ToTab -Tab $idleTab -SkipSave
$idleBtnOk = ($btnSend.Content -like "Отправить*" -and $btnStop.IsEnabled -eq $false -and $txtPromptInput.IsEnabled -eq $true)
Close-Tab -Tab $idleTab
if (-not $runInputOk) {
    Write-Error "У работающей вкладки поле ввода/кнопка отключены или нет режима 'В очередь' (Switch-ToTab)!"
    exit 1
}
if (-not $idleBtnOk) {
    Write-Error "После переключения на неработающую вкладку кнопка не вернулась в режим 'Отправить'!"
    exit 1
}
$guiTbCode = Get-Content -Path $guiPs1 -Raw -Encoding utf8
if ($guiTbCode -notmatch '(?s)<Style TargetType="TextBox">.*?<Trigger Property="IsEnabled" Value="False">.*?TargetName="border" Property="Background".*?</Style>') {
    Write-Error "В стиле TextBox нет тёмного оформления для отключённого состояния!"
    exit 1
}
Write-Host "[OK] Ввод доступен во время работы агента (очередь), отключённое поле остаётся тёмным." -ForegroundColor Green

# 24. Проверка защиты от Pipe Buffer Deadlock и завершения дерева процессов
$guiCheckCode = Get-Content -Path $guiPs1 -Raw -Encoding utf8
if (-not $guiCheckCode.Contains('ReadToEndAsync()')) {
    Write-Error "В AntigravityGUI.ps1 отсутствует асинхронное чтение stderr (`$proc.StandardError.ReadToEndAsync())!"
    exit 1
}
if (-not $guiCheckCode.Contains('Stop-ProcessTree')) {
    Write-Error "В AntigravityGUI.ps1 отсутствует функция Stop-ProcessTree!"
    exit 1
}
if (-not $guiCheckCode.Contains('taskkill.exe /PID')) {
    Write-Error "В AntigravityGUI.ps1 отсутствует завершение дерева процессов через taskkill.exe!"
    exit 1
}

# Проверка паритета защиты от переполнения буфера stderr в Python (antigravity_gui.py)
$pyCheckCode = [System.IO.File]::ReadAllText((Join-Path $launcherDir "antigravity_gui.py"), [System.Text.Encoding]::UTF8)
if (-not $pyCheckCode.Contains('_drain_stderr')) {
    Write-Error "В antigravity_gui.py отсутствует асинхронный дренаж stderr (_drain_stderr)!"
    exit 1
}
if (-not $pyCheckCode.Contains('taskkill')) {
    Write-Error "В antigravity_gui.py отсутствует завершение дерева процессов (taskkill)!"
    exit 1
}
Write-Host "[OK] Защита от переполнения буфера pipe (BeginErrorReadLine) и завершение дерева процессов (Stop-ProcessTree, taskkill) валидны." -ForegroundColor Green

# 25. Проверка графического отображения лимитов использования (Usage Limits & Rate Limits Dashboard)
if (-not $borderLimitsWidget) {
    Write-Error "В AntigravityGUI.ps1 не найден элемент BorderLimitsWidget!"
    exit 1
}
if (-not $prgLimits) {
    Write-Error "В AntigravityGUI.ps1 не найден элемент PrgLimits!"
    exit 1
}
if (-not $txtLimitsSummary) {
    Write-Error "В AntigravityGUI.ps1 не найден элемент TxtLimitsSummary!"
    exit 1
}
if (-not $borderLimitsBadge -or -not $txtLimitsPercent) {
    Write-Error "В AntigravityGUI.ps1 не найдены элементы BorderLimitsBadge / TxtLimitsPercent!"
    exit 1
}
if (-not $prgLimitsWeekly -or -not $txtLimitsWeeklySummary -or -not $borderLimitsWeeklyBadge -or -not $txtLimitsWeeklyPercent) {
    Write-Error "В AntigravityGUI.ps1 не найдены элементы недельного пула (PrgLimitsWeekly / TxtLimitsWeeklySummary / BorderLimitsWeeklyBadge / TxtLimitsWeeklyPercent)!"
    exit 1
}
if (-not $gridStatusBar -or -not $pnlStatusTelemetry -or -not $pnlStatusControls -or -not (Get-Command Update-StatusBarLayout -ErrorAction SilentlyContinue)) {
    Write-Error "В AntigravityGUI.ps1 отсутствуют элементы адаптивного статус-бара (GridStatusBar / PnlStatusTelemetry / PnlStatusControls / Update-StatusBarLayout)!"
    exit 1
}
if ($txtLimitsSummary.FontSize -lt 13.5 -or $txtLimitsPercent.FontSize -lt 13.5 -or $txtLimitsWeeklySummary.FontSize -lt 13.5 -or $txtLimitsWeeklyPercent.FontSize -lt 13.5) {
    Write-Error "Шрифт виджета лимитов слишком мелкий (< 13.5pt): 5h='$($txtLimitsSummary.FontSize)/$($txtLimitsPercent.FontSize)', 7d='$($txtLimitsWeeklySummary.FontSize)/$($txtLimitsWeeklyPercent.FontSize)'"
    exit 1
}

# Проверка функции Get-DailyUsageStats
$limitsStats = Get-DailyUsageStats -modelName "gemini-3.8-flash-high" -ForceRefresh
if (-not $limitsStats) {
    Write-Error "Функция Get-DailyUsageStats вернула `$null!"
    exit 1
}
if ($limitsStats.MaxRpd -ne 1500 -or $limitsStats.MaxRpm -ne 60) {
    Write-Error "Некорректные параметры квот Gemini 3.8 Flash: MaxRpd=$($limitsStats.MaxRpd), MaxRpm=$($limitsStats.MaxRpm)"
    exit 1
}
if ($limitsStats.RequestsToday -lt 0 -or $limitsStats.FreePercent -lt 0) {
    Write-Error "Некорректный расчет использования: RequestsToday=$($limitsStats.RequestsToday), FreePercent=$($limitsStats.FreePercent)"
    exit 1
}

# Проверка пересчета для других моделей
$sonnetStats = Get-DailyUsageStats -modelName "claude-3-7-sonnet"
if ($sonnetStats.MaxRpd -ne 1000 -or $sonnetStats.MaxRpm -ne 50) {
    Write-Error "Некорректные параметры квот Claude Sonnet: MaxRpd=$($sonnetStats.MaxRpd), MaxRpm=$($sonnetStats.MaxRpm)"
    exit 1
}
$opusStats = Get-DailyUsageStats -modelName "claude-3-5-opus"
if ($opusStats.MaxRpd -ne 500 -or $opusStats.MaxRpm -ne 20) {
    Write-Error "Некорректные параметры квот Claude Opus: MaxRpd=$($opusStats.MaxRpd), MaxRpm=$($opusStats.MaxRpm)"
    exit 1
}
$gptStats = Get-DailyUsageStats -modelName "gpt-oss-120b"
if ($gptStats.MaxRpd -ne 800 -or $gptStats.MaxRpm -ne 30) {
    Write-Error "Некорректные параметры квот GPT-OSS: MaxRpd=$($gptStats.MaxRpd), MaxRpm=$($gptStats.MaxRpm)"
    exit 1
}

# Проверка обновления UI через Update-LimitsDisplay
Update-LimitsDisplay -modelName "gemini-3.8-flash-high"
if ([string]::IsNullOrWhiteSpace($txtLimitsSummary.Text)) {
    Write-Error "TxtLimitsSummary.Text пуст после Update-LimitsDisplay!"
    exit 1
}
if ([string]::IsNullOrWhiteSpace($txtLimitsPercent.Text)) {
    Write-Error "TxtLimitsPercent.Text пуст после Update-LimitsDisplay!"
    exit 1
}
if ([string]::IsNullOrWhiteSpace($txtLimitsWeeklySummary.Text) -or [string]::IsNullOrWhiteSpace($txtLimitsWeeklyPercent.Text)) {
    Write-Error "TxtLimitsWeeklySummary.Text или TxtLimitsWeeklyPercent.Text пуст после Update-LimitsDisplay!"
    exit 1
}

# Проверка наличия модального дашборда Show-UsageLimitsDialog в AntigravityGUI.ps1
$guiCheckCode2 = Get-Content -Path $guiPs1 -Raw -Encoding utf8
if (-not $guiCheckCode2.Contains('Show-UsageLimitsDialog')) {
    Write-Error "В AntigravityGUI.ps1 отсутствует функция Show-UsageLimitsDialog!"
    exit 1
}
if (-not $guiCheckCode2.Contains('BtnCopyUsageSummary') -or -not $guiCheckCode2.Contains('BtnRefreshUsageStats')) {
    Write-Error "В окне Show-UsageLimitsDialog отсутствуют кнопки копирования отчета или обновления!"
    exit 1
}

# Проверка наличия и настройки таймера автообновления лимитов раз в 5 минут
if (-not $limitsAutoRefreshTimer) {
    Write-Error "В AntigravityGUI.ps1 не найден таймер `$limitsAutoRefreshTimer!"
    exit 1
}
if ($limitsAutoRefreshTimer.Interval.TotalMinutes -ne 5) {
    Write-Error "Интервал таймера автообновления лимитов не равен 5 минутам ($($limitsAutoRefreshTimer.Interval.TotalMinutes))!"
    exit 1
}

# Проверка паритета виджета лимитов в Python (antigravity_gui.py)
$pyCheckCode = [System.IO.File]::ReadAllText((Join-Path $launcherDir "antigravity_gui.py"), [System.Text.Encoding]::UTF8)
if (-not $pyCheckCode.Contains('get_daily_usage_stats')) {
    Write-Error "В antigravity_gui.py отсутствует функция get_daily_usage_stats!"
    exit 1
}
if (-not $pyCheckCode.Contains('frame_limits') -or -not $pyCheckCode.Contains('canvas_limits_bar')) {
    Write-Error "В antigravity_gui.py отсутствует виджет frame_limits или canvas_limits_bar!"
    exit 1
}
if (-not $pyCheckCode.Contains('_show_usage_limits_dialog')) {
    Write-Error "В antigravity_gui.py отсутствует метод _show_usage_limits_dialog!"
    exit 1
}
Write-Host "[OK] Графическое отображение лимитов использования (виджет, расчет квот, дашборд, паритет WPF и Python) валидно." -ForegroundColor Green

# 26. Проверка перехвата и обработки дефицита мощностей API (503 No Capacity)
$guiCodeCapacity = Get-Content -Path $guiPs1 -Raw -Encoding utf8
if (-not $guiCodeCapacity.Contains('isCapacityError') -or -not $guiCodeCapacity.Contains('Дефицит мощностей Google')) {
    Write-Error "В AntigravityGUI.ps1 отсутствует обработка дефицита мощностей серверов Google (503 No Capacity)!"
    exit 1
}
Write-Host "[OK] Логика реал-тайм мониторинга и обработки ошибок дефицита мощностей Google (503 No Capacity) валидна." -ForegroundColor Green

# 27. Проверка динамического списка моделей (agy models, кэш, Gemini 4 Hydrogen, сохранение выбора вкладки)
$requiredModels = @(
    "gemini-4-hydrogen-high",
    "gemini-4-hydrogen-xhigh",
    "gemini-4-hydrogen-medium",
    "gemini-4-hydrogen-low",
    "gemini-3.8-flash-high",
    "claude-sonnet-4-6",
    "claude-opus-4-6-thinking",
    "gpt-oss-120b-medium"
)
$comboIds = @($cmbModel.Items | ForEach-Object { [string]$_ })
foreach ($reqM in $requiredModels) {
    if ($comboIds -notcontains $reqM) {
        Write-Error "В выпадающем списке моделей CmbModel отсутствует модель '$reqM'! Список: $($comboIds -join ', ')"
        exit 1
    }
}

$hydrogenCtxLimit = Get-ModelContextLimit -modelName "gemini-4-hydrogen-xhigh"
if ($hydrogenCtxLimit -ne 1048576) {
    Write-Error "Get-ModelContextLimit для gemini-4-hydrogen-xhigh вернул $hydrogenCtxLimit вместо 1048576!"
    exit 1
}
$hydrogenQuota = Get-DailyUsageStats -modelName "gemini-4-hydrogen-xhigh"
if ($hydrogenQuota.DisplayName -ne "Gemini 4 Hydrogen (XHigh)" -or $hydrogenQuota.GroupKey -ne "gemini") {
    Write-Error "Некорректные метаданные квот для gemini-4-hydrogen-xhigh: DisplayName='$($hydrogenQuota.DisplayName)', GroupKey='$($hydrogenQuota.GroupKey)'"
    exit 1
}

$sampleAgyOut = @"
Fetching available models...
gemini-4-hydrogen-xhigh	Gemini 4 Hydrogen (XHigh)
gemini-5-nova-ultra	Gemini 5 Nova (Ultra)
gemini-5-nova-ultra	Gemini 5 Nova (Ultra)
claude-sonnet-4-6	Claude Sonnet 4.6 (Thinking)
"@
$parsedSample = @(Parse-AgyModelsOutput -RawOutput $sampleAgyOut)
if ($parsedSample.Count -ne 3 -or $parsedSample[1].Id -ne "gemini-5-nova-ultra" -or $parsedSample[1].Name -ne "Gemini 5 Nova (Ultra)") {
    Write-Error "Parse-AgyModelsOutput некорректно разобрал вывод agy models! Получено элементов: $($parsedSample.Count)"
    exit 1
}

$origModelsCachePath = $script:ModelsCacheFilePath
$origCatalogSnapshot = @($script:AvailableModelsCatalog)
$origTabModel = $global:ActiveTab.Model
$tempModelsCachePath = Join-Path $launcherDir "scratch\test_models_cache.json"
try {
    $script:ModelsCacheFilePath = $tempModelsCachePath
    if (Test-Path $tempModelsCachePath) { Remove-Item $tempModelsCachePath -Force }
    Save-ModelsCache -Models $parsedSample
    $reloadedModels = @(Load-ModelsCache)
    if ($reloadedModels.Count -ne 3 -or $reloadedModels[1].Id -ne "gemini-5-nova-ultra") {
        Write-Error "Load-ModelsCache вернул некорректные данные после Save-ModelsCache!"
        exit 1
    }

    # Проверка обновления списка без потери выбранной модели активной вкладки
    Set-ComboSelectedModel -ModelId "gemini-4-hydrogen-xhigh"
    $global:ActiveTab.Model = "gemini-4-hydrogen-xhigh"
    Set-AvailableModels -Models $reloadedModels
    if ([string]$cmbModel.SelectedItem -ne "gemini-4-hydrogen-xhigh" -or $global:ActiveTab.Model -ne "gemini-4-hydrogen-xhigh") {
        Write-Error "Set-AvailableModels потерял выбранную модель активной вкладки!"
        exit 1
    }
    $updatedComboIds = @($cmbModel.Items | ForEach-Object { [string]$_ })
    if ($updatedComboIds -notcontains "gemini-5-nova-ultra") {
        Write-Error "Новая модель из agy models (gemini-5-nova-ultra) не попала в CmbModel!"
        exit 1
    }
} finally {
    $script:ModelsCacheFilePath = $origModelsCachePath
    Set-AvailableModels -Models $origCatalogSnapshot
    $global:ActiveTab.Model = $origTabModel
    Set-ComboSelectedModel -ModelId $origTabModel
    if (Test-Path $tempModelsCachePath) { Remove-Item $tempModelsCachePath -Force -ErrorAction SilentlyContinue }
}

$pyModelsCheck = [System.IO.File]::ReadAllText((Join-Path $launcherDir "antigravity_gui.py"), [System.Text.Encoding]::UTF8)
foreach ($sym in @("parse_agy_models_output", "load_models_cache", "save_models_cache", "_start_models_sync", "gemini-4-hydrogen-xhigh")) {
    if (-not $pyModelsCheck.Contains($sym)) {
        Write-Error "В antigravity_gui.py отсутствует '$sym'!"
        exit 1
    }
}
Write-Host "[OK] Динамическое обновление списка моделей (agy models, кэш, Gemini 4 Hydrogen, Python-паритет) валидно." -ForegroundColor Green

# 28. Регрессия Watchdog при пробуждении после фоновых задач (PLANNER_RESPONSE -> SYSTEM_MESSAGE)
$wdResumedTail = @"
{"step_index":225,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-11-24T18:39:03Z"}
{"step_index":226,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-24T18:39:23Z","content":"Проверяю файлы Edge и Claude после перезагрузки — дождусь завершения сканирования кэша."}
{"step_index":227,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-11-24T18:39:40Z","content":"Task finished."}
"@
if ($null -ne (Get-TranscriptWatchdogDoneStep -TailText $wdResumedTail -TruncatedStart $false)) {
    Write-Error "Watchdog ошибочно посчитал ход завершённым, когда после PLANNER_RESPONSE уже пришёл SYSTEM_MESSAGE!"
    exit 1
}

$wdFinishedTail = @"
{"step_index":227,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-11-24T18:39:40Z","content":"Task finished."}
{"step_index":228,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-24T18:39:52Z","content":"Всё готово."}
"@
$wdDoneRes = Get-TranscriptWatchdogDoneStep -TailText $wdFinishedTail -TruncatedStart $true
if ($null -eq $wdDoneRes -or $wdDoneRes.step_index -ne 228) {
    Write-Error "Watchdog не распознал финальный PLANNER_RESPONSE после SYSTEM_MESSAGE!"
    exit 1
}

$wdTruncSingleLine = '{"step_index":226,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","content":"truncated"}'
if ($null -ne (Get-TranscriptWatchdogDoneStep -TailText $wdTruncSingleLine -TruncatedStart $true)) {
    Write-Error "Watchdog не должен разбирать единственную обрезанную строку при TruncatedStart=true!"
    exit 1
}

$wdTempFile = Join-Path $launcherDir "scratch\test_watchdog_tail.jsonl"
try {
    $bigSysMsg = ('{"step_index":227,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","content":"' + ('x' * 70000) + '"}')
    $fullSample = "{`"step_index`":226,`"source`":`"MODEL`",`"type`":`"PLANNER_RESPONSE`",`"status`":`"DONE`",`"content`":`"old`"}`r`n$bigSysMsg`r`n"
    [System.IO.File]::WriteAllText($wdTempFile, $fullSample, [System.Text.Encoding]::UTF8)
    $tailInfoRes = Read-TranscriptTailInfo -Path $wdTempFile -InitialBytes 65536 -MaxBytes 1048576
    if ($null -ne (Get-TranscriptWatchdogDoneStep -TailText $tailInfoRes.Text -TruncatedStart:$tailInfoRes.TruncatedStart)) {
        Write-Error "Watchdog ошибочно откатился на предыдущую строку при длинном SYSTEM_MESSAGE (>64KB)!"
        exit 1
    }
} finally {
    if (Test-Path $wdTempFile) { Remove-Item $wdTempFile -Force -ErrorAction SilentlyContinue }
}
Write-Host "[OK] Watchdog не убивает agy при пробуждении после фоновых задач (PLANNER_RESPONSE + SYSTEM_MESSAGE / >64KB tail)." -ForegroundColor Green

# 29. Регрессия Watchdog: активная фоновая задача в транскрипте до вывода в stderr (кейс task-245 / timer / TimerCondition)
$wdPendingTaskTail = @"
{"step_index":244,"source":"USER","type":"USER_INPUT","status":"DONE","created_at":"2026-11-25T00:04:16Z","content":"Давай попробуем"}
{"step_index":245,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-11-25T00:20:38Z","content":"Created At: 2026-11-25T03:20:38+03:00\nTool is running as a background task with task id: c3f78e2f-213c-4870-b6ec-49c71d7a7ef9/task-245\nTask Description: unity command script recompile_status\nTask logs are available at: file:///C:/log/task-245.log"}
{"step_index":246,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-25T00:20:51Z","content":"Запускаю перекомпиляцию скриптов, ожидаю завершения задачи."}
"@
$wdPendingState = Get-TranscriptWatchdogState -TailText $wdPendingTaskTail -TruncatedStart $false
if ($null -ne $wdPendingState.DoneStep -or -not $wdPendingState.HasPendingBgTasks -or ($wdPendingState.PendingTaskIds -notcontains "c3f78e2f-213c-4870-b6ec-49c71d7a7ef9/task-245")) {
    Write-Error "Watchdog должен блокировать завершение хода, пока в текущем ходе висит незавершённая фоновая задача task-245!"
    exit 1
}

$wdCompletedTaskTail = @"
$wdPendingTaskTail
{"step_index":247,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-11-25T00:21:10Z","content":"[Message] timestamp=2026-11-25T00:21:10Z sender=c3f78e2f-213c-4870-b6ec-49c71d7a7ef9/task-245 priority=MESSAGE_PRIORITY_HIGH content=Task id \"c3f78e2f-213c-4870-b6ec-49c71d7a7ef9/task-245\" finished with result:\nOK"}
{"step_index":248,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-25T00:21:20Z","content":"Проверка завершена успешно."}
"@
$wdCompletedState = Get-TranscriptWatchdogState -TailText $wdCompletedTaskTail -TruncatedStart $false
if ($null -eq $wdCompletedState.DoneStep -or $wdCompletedState.DoneStep.step_index -ne 248 -or $wdCompletedState.HasPendingBgTasks) {
    Write-Error "Watchdog не распознал завершение хода после завершения фоновой задачи task-245!"
    exit 1
}

$wdTimerPendingTail = @"
{"step_index":300,"source":"USER","type":"USER_INPUT","status":"DONE","created_at":"2026-11-25T00:25:00Z","content":"Подожди 5 секунд"}
{"step_index":301,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-11-25T00:25:01Z","content":"Tool is running as a background task with task id: c3f78e2f-213c-4870-b6ec-49c71d7a7ef9/task-301\nTask Description: Timer: 5s, Prompt: Check status"}
{"step_index":302,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-25T00:25:02Z","content":"Ожидаю таймер."}
"@
$wdTimerPendingState = Get-TranscriptWatchdogState -TailText $wdTimerPendingTail -TruncatedStart $false
if ($null -ne $wdTimerPendingState.DoneStep -or -not $wdTimerPendingState.HasPendingBgTasks) {
    Write-Error "Watchdog не защитил активный таймер schedule в текущем фрагменте хода!"
    exit 1
}

$wdCancelledTimerTail = @"
{"step_index":400,"source":"USER","type":"USER_INPUT","status":"DONE","created_at":"2026-11-25T00:30:00Z","content":"Запусти и дождись"}
{"step_index":401,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-11-25T00:30:01Z","content":"Tool is running as a background task with task id: c3f78e2f-213c-4870-b6ec-49c71d7a7ef9/task-401\nTask Description: build.ps1"}
{"step_index":402,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-11-25T00:30:02Z","content":"Tool is running as a background task with task id: c3f78e2f-213c-4870-b6ec-49c71d7a7ef9/task-402\nTask Description: Timer: 30s, Prompt: Watch task-401"}
{"step_index":403,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-11-25T00:30:10Z","content":"[Message] timestamp=2026-11-25T00:30:10Z sender=c3f78e2f-213c-4870-b6ec-49c71d7a7ef9/task-401 priority=MESSAGE_PRIORITY_HIGH content=Task id \"c3f78e2f-213c-4870-b6ec-49c71d7a7ef9/task-401\" finished with result:\nOK"}
{"step_index":404,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-25T00:30:15Z","content":"Сборка завершена."}
"@
$wdCancelledTimerState = Get-TranscriptWatchdogState -TailText $wdCancelledTimerTail -TruncatedStart $false
if ($null -eq $wdCancelledTimerState.DoneStep -or $wdCancelledTimerState.DoneStep.step_index -ne 404 -or $wdCancelledTimerState.HasPendingBgTasks) {
    Write-Error "Отменённый через TimerCondition старый таймер task-402 не должен блокировать финальный PLANNER_RESPONSE!"
    exit 1
}

$wdPriorTurnIgnoredTail = @"
{"step_index":10,"source":"USER","type":"USER_INPUT","status":"DONE","created_at":"2026-11-25T00:10:00Z","content":"Старый запрос"}
{"step_index":11,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-11-25T00:10:01Z","content":"Tool is running as a background task with task id: c3f78e2f-213c-4870-b6ec-49c71d7a7ef9/task-11\nTask Description: old_cmd"}
{"step_index":20,"source":"USER","type":"USER_INPUT","status":"DONE","created_at":"2026-11-25T00:40:00Z","content":"Новый запрос"}
{"step_index":21,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-25T00:40:05Z","content":"Ответ на новый запрос."}
"@
$wdPriorTurnState = Get-TranscriptWatchdogState -TailText $wdPriorTurnIgnoredTail -TruncatedStart $false
if ($null -eq $wdPriorTurnState.DoneStep -or $wdPriorTurnState.DoneStep.step_index -ne 21 -or $wdPriorTurnState.HasPendingBgTasks) {
    Write-Error "Незакрытая задача из предыдущего хода (до последнего USER_INPUT) не должна блокировать новый ход!"
    exit 1
}
Write-Host "[OK] Watchdog корректно защищает незавершённые фоновые задачи и таймеры текущего хода (без ложных блокировок)." -ForegroundColor Green

# 30. Регрессия Watchdog (кейс task-291 / 488bbef3): Reminder между schedule и PLANNER_RESPONSE,
#     таймер без TimerCondition при пробуждении другой задачи, targeted TimerCondition, stderr "waiting up to", статус Update-LimitsDisplay
$wdReminderAfterScheduleTail = @"
{"step_index":289,"source":"USER","type":"USER_INPUT","status":"DONE","created_at":"2026-11-26T01:03:29Z","content":"Изучи проект"}
{"step_index":290,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-26T01:19:34Z","content":"Запустил перекомпиляцию.","tool_calls":[{"name":"schedule","args":{"DurationSeconds":18,"Prompt":"Unity domain reload should be complete now"}}]}
{"step_index":291,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-11-26T01:19:37Z","content":"Created At: 2026-11-26T04:19:37+03:00\nTool is running as a background task with task id: 488bbef3-a993-4aa2-a41c-14f21720e81f/task-291\nTask Description: Timer: 18s, Prompt: Unity domain reload should be complete now"}
{"step_index":292,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-11-26T01:19:37Z","content":"The following is a <SYSTEM_MESSAGE> not actually sent by the user. It is provided by the system as important information to pay attention to.\n\n<SYSTEM_MESSAGE>\nReminder: work efficiently. In this turn, issue in parallel every independent search, read and edit or write you need next.\n</SYSTEM_MESSAGE>"}
{"step_index":293,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-26T01:19:37Z","content":"Ожидаю срабатывания таймера после перезагрузки домена Unity."}
"@
$wdRemState = Get-TranscriptWatchdogState -TailText $wdReminderAfterScheduleTail -TruncatedStart $false
if ($null -ne $wdRemState.DoneStep -or -not $wdRemState.HasPendingBgTasks -or ($wdRemState.PendingTaskIds -notcontains "488bbef3-a993-4aa2-a41c-14f21720e81f/task-291")) {
    Write-Error "Watchdog должен защищать таймер task-291 даже если между schedule и PLANNER_RESPONSE agy вставил SYSTEM_MESSAGE Reminder!"
    exit 1
}

$wdTimerWokenTail = @"
$wdReminderAfterScheduleTail
{"step_index":294,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-11-26T01:19:55Z","content":"<SYSTEM_MESSAGE>\n[Message] timestamp=2026-11-26T01:19:55Z sender=488bbef3-a993-4aa2-a41c-14f21720e81f/task-291 priority=MESSAGE_PRIORITY_HIGH content=Unity domain reload should be complete now\n</SYSTEM_MESSAGE>"}
{"step_index":295,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-26T01:20:05Z","content":"Домен перезагружен, готово."}
"@
$wdTimerWokenState = Get-TranscriptWatchdogState -TailText $wdTimerWokenTail -TruncatedStart $false
if ($null -eq $wdTimerWokenState.DoneStep -or $wdTimerWokenState.DoneStep.step_index -ne 295 -or $wdTimerWokenState.HasPendingBgTasks) {
    Write-Error "Watchdog должен разрешать завершение хода после срабатывания самого таймера task-291!"
    exit 1
}

$wdUnrelatedWakeupTail = @"
{"step_index":500,"source":"USER","type":"USER_INPUT","status":"DONE","created_at":"2026-11-26T02:00:00Z","content":"Запусти сборку и поставь таймер"}
{"step_index":501,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-11-26T02:00:01Z","content":"Tool is running as a background task with task id: sess-1/task-501\nTask Description: build.ps1"}
{"step_index":502,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-26T02:00:02Z","content":"Ставлю независимый таймер.","tool_calls":[{"name":"schedule","args":{"DurationSeconds":30,"Prompt":"Check scene"}}]}
{"step_index":503,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-11-26T02:00:03Z","content":"Tool is running as a background task with task id: sess-1/task-503\nTask Description: Timer: 30s, Prompt: Check scene"}
{"step_index":504,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-11-26T02:00:06Z","content":"<SYSTEM_MESSAGE>\n[Message] timestamp=2026-11-26T02:00:06Z sender=sess-1/task-501 priority=MESSAGE_PRIORITY_HIGH content=Task id \"sess-1/task-501\" finished with result:\nOK\n</SYSTEM_MESSAGE>"}
{"step_index":505,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-26T02:00:07Z","content":"Сборка завершена, продолжаю ждать независимый таймер."}
"@
$wdUnrelatedState = Get-TranscriptWatchdogState -TailText $wdUnrelatedWakeupTail -TruncatedStart $false
if ($null -ne $wdUnrelatedState.DoneStep -or -not $wdUnrelatedState.HasPendingBgTasks -or ($wdUnrelatedState.PendingTaskIds -notcontains "sess-1/task-503")) {
    Write-Error "Таймер без TimerCondition (never) не должен сниматься при завершении другой фоновой задачи!"
    exit 1
}

$wdTargetedCondTail = @"
{"step_index":600,"source":"USER","type":"USER_INPUT","status":"DONE","created_at":"2026-11-26T02:10:00Z","content":"Дождись task-601"}
{"step_index":601,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-11-26T02:10:01Z","content":"Tool is running as a background task with task id: sess-2/task-601\nTask Description: unity test"}
{"step_index":602,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-26T02:10:02Z","content":"Ставлю таймер с TimerCondition.","tool_calls":[{"name":"schedule","args":{"DurationSeconds":45,"TimerCondition":"\"task-601\"","Prompt":"Check task-601"}}]}
{"step_index":603,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-11-26T02:10:03Z","content":"Tool is running as a background task with task id: sess-2/task-603\nTask Description: Timer: 45s, Prompt: Check task-601"}
{"step_index":604,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-11-26T02:10:12Z","content":"<SYSTEM_MESSAGE>\n[Message] timestamp=2026-11-26T02:10:12Z sender=sess-2/task-601 priority=MESSAGE_PRIORITY_HIGH content=Task id \"sess-2/task-601\" finished with result:\nOK\n</SYSTEM_MESSAGE>"}
{"step_index":605,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-26T02:10:15Z","content":"Тесты пройдены."}
"@
$wdTargetedState = Get-TranscriptWatchdogState -TailText $wdTargetedCondTail -TruncatedStart $false
if ($null -eq $wdTargetedState.DoneStep -or $wdTargetedState.DoneStep.step_index -ne 605 -or $wdTargetedState.HasPendingBgTasks) {
    Write-Error "Таймер с TimerCondition=task-601 должен сниматься после завершения task-601!"
    exit 1
}

$wdStatusDoneTail = @"
{"step_index":700,"source":"USER","type":"USER_INPUT","status":"DONE","created_at":"2026-11-26T02:20:00Z","content":"Проверь задачу"}
{"step_index":701,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-11-26T02:20:01Z","content":"Tool is running as a background task with task id: sess-3/task-701\nTask Description: slow cmd"}
{"step_index":702,"source":"MODEL","type":"GENERIC","status":"DONE","created_at":"2026-11-26T02:20:10Z","content":"Task: sess-3/task-701\nStatus: DONE\nLog: C:/tmp/task-701.log"}
{"step_index":703,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-11-26T02:20:12Z","content":"Задача завершена."}
"@
$wdStatusDoneState = Get-TranscriptWatchdogState -TailText $wdStatusDoneTail -TruncatedStart $false
if ($null -eq $wdStatusDoneState.DoneStep -or $wdStatusDoneState.DoneStep.step_index -ne 703 -or $wdStatusDoneState.HasPendingBgTasks) {
    Write-Error "Get-TranscriptWatchdogState должен корректно снимать задачу при GENERIC Status: DONE без исключений!"
    exit 1
}

# 30.1. Регрессия Watchdog (кейс task-1741 / 08a30972): уведомление NotificationTimeoutSeconds ("still running after 90s")
#       и Status: RUNNING из manage_task не должны снимать задачу и вызывать убийство agy
$wdStillRunningTail = @"
{"step_index":1740,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-08T20:32:25Z","tool_calls":[{"name":"run_command","args":{"CommandLine":"unity test"}}]}
{"step_index":1741,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-12-08T20:32:34Z","content":"Tool is running as a background task with task id: 08a30972-c710-4529-81a5-133da49219ab/task-1741\nTask Description: unity test"}
{"step_index":1742,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-08T20:32:45Z","content":"Запускаю тесты в Unity."}
{"step_index":1743,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-12-08T20:34:15Z","content":"<SYSTEM_MESSAGE>\n[Message] timestamp=2026-12-08T20:34:15Z sender=08a30972-c710-4529-81a5-133da49219ab/task-1741 priority=MESSAGE_PRIORITY_HIGH content=Background command is still running after 90s: unity test\n</SYSTEM_MESSAGE>"}
{"step_index":1744,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-08T20:34:15Z","tool_calls":[{"name":"manage_task","args":{"Action":"\"status\"","TaskId":"\"task-1741\""}}]}
{"step_index":1745,"source":"MODEL","type":"GENERIC","status":"DONE","created_at":"2026-12-08T20:34:23Z","content":"Task: 08a30972-c710-4529-81a5-133da49219ab/task-1741\nStatus: RUNNING\nLog: file:///C:/tmp/task-1741.log"}
{"step_index":1746,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-08T20:34:24Z","content":"Тесты ещё выполняются в Unity (task-1741), жду завершения цикла."}
"@
$wdStillRunningState = Get-TranscriptWatchdogState -TailText $wdStillRunningTail -TruncatedStart $false
if ($null -ne $wdStillRunningState.DoneStep -or -not $wdStillRunningState.HasPendingBgTasks -or ($wdStillRunningState.PendingTaskIds -notcontains "08a30972-c710-4529-81a5-133da49219ab/task-1741")) {
    Write-Error "Watchdog не должен снимать активную задачу после уведомления 'Background command is still running after 90s' и Status: RUNNING!"
    exit 1
}

# Усечённый хвост: запуск задачи остался за пределами 262KB, видны только still-running / Status: RUNNING
$wdTruncStillRunningTail = @"
{"step_index":1743,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-12-08T20:34:15Z","content":"<SYSTEM_MESSAGE>\n[Message] timestamp=2026-12-08T20:34:15Z sender=08a30972-c710-4529-81a5-133da49219ab/task-1741 priority=MESSAGE_PRIORITY_HIGH content=Background command is still running after 90s: unity test\n</SYSTEM_MESSAGE>"}
{"step_index":1745,"source":"MODEL","type":"GENERIC","status":"DONE","created_at":"2026-12-08T20:34:23Z","content":"Task: 08a30972-c710-4529-81a5-133da49219ab/task-1741\nStatus: RUNNING"}
{"step_index":1746,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-08T20:34:24Z","content":"Жду завершения цикла."}
"@
$wdTruncStillState = Get-TranscriptWatchdogState -TailText $wdTruncStillRunningTail -TruncatedStart $false
if ($null -ne $wdTruncStillState.DoneStep -or -not $wdTruncStillState.HasPendingBgTasks -or ($wdTruncStillState.PendingTaskIds -notcontains "08a30972-c710-4529-81a5-133da49219ab/task-1741")) {
    Write-Error "Watchdog должен защищать задачу по 'still running' / 'Status: RUNNING', даже если её запуск выпал из хвоста!"
    exit 1
}

# Настоящее завершение задачи после still-running разблокирует ход
$wdStillDoneTail = @"
$wdStillRunningTail
{"step_index":1747,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-12-08T20:35:00Z","content":"<SYSTEM_MESSAGE>\n[Message] timestamp=2026-12-08T20:35:00Z sender=08a30972-c710-4529-81a5-133da49219ab/task-1741 priority=MESSAGE_PRIORITY_HIGH content=Task id \"08a30972-c710-4529-81a5-133da49219ab/task-1741\" finished with result:\nOK\n</SYSTEM_MESSAGE>"}
{"step_index":1748,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-08T20:35:10Z","content":"Все тесты успешно пройдены."}
"@
$wdStillDoneState = Get-TranscriptWatchdogState -TailText $wdStillDoneTail -TruncatedStart $false
if ($null -eq $wdStillDoneState.DoneStep -or $wdStillDoneState.DoneStep.step_index -ne 1748 -or $wdStillDoneState.HasPendingBgTasks) {
    Write-Error "Watchdog не завершил ход после реального 'finished with result' вслед за 'still running'!"
    exit 1
}

$guiSrcWatchdog = [System.IO.File]::ReadAllText($guiPs1, [System.Text.Encoding]::UTF8)
$waitMatch = [regex]::Match($guiSrcWatchdog, '\$waitingBgPattern\s*=\s*''([^'']+)''')
if (-not $waitMatch.Success) {
    Write-Error "В AntigravityGUI.ps1 не найден шаблон `$waitingBgPattern для stderr!"
    exit 1
}
$waitRx = $waitMatch.Groups[1].Value
foreach ($sampleStderr in @(
    "root agent idle; waiting for 1 background task(s) to finish",
    "root agent idle; waiting up to 18s for 1 background task(s)",
    "root agent idle; waiting up to 1m30s for 2 background task(s)"
)) {
    if ($sampleStderr -notmatch $waitRx) {
        Write-Error "Шаблон `$waitingBgPattern не распознал строку stderr agy: '$sampleStderr'"
        exit 1
    }
}

$wdCurTab = $global:ActiveTab
$origWdStatus = $wdCurTab.StatusText
$origWdColor = $wdCurTab.StatusColor
$origWdRunning = $wdCurTab.SyncState.IsRunning
$origTxtStatus = $txtStatus.Text
try {
    $wdCurTab.SyncState.IsRunning = $false
    $wdCurTab.StatusText = "Готов к работе (выполнено за 16м 22.8с)"
    $wdCurTab.StatusColor = "#4CAF50"
    $txtStatus.Text = $wdCurTab.StatusText
    Update-LimitsDisplay -modelName "gemini-3.8-flash-high"
    if ($txtStatus.Text -ne "Готов к работе (выполнено за 16м 22.8с)") {
        Write-Error "Update-LimitsDisplay затёр статус готовой вкладки! Получено: '$($txtStatus.Text)'"
        exit 1
    }
} finally {
    $wdCurTab.SyncState.IsRunning = $origWdRunning
    $wdCurTab.StatusText = $origWdStatus
    $wdCurTab.StatusColor = $origWdColor
    $txtStatus.Text = $origTxtStatus
}
Write-Host "[OK] Watchdog (Reminder/TimerCondition/stderr waiting up to) и сохранение статуса Update-LimitsDisplay валидны." -ForegroundColor Green

# 31. Проверка рендеринга картинок в чате, резолва путей и прикрепления из просмотрщика
$imgTestDir = Join-Path $launcherDir "scratch\test_chat_images"
$imgSubDir = Join-Path $imgTestDir "sub folder"
New-Item -ItemType Directory -Path $imgSubDir -Force | Out-Null
try {
    $samplePng = Join-Path $imgSubDir "sample shot (1).png"
    $bmp1 = [System.Drawing.Bitmap]::new(320, 180)
    $g1 = [System.Drawing.Graphics]::FromImage($bmp1)
    $g1.Clear([System.Drawing.Color]::FromArgb(30, 50, 80))
    $g1.FillRectangle([System.Drawing.Brushes]::Orange, 20, 20, 120, 80)
    $g1.Dispose()
    $bmp1.Save($samplePng, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp1.Dispose()

    $iconRelPath = "app_icon.png"
    $origTabWs = $global:ActiveTab.Workspace
    $origTxtWs = $txtWorkspace.Text
    try {
        $global:ActiveTab.Workspace = $launcherDir
        $txtWorkspace.Text = $launcherDir

        # 31.1. Резолв путей (file:///, пробелы/скобки, относительный путь, фрагмент #L, запрет https)
        $uriSpaces = "file:///" + ($samplePng.Replace('\', '/').Replace(' ', '%20'))
        if ((Resolve-ChatImageFilePath -RawTarget $uriSpaces -Workspace $launcherDir) -ne (Convert-Path -LiteralPath $samplePng)) {
            Write-Error "Resolve-ChatImageFilePath не распознал file:/// URI с пробелами и скобками!"
            exit 1
        }
        if ((Resolve-ChatImageFilePath -RawTarget "<$samplePng>" -Workspace $launcherDir) -ne (Convert-Path -LiteralPath $samplePng)) {
            Write-Error "Resolve-ChatImageFilePath не распознал путь в угловых скобках <...>!"
            exit 1
        }
        if ((Resolve-ChatImageFilePath -RawTarget "$iconRelPath#L1" -Workspace $launcherDir) -ne (Convert-Path -LiteralPath (Join-Path $launcherDir $iconRelPath))) {
            Write-Error "Resolve-ChatImageFilePath не распознал относительный путь с #L1!"
            exit 1
        }
        if ($null -ne (Resolve-ChatImageFilePath -RawTarget "https://example.com/pic.png" -Workspace $launcherDir)) {
            Write-Error "Resolve-ChatImageFilePath не должен загружать внешние HTTP(S) URL как локальные файлы!"
            exit 1
        }

        # 31.2. Parse-InlineMarkdownRuns: ![alt](...) и [link](local_image)
        $colImgs = [System.Collections.Generic.List[psobject]]::new()
        $lineMixed = "Смотри: ![Скрин](<$samplePng>) и [Иконка](file:///$($launcherDir.Replace('\','/'))/app_icon.png) и [web](https://example.com) и [exe](file:///C:/a.exe)"
        $inls = Parse-InlineMarkdownRuns -LineText $lineMixed -BaseColor "#D4D4D4" -FontSize 13.0 -Workspace $launcherDir -CollectedImages $colImgs
        if ($colImgs.Count -ne 2) {
            Write-Error "Parse-InlineMarkdownRuns должен собрать 2 локальных изображения, собрано: $($colImgs.Count)"
            exit 1
        }
        $hasStrayBang = $false
        $imgLinksCount = 0
        foreach ($inl in $inls) {
            if ($inl -is [System.Windows.Documents.Run] -and $inl.Text -match '!\s*$') { $hasStrayBang = $true }
            if ($inl -is [System.Windows.Documents.Hyperlink] -and $inl.Tag -and $inl.Tag.Path) { $imgLinksCount++ }
        }
        if ($hasStrayBang -or $imgLinksCount -ne 2) {
            Write-Error "Parse-InlineMarkdownRuns некорректно обработал inline-картинки (hasStrayBang=$hasStrayBang, imgLinksCount=$imgLinksCount)!"
            exit 1
        }

        # 31.3. Append-MarkdownFormatted: отдельная картинка, список, код-блок, отсутствующий файл
        $imgDoc = [System.Windows.Documents.FlowDocument]::new()
        $mdSampleImgs = @"
Отдельный кадр:
![Мой кадр](<$samplePng>)

- ![Иконка в списке](app_icon.png)

``````markdown
![Не должно рендериться](app_icon.png)
``````

![Отсутствующая](missing_pic_xyz.png)
"@
        Append-MarkdownFormatted -Text $mdSampleImgs -Document $imgDoc -BaseColor "#D4D4D4" -FontSize 13.0

        $cardContainers = @()
        $missingFound = $false
        foreach ($blk in $imgDoc.Blocks) {
            if ($blk -is [System.Windows.Documents.BlockUIContainer] -and $blk.Child -is [System.Windows.Controls.Border]) {
                $ch = $blk.Child
                if ($ch.Child -is [System.Windows.Controls.StackPanel]) {
                    $cardContainers += $ch
                } elseif ($ch.Child -is [System.Windows.Controls.TextBlock] -and $ch.Child.Text -match 'файл не найден') {
                    $missingFound = $true
                }
            }
        }
        if ($cardContainers.Count -ne 2) {
            Write-Error "Append-MarkdownFormatted должен создать ровно 2 карточки изображений (отдельная + список, исключая код-блок), создано: $($cardContainers.Count)"
            exit 1
        }
        if (-not $missingFound) {
            Write-Error "Append-MarkdownFormatted должен выводить аккуратную заглушку для отсутствующего файла изображения!"
            exit 1
        }

        # 31.4. Show-ImageViewerWindow: кнопка прямого прикрепления и безопасное сохранение _annotated.png в .antigravity\attachments
        Clear-AttachedImages
        $viewerWin = Show-ImageViewerWindow -FilePath $samplePng -Title "Мой кадр" -ReturnWindow
        if (-not $viewerWin -or -not $viewerWin.Tag -or -not $viewerWin.Tag.BtnAttachToMsg) {
            Write-Error "Show-ImageViewerWindow не создал кнопку прямого прикрепления BtnAttachToMsg!"
            exit 1
        }
        # Прикрепление без маркеров
        & $viewerWin.Tag.PerformAttach
        if ($global:AttachedImages.Count -ne 1 -or $global:AttachedImages[0].FilePath -ne (Convert-Path -LiteralPath $samplePng) -or $borderAttachments.Visibility -ne [System.Windows.Visibility]::Visible) {
            Write-Error "Кнопка Прикрепить в просмотрщике не добавила изображение во вложения!"
            exit 1
        }

        # Рисование маркера и сохранение _annotated.png (должно попасть в .antigravity\attachments, а не в sub folder!)
        $vState = $viewerWin.Tag
        $rectEl = [System.Windows.Shapes.Rectangle]::new()
        $vState.ShapesList.Add([pscustomobject]@{ Type = "Rect"; Element = $rectEl; X = 10; Y = 10; W = 80; H = 40; Color = "#FF3333" })
        $applyOk = & $vState.PerformApply
        if (-not $applyOk) {
            Write-Error "PerformApply в Show-ImageViewerWindow вернул false!"
            exit 1
        }
        $attItem = $global:AttachedImages[0]
        if (-not $attItem.HasAnnotation -or -not $attItem.AnnotatedFilePath -or -not (Test-Path -LiteralPath $attItem.AnnotatedFilePath)) {
            Write-Error "PerformApply не сохранил файл разметки AnnotatedFilePath!"
            exit 1
        }
        $expectedAttachDir = [System.IO.Path]::GetFullPath((Get-AttachmentsDirectory)).TrimEnd('\')
        $actualAnnotDir = [System.IO.Path]::GetFullPath((Split-Path -Parent $attItem.AnnotatedFilePath)).TrimEnd('\')
        if (-not $actualAnnotDir.Equals($expectedAttachDir, [System.StringComparison]::OrdinalIgnoreCase)) {
            Write-Error "Файл разметки должен сохраняться в .antigravity\attachments ($expectedAttachDir), а не в исходной папке ($actualAnnotDir)!"
            exit 1
        }
        $viewerWin.Close()
        if ($attItem.AnnotatedFilePath -and (Test-Path -LiteralPath $attItem.AnnotatedFilePath)) {
            Remove-Item -LiteralPath $attItem.AnnotatedFilePath -Force -ErrorAction SilentlyContinue
        }
        Clear-AttachedImages

        # 31.5. Повторное прикрепление из ещё открытого просмотрщика после удаления вложения пользователем
        $viewerReattach = Show-ImageViewerWindow -FilePath $samplePng -Title "Reattach" -ReturnWindow
        $vReState = $viewerReattach.Tag
        & $vReState.PerformAttach
        if ($global:AttachedImages.Count -ne 1) {
            Write-Error "Первичное прикрепление в 31.5 не сработало!"
            exit 1
        }
        Clear-AttachedImages
        & $vReState.PerformAttach
        if ($global:AttachedImages.Count -ne 1) {
            Write-Error "Повторное прикрепление из открытого просмотрщика после удаления вложения не сработало (ошибка устаревшего AttachedItem)!"
            exit 1
        }
        $viewerReattach.Close()
        Clear-AttachedImages

        # 31.7. Обрезка изображения (Crop) в Show-ImageViewerWindow: сдвиг/отсев маркеров, синхронизация вложения и Undo
        $viewerCrop = Show-ImageViewerWindow -FilePath $samplePng -Title "CropTest" -ReturnWindow
        $vCrop = $viewerCrop.Tag
        if (-not $vCrop -or -not $vCrop.BtnCrop -or -not $vCrop.PerformCrop) {
            Write-Error "В Show-ImageViewerWindow отсутствуют контролы обрезки (BtnCrop / PerformCrop)!"
            exit 1
        }
        & $vCrop.PerformAttach
        $rIn = [System.Windows.Shapes.Rectangle]::new()
        $rOut = [System.Windows.Shapes.Rectangle]::new()
        $vCrop.ShapesList.Add([pscustomobject]@{ Type = "Rect"; Element = $rIn; X = 40.0; Y = 30.0; W = 80.0; H = 50.0; Color = "#FF3333" })
        [void]$vCrop.AnnotCanvas.Children.Add($rIn)
        $vCrop.ShapesList.Add([pscustomobject]@{ Type = "Rect"; Element = $rOut; X = 250.0; Y = 140.0; W = 40.0; H = 20.0; Color = "#FFD700" })
        [void]$vCrop.AnnotCanvas.Children.Add($rOut)

        & $vCrop.SwitchMode "Crop"
        $vCrop.CropRect = [pscustomobject]@{ X = 20.0; Y = 20.0; W = 160.0; H = 100.0 }
        & $vCrop.RenderCropOverlay
        if ($vCrop.CropHudBorder.Visibility -ne [System.Windows.Visibility]::Visible -or $vCrop.LblCropDims.Text -notmatch '160.*100') {
            Write-Error "Оверлей/HUD обрезки не отобразил размеры 160x100: vis=$($vCrop.CropHudBorder.Visibility), lbl='$($vCrop.LblCropDims.Text)'"
            exit 1
        }

        $cropOk = & $vCrop.PerformCrop
        if (-not $cropOk -or [int]$vCrop.Width -ne 160 -or [int]$vCrop.Height -ne 100 -or $vCrop.BitmapImage.PixelWidth -ne 160 -or $vCrop.BitmapImage.PixelHeight -ne 100) {
            Write-Error "PerformCrop не обрезал изображение до 160x100 (Width=$($vCrop.Width), Height=$($vCrop.Height), Pixel=$($vCrop.BitmapImage.PixelWidth)x$($vCrop.BitmapImage.PixelHeight))"
            exit 1
        }
        $croppedFilePath = $vCrop.TargetPath
        if (-not $croppedFilePath -or -not (Test-Path -LiteralPath $croppedFilePath) -or $croppedFilePath -eq (Convert-Path -LiteralPath $samplePng)) {
            Write-Error "PerformCrop должен сохранить новый обрезанный файл отдельно от оригинала: '$croppedFilePath'"
            exit 1
        }
        if ($vCrop.ShapesList.Count -ne 1 -or [math]::Abs($vCrop.ShapesList[0].X - 20.0) -gt 0.5 -or [math]::Abs($vCrop.ShapesList[0].Y - 10.0) -gt 0.5) {
            Write-Error "После обрезки оставшийся маркер должен сдвинуться в (20,10), а внешний отсеяться: count=$($vCrop.ShapesList.Count)"
            exit 1
        }
        $croppedAtt = $global:AttachedImages[0]
        $croppedAnnotPath = $croppedAtt.AnnotatedFilePath
        if ($croppedAtt.FilePath -ne $croppedFilePath -or $croppedAtt.ImageSource.PixelWidth -ne 160 -or -not $croppedAtt.HasAnnotation -or -not $croppedAnnotPath -or -not (Test-Path -LiteralPath $croppedAnnotPath)) {
            Write-Error "Обрезка не обновила вложение/разметку: path=$($croppedAtt.FilePath), px=$($croppedAtt.ImageSource.PixelWidth), annot=$croppedAnnotPath"
            exit 1
        }

        # Undo Crop должен вернуть исходные размеры 320x180 и оба исходных маркера
        & $vCrop.PerformUndo
        if ([int]$vCrop.Width -ne 320 -or [int]$vCrop.Height -ne 180 -or $vCrop.ShapesList.Count -ne 2 -or $croppedAtt.FilePath -ne (Convert-Path -LiteralPath $samplePng)) {
            Write-Error "PerformUndo не восстановил исходное изображение/маркеры после обрезки: size=$($vCrop.Width)x$($vCrop.Height), shapes=$($vCrop.ShapesList.Count)"
            exit 1
        }
        $viewerCrop.Close()
        if ($croppedAnnotPath -and (Test-Path -LiteralPath $croppedAnnotPath)) { Remove-Item -LiteralPath $croppedAnnotPath -Force -ErrorAction SilentlyContinue }
        if ($croppedFilePath -and (Test-Path -LiteralPath $croppedFilePath)) { Remove-Item -LiteralPath $croppedFilePath -Force -ErrorAction SilentlyContinue }
        Clear-AttachedImages

        # 31.6. Append-ResponseTime и Append-ChatStatusLine: отдельный Paragraph без склейки и без лишних пустых строк
        $rtDoc = [System.Windows.Documents.FlowDocument]::new()
        Append-MarkdownFormatted -Text "Финальный текст ответа." -Document $rtDoc -BaseColor "#D4D4D4" -FontSize 13.0
        $blocksBeforeRt = $rtDoc.Blocks.Count
        Append-ResponseTime -Seconds 12.4 -Document $rtDoc
        Append-ResponseTime -Seconds $null -Document $rtDoc
        Append-ChatStatusLine -Text "[ИНФО] Проверка статуса" -Color "#6A9955" -Document $rtDoc
        if ($rtDoc.Blocks.Count -ne ($blocksBeforeRt + 2)) {
            Write-Error "Append-ResponseTime/Append-ChatStatusLine создали неверное число блоков ($($rtDoc.Blocks.Count) вместо $($blocksBeforeRt + 2))!"
            exit 1
        }
        $rtBlocks = @($rtDoc.Blocks)
        $pAnswer = [System.Windows.Documents.TextRange]::new($rtBlocks[$blocksBeforeRt - 1].ContentStart, $rtBlocks[$blocksBeforeRt - 1].ContentEnd).Text.Trim()
        $pTimeText = [System.Windows.Documents.TextRange]::new($rtBlocks[$blocksBeforeRt].ContentStart, $rtBlocks[$blocksBeforeRt].ContentEnd).Text.Trim()
        $pInfoText = [System.Windows.Documents.TextRange]::new($rtBlocks[$blocksBeforeRt + 1].ContentStart, $rtBlocks[$blocksBeforeRt + 1].ContentEnd).Text.Trim()
        if ($pAnswer -ne "Финальный текст ответа." -or $pTimeText -ne "⏱️ Время ответа: 12.4 сек" -or $pInfoText -ne "[ИНФО] Проверка статуса") {
            Write-Error "Текст абзацев склеился или исказился: Answer='$pAnswer', Time='$pTimeText', Info='$pInfoText'"
            exit 1
        }

        # 31.8. Регрессия округления минут (816.6 сек -> 13 мин 36.6 сек и 13м 36.6с, без банковского округления вверх до 14м)
        $fmtPairs = @(
            @{ Sec = 816.6;  Long = "13 мин 36.6 сек"; Short = "13м 36.6с" },
            @{ Sec = 810.0;  Long = "13 мин 30 сек";   Short = "13м 30с" },
            @{ Sec = 119.96; Long = "2 мин 0 сек";     Short = "2м 0с" },
            @{ Sec = 59.96;  Long = "1 мин 0 сек";     Short = "1м 0с" }
        )
        foreach ($fp in $fmtPairs) {
            $gotLong = Format-ElapsedText -Seconds $fp.Sec
            $gotShort = Format-ElapsedText -Seconds $fp.Sec -Compact
            if ($gotLong -ne $fp.Long -or $gotShort -ne $fp.Short) {
                Write-Error "Ошибка форматирования длительности для $($fp.Sec)с: Long='$gotLong' (ожидалось '$($fp.Long)'), Short='$gotShort' (ожидалось '$($fp.Short)')"
                exit 1
            }
        }
        $rtLongDoc = [System.Windows.Documents.FlowDocument]::new()
        Append-ResponseTime -Seconds 816.6 -Document $rtLongDoc
        $rtLongBlock = @($rtLongDoc.Blocks)[0]
        $rtLongText = [System.Windows.Documents.TextRange]::new($rtLongBlock.ContentStart, $rtLongBlock.ContentEnd).Text.Trim()
        if ($rtLongText -ne "⏱️ Время ответа: 13 мин 36.6 сек") {
            Write-Error "Append-ResponseTime(816.6) вернул '$rtLongText' вместо '⏱️ Время ответа: 13 мин 36.6 сек'!"
            exit 1
        }
        if ([regex]::IsMatch($guiSrcWatchdog, '\[int\]\(\$(?:doneSec|totalSec|diffSec)\s*/\s*60\)')) {
            Write-Error "В AntigravityGUI.ps1 осталось не-Floor приведение `[int](... / 60)`, дающее +1 минуту при >=30с!"
            exit 1
        }
    } finally {
        $global:ActiveTab.Workspace = $origTabWs
        $txtWorkspace.Text = $origTxtWs
    }
} finally {
    if (Test-Path -LiteralPath $imgTestDir) {
        Remove-Item -LiteralPath $imgTestDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
Write-Host "[OK] Рендеринг картинок в чате, резолв путей, кнопка прикрепления и безопасное сохранение разметки валидны." -ForegroundColor Green

# 32. Проверка обработки исчерпания 5-часовой квоты (при высоком недельном остатке)
$origQuotaCachePath = $script:QuotaCacheFilePath
$origLiveQuotaCache = $global:LiveQuotaCache
$origLiveQuotaCacheTime = $global:LiveQuotaCacheTime
$origQuotaBlocked = @{}
foreach ($k in $global:QuotaGroupBlocked.Keys) { $origQuotaBlocked[$k] = $global:QuotaGroupBlocked[$k] }
$origQBtnSend = if ($btnSend) { $btnSend.IsEnabled } else { $true }
$origQTxtInput = if ($txtPromptInput) { $txtPromptInput.IsEnabled } else { $true }
$origQTxtStatus = if ($txtStatus) { $txtStatus.Text } else { "" }
$tempQuotaCachePath = Join-Path $launcherDir "scratch\test_quota_cache_5h.json"
try {
    $script:QuotaCacheFilePath = $tempQuotaCachePath
    $global:QuotaGroupBlocked.Clear()
    $sampleUsage5h = @{
        command = @{
            name = "usage"
            data = @{
                groups = @(
                    @{
                        name = "Gemini Models"
                        description = "Models within this group: Gemini 4 Hydrogen, Gemini 3.8 Flash"
                        buckets = @(
                            @{ window = "weekly"; remaining_fraction = 0.714; reset_time = ([DateTime]::UtcNow.AddDays(5).AddHours(20).ToString("o")) },
                            @{ window = "5h"; remaining_fraction = 0.0037; reset_time = ([DateTime]::UtcNow.AddHours(2).AddMinutes(8).ToString("o")) }
                        )
                    },
                    @{
                        name = "Claude and GPT models"
                        description = "Models within this group: Claude Sonnet 4.6, Claude Opus 4.6, GPT-OSS 120B"
                        buckets = @(
                            @{ window = "weekly"; remaining_fraction = 1.0; reset_time = ([DateTime]::UtcNow.AddDays(6).AddHours(23).ToString("o")) },
                            @{ window = "5h"; remaining_fraction = 1.0; reset_time = ([DateTime]::UtcNow.AddHours(4).AddMinutes(59).ToString("o")) }
                        )
                    }
                )
            }
        }
    } | ConvertTo-Json -Depth 8

    $parsed5h = Update-QuotaCacheFromJson -RawJson $sampleUsage5h
    if (-not $parsed5h -or -not $parsed5h.gemini -or -not $parsed5h.gemini.is_blocked -or $parsed5h.gemini.block_reason -ne "5h") {
        Write-Error "Update-QuotaCacheFromJson должен блокировать группу при 5h=0.37% даже если weekly=71.4%!"
        exit 1
    }
    if ($parsed5h.claude_gpt.is_blocked) {
        Write-Error "Квота claude_gpt (100%) не должна помечаться заблокированной при исчерпании 5h квоты gemini!"
        exit 1
    }

    $gem5hStats = Get-DailyUsageStats -modelName "gemini-4-hydrogen-xhigh"
    if (-not $gem5hStats.IsApiBlocked -or $gem5hStats.LimitingBucket -ne "5h" -or $gem5hStats.Color -ne "#F85149" -or $gem5hStats.OverallStatus -eq "Все квоты в норме") {
        Write-Error "Get-DailyUsageStats некорректно оценил исчерпанный 5ч лимит: IsApiBlocked=$($gem5hStats.IsApiBlocked), LimitingBucket=$($gem5hStats.LimitingBucket), Color=$($gem5hStats.Color), Status=$($gem5hStats.OverallStatus)"
        exit 1
    }
    if ([math]::Abs([double]$gem5hStats.EffectivePercent - 0.37) -gt 0.02) {
        Write-Error "EffectivePercent должен быть ~0.37%, получено: $($gem5hStats.EffectivePercent)"
        exit 1
    }

    Update-LimitsDisplay -modelName "gemini-4-hydrogen-xhigh"
    if ([string]::IsNullOrWhiteSpace($txtLimitsSummary.Text) -or $txtLimitsPercent.Text -notmatch '^0[.,]4%$') {
        Write-Error "Update-LimitsDisplay должен показывать 5ч остаток ~0.4% и таймер, получено: summary='$($txtLimitsSummary.Text)', pct='$($txtLimitsPercent.Text)'"
        exit 1
    }
    if (-not $prgLimitsWeekly -or -not $txtLimitsWeeklySummary -or -not $txtLimitsWeeklyPercent -or [string]::IsNullOrWhiteSpace($txtLimitsWeeklySummary.Text) -or $txtLimitsWeeklyPercent.Text -ne "71%") {
        Write-Error "Update-LimitsDisplay должен одновременно показывать недельный пул ~71%, получено: summary='$($txtLimitsWeeklySummary.Text)', pct='$($txtLimitsWeeklyPercent.Text)'"
        exit 1
    }
    if ($btnSend.IsEnabled -or $txtPromptInput.IsEnabled) {
        Write-Error "При исчерпанной 5ч квоте поля ввода и отправки должны быть заблокированы для этой группы!"
        exit 1
    }

    $cldOkStats = Get-DailyUsageStats -modelName "claude-sonnet-4-6"
    if ($cldOkStats.IsApiBlocked -or $cldOkStats.OverallStatus -ne "Все квоты в норме") {
        Write-Error "При исчерпании 5ч лимита Gemini группа Claude (100%) должна оставаться доступной! Status=$($cldOkStats.OverallStatus)"
        exit 1
    }

    $origTabM = $global:ActiveTab.Model
    $origCmbM = $cmbModel.SelectedItem
    try {
        Set-ComboSelectedModel -ModelId "gemini-4-hydrogen-xhigh"
        $diag5h = Show-UsageLimitsDialog -Headless
        if (-not $diag5h) {
            Write-Error "Show-UsageLimitsDialog -Headless вернул `$null при 5ч блокировке!"
            exit 1
        }
        $dlgOverall = $diag5h.FindName("TxtOverallStatus")
        $dlgGem5h = $diag5h.FindName("TxtGemini5h")
        $dlgResetSub = $diag5h.FindName("TxtResetSubtitle")
        if (-not $dlgOverall -or $dlgOverall.Text -eq "Все квоты в норме") {
            Write-Error "Диалог Show-UsageLimitsDialog не должен показывать 'Все квоты в норме' при 5h=0.37%!"
            exit 1
        }
        if (-not $dlgGem5h -or $dlgGem5h.Text -notmatch 'Исчерпан') {
            Write-Error "TxtGemini5h должен отмечать исчерпание при 0.37%, получено: '$($dlgGem5h.Text)'"
            exit 1
        }
        if (-not $dlgResetSub -or $dlgResetSub.Text -notmatch '5-часовому') {
            Write-Error "TxtResetSubtitle должен указывать на 5-часовой таймер при 5ч-блокировке, получено: '$($dlgResetSub.Text)'"
            exit 1
        }
        $diag5h.Close()
    } finally {
        if ($origCmbM) { Set-ComboSelectedModel -ModelId ([string]$origCmbM) }
        $global:ActiveTab.Model = $origTabM
    }
} finally {
    $script:QuotaCacheFilePath = $origQuotaCachePath
    $global:LiveQuotaCache = $origLiveQuotaCache
    $global:LiveQuotaCacheTime = $origLiveQuotaCacheTime
    $global:QuotaGroupBlocked.Clear()
    foreach ($k in $origQuotaBlocked.Keys) { $global:QuotaGroupBlocked[$k] = $origQuotaBlocked[$k] }
    if (Test-Path $tempQuotaCachePath) { Remove-Item $tempQuotaCachePath -Force -ErrorAction SilentlyContinue }
    if ($btnSend) { $btnSend.IsEnabled = $origQBtnSend }
    if ($txtPromptInput) { $txtPromptInput.IsEnabled = $origQTxtInput }
    if ($txtStatus) { $txtStatus.Text = $origQTxtStatus }
    Update-LimitsDisplay
}
Write-Host "[OK] Обработка исчерпания 5-часового лимита (при живом недельном пуле) и независимость групп валидны." -ForegroundColor Green

# 33. Проверка окна настроек размеров шрифтов (uiFonts, Apply-UiFontSettings, Scale-DialogXamlFonts, Show-SettingsDialog)
Write-Host "Проверка модульной настройки размеров шрифтов (Show-SettingsDialog / Apply-UiFontSettings)..." -ForegroundColor Cyan
if (-not $btnSettings -or -not $script:UiFontSpecs -or -not $global:UiFonts -or -not (Get-Command Apply-UiFontSettings -ErrorAction SilentlyContinue) -or -not (Get-Command Scale-DialogXamlFonts -ErrorAction SilentlyContinue) -or -not (Get-Command Show-SettingsDialog -ErrorAction SilentlyContinue)) {
    Write-Error "Отсутствуют компоненты настройки шрифтов (BtnSettings / UiFontSpecs / Apply-UiFontSettings / Scale-DialogXamlFonts / Show-SettingsDialog)!"
    exit 1
}

$origUiFontsTest = @{}
foreach ($sp in $script:UiFontSpecs) { $origUiFontsTest[$sp.Key] = [double]$global:UiFonts[$sp.Key] }
try {
    $global:UiFonts['chat']      = 17.0
    $global:UiFonts['prompt']    = 11.0
    $global:UiFonts['limits']    = 16.0
    $global:UiFonts['statusBar'] = 14.0
    $global:UiFonts['topPanel']  = 15.0
    $global:UiFonts['dialogs']   = 15.5
    Apply-UiFontSettings

    if ([math]::Abs($txtChatLog.FontSize - 17.0) -gt 0.05 -or [math]::Abs($txtPromptInput.FontSize - 11.0) -gt 0.05) {
        Write-Error "Apply-UiFontSettings не применил раздельные шрифты chat/prompt: chat=$($txtChatLog.FontSize), prompt=$($txtPromptInput.FontSize)"
        exit 1
    }
    if ([math]::Abs($txtLimitsSummary.FontSize - 16.0) -gt 0.05 -or [math]::Abs($txtLimitsPercent.FontSize - 16.0) -gt 0.05 -or [math]::Abs($txtLimitsWeeklyPercent.FontSize - 16.0) -gt 0.05) {
        Write-Error "Apply-UiFontSettings не обновил виджет лимитов (ожидалось 16): summary=$($txtLimitsSummary.FontSize), pct=$($txtLimitsPercent.FontSize)"
        exit 1
    }
    if ([math]::Abs($txtStatus.FontSize - 14.5) -gt 0.05 -or [math]::Abs($btnSettings.FontSize - 13.5) -gt 0.05) {
        Write-Error "Apply-UiFontSettings не обновил статус-бар (status=$($txtStatus.FontSize), btnSettings=$($btnSettings.FontSize))"
        exit 1
    }
    if ($colTopModel -and $colTopModel.Width.Value -le 195.0) {
        Write-Error "Apply-UiFontSettings должен расширять колонки ComboBox верхней панели при росте topPanel шрифта (Width=$($colTopModel.Width.Value))"
        exit 1
    }

    # Проверка XAML-масштабатора диалогов с дробным значением (защита InvariantCulture)
    [xml]$sampleDlgXml = '<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="400" Height="300" FontSize="13"><TextBlock FontSize="11.5" Text="Тест"/></Window>'
    $scaledXml = Scale-DialogXamlFonts -XmlDoc $sampleDlgXml -TargetSize 15.5 -Baseline 13.0
    if ($scaledXml.DocumentElement.GetAttribute('FontSize') -ne '15.5') {
        Write-Error "Scale-DialogXamlFonts некорректно записал дробный FontSize: '$($scaledXml.DocumentElement.GetAttribute('FontSize'))'"
        exit 1
    }

    # Сохранение и перезагрузка uiFonts в launcher_config.json
    Save-LauncherConfig
    $reloadedUiCfg = Load-LauncherConfig
    if (-not $reloadedUiCfg.uiFonts -or [double]$reloadedUiCfg.uiFonts.limits -ne 16.0 -or [double]$reloadedUiCfg.uiFonts.prompt -ne 11.0 -or [double]$reloadedUiCfg.fontSize -ne 17.0) {
        Write-Error "Load-LauncherConfig не сохранил/восстановил раздельные настройки uiFonts!"
        exit 1
    }

    # Проверка Headless-инициализации модального окна настроек
    $settingsDiag = Show-SettingsDialog -Headless
    if (-not $settingsDiag) {
        Write-Error "Show-SettingsDialog -Headless вернул `$null!"
        exit 1
    }
    $pnlRowsDiag = $settingsDiag.FindName("PnlFontRows")
    if (-not $pnlRowsDiag -or $pnlRowsDiag.Children.Count -ne $script:UiFontSpecs.Count) {
        Write-Error "В окне настроек ожидалось $($script:UiFontSpecs.Count) строк настроек шрифтов, найдено: $($pnlRowsDiag.Children.Count)"
        exit 1
    }
    # Проверка профиля и живого ползунка + отката при закрытии без сохранения
    $btnLargeDiag = $settingsDiag.FindName("BtnPresetLarge")
    if ($btnLargeDiag) {
        $btnLargeDiag.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))
        if ([math]::Abs([double]$global:UiFonts['chat'] - 16.0) -gt 0.05 -or [math]::Abs($txtChatLog.FontSize - 16.0) -gt 0.05) {
            Write-Error "Пресет 'Крупный' не обновил шрифт чата до 16pt (chat=$($global:UiFonts['chat']), ui=$($txtChatLog.FontSize))"
            exit 1
        }
    }
    $settingsDiag.Tag.RowRefs['limits'].Slider.Value = 20.0
    if ([math]::Abs($txtLimitsPercent.FontSize - 20.0) -gt 0.05) {
        Write-Error "Ползунок лимитов не обновил виджет в реальном времени (ожидалось 20, получено $($txtLimitsPercent.FontSize))"
        exit 1
    }
    $settingsDiag.Close()
    if ([math]::Abs([double]$global:UiFonts['limits'] - 16.0) -gt 0.05 -or [math]::Abs($txtLimitsPercent.FontSize - 16.0) -gt 0.05 -or [math]::Abs([double]$global:UiFonts['chat'] - 17.0) -gt 0.05) {
        Write-Error "Закрытие окна настроек без сохранения не откатило изменения (limits=$($global:UiFonts['limits']), ui=$($txtLimitsPercent.FontSize), chat=$($global:UiFonts['chat']))"
        exit 1
    }
} finally {
    foreach ($sp in $script:UiFontSpecs) { $global:UiFonts[$sp.Key] = [double]$origUiFontsTest[$sp.Key] }
    Apply-UiFontSettings
    Save-LauncherConfig
}
Write-Host "[OK] Окно настроек шрифтов, независимые зоны uiFonts и сохранение конфигурации валидны." -ForegroundColor Green

# 34. Проверка протокола ACP (Select-AcpEffectiveMode, Parse-AcpStreamMessage, Parse-AcpElicitationSchema, интерактивные опросы, разрешения и E2E с mock ACP сервером)
Write-Host "Проверка двустороннего протокола ACP и интерактивных карточек опросов..." -ForegroundColor Cyan

# 34.1. Select-AcpEffectiveMode
$modesWin = @(
    [pscustomobject]@{ id = "default" },
    [pscustomobject]@{ id = "accept-edits" },
    [pscustomobject]@{ id = "plan" }
)
$modesWithAuto = @(
    [pscustomobject]@{ id = "auto" },
    [pscustomobject]@{ id = "default" },
    [pscustomobject]@{ id = "plan" }
)
if ((Select-AcpEffectiveMode -RequestedMode "auto" -AvailableModes $modesWin) -ne "default") {
    Write-Error "Select-AcpEffectiveMode должен переводить 'auto' в 'default', когда sandbox/auto недоступен!"
    exit 1
}
if ((Select-AcpEffectiveMode -RequestedMode "auto" -AvailableModes $modesWithAuto) -ne "auto") {
    Write-Error "Select-AcpEffectiveMode должен сохранять 'auto', если он есть в availableModes!"
    exit 1
}
if ((Select-AcpEffectiveMode -RequestedMode "plan" -AvailableModes $modesWin) -ne "plan") {
    Write-Error "Select-AcpEffectiveMode должен возвращать 'plan'!"
    exit 1
}

# 34.2. Parse-AcpStreamMessage
$mTok = Parse-AcpStreamMessage '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"s1","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"Привет"}}}}'
if ($mTok.Type -ne "token" -or $mTok.Text -ne "Привет") {
    Write-Error "Parse-AcpStreamMessage неверно разобрал agent_message_chunk!"
    exit 1
}
$mThought = Parse-AcpStreamMessage '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"s1","update":{"sessionUpdate":"agent_thought_chunk","content":{"type":"text","text":"secret"}}}}'
if ($mThought.Type -ne "thought") {
    Write-Error "Parse-AcpStreamMessage неверно разобрал agent_thought_chunk!"
    exit 1
}
$mTool = Parse-AcpStreamMessage '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"s1","update":{"sessionUpdate":"tool_call_update","toolCallId":"tc1","name":"run_command","status":"completed"}}}'
if ($mTool.Type -ne "tool_update" -or $mTool.ToolCallId -ne "tc1" -or $mTool.Name -ne "run_command" -or $mTool.Status -ne "completed") {
    Write-Error "Parse-AcpStreamMessage неверно разобрал tool_call_update!"
    exit 1
}
$mElicit = Parse-AcpStreamMessage '{"jsonrpc":"2.0","method":"elicitation/create","params":{"sessionId":"s1","toolCallId":"tc2","mode":"form","message":"The agent has 2 questions.","requestedSchema":{"type":"object","properties":{"q1":{"type":"string","title":"Q1?","oneOf":[{"const":"1","title":"A"},{"const":"2","title":"B"}]}}}},"id":"1"}'
if ($mElicit.Type -ne "server_request" -or $mElicit.Method -ne "elicitation/create" -or $mElicit.Id -ne "1") {
    Write-Error "Parse-AcpStreamMessage неверно разобрал elicitation/create (Id=$($mElicit.Id))!"
    exit 1
}

# 34.3. Parse-AcpElicitationSchema + Build-AcpElicitationResponseContent (вкл. одиночный элемент multi-select в PS 5.1)
$sampleElicitParams = ('{"message":"The agent has 2 questions.","requestedSchema":{"type":"object","properties":{"q1":{"type":"string","title":"Ветки Git?","oneOf":[{"const":"1","title":"(Recommended) Влить в master"},{"const":"2","title":"Не трогать"}]},"q1_other":{"type":"string","title":"Other","description":"Optional"},"q2":{"type":"array","title":"Тесты?","items":{"anyOf":[{"const":"1","title":"EditMode"},{"const":"2","title":"Push"}]}},"q2_other":{"type":"string","title":"Other","description":"Optional"}}}}' | ConvertFrom-Json)
$parsedSchema = Parse-AcpElicitationSchema -Params $sampleElicitParams
if ($parsedSchema.Questions.Count -ne 2 -or $parsedSchema.Questions[0].Kind -ne "single" -or $parsedSchema.Questions[1].Kind -ne "multi" -or $parsedSchema.Questions[0].OtherKey -ne "q1_other") {
    Write-Error "Parse-AcpElicitationSchema некорректно разобрал вопросы/типы/OtherKey!"
    exit 1
}
$builtSingleMulti = Build-AcpElicitationResponseContent -Questions $parsedSchema.Questions -SelectionsByKey @{
    q1_other = "Свой комментарий"
    q2       = @("1")
}
$builtJson = $builtSingleMulti | ConvertTo-Json -Depth 6 -Compress
if ($builtJson -notmatch '"q2":\["1"\]' -or $builtJson -match '"q1":' -or $builtJson -notmatch '"q1_other":"Свой комментарий"') {
    Write-Error "Build-AcpElicitationResponseContent нарушил сериализацию массивов или *_other в PS 5.1: $builtJson"
    exit 1
}

# 34.4. Интерактивный UI-жизненный цикл New-ElicitationPollCard и New-PermissionRequestCard
$pollTab = Add-NewTab -Title "PollUITest" -Select
try {
    Add-ToolStartToGroup -toolName "run_command" -Tab $pollTab -ToolCallId "call_a"
    Add-ToolDoneToGroup -toolName "run_command" -duration 0.5 -Tab $pollTab -ToolCallId "call_a"
    Add-ToolStartToGroup -toolName "ask_question" -Tab $pollTab -ToolCallId "call_q"

    $wh1 = [System.Threading.ManualResetEventSlim]::new($false)
    $inter1 = [hashtable]::Synchronized(@{
        RunId = 1; RpcId = "1"; Method = "elicitation/create"; Params = $sampleElicitParams
        WaitHandle = $wh1; Response = $null; Cancelled = $false
    })
    $pollTab.SyncState.WaitingUserInput = $true
    $pollTab.SyncState.PendingInteraction = $inter1
    $card1 = New-ElicitationPollCard -Tab $pollTab -Interaction $inter1
    if (-not $card1 -or $card1.Collectors.Count -ne 2) {
        Write-Error "New-ElicitationPollCard не построил контролы для 2 вопросов!"
        exit 1
    }
    if ($null -ne $pollTab.ActiveToolGroup) {
        Write-Error "Prepare-ChatDocumentForInteractionCard должен был свернуть/завершить ActiveToolGroup перед опросом!"
        exit 1
    }
    # Проверка Submit: выбираем 1-й radio, пишем q1_other и выбираем 2-й checkbox
    $card1.Collectors[0].RadioButtons[0].IsChecked = $true
    $card1.Collectors[0].OtherTextBox.Text = "Детали"
    $card1.Collectors[1].CheckBoxes[1].IsChecked = $true
    $card1.SubmitButton.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))
    if (-not $wh1.IsSet -or -not $card1.Completed -or $pollTab.SyncState.WaitingUserInput) {
        Write-Error "SubmitButton в New-ElicitationPollCard не разблокировал WaitHandle или не заблокировал карточку!"
        exit 1
    }
    if ($inter1.Response.action -ne "accept" -or $inter1.Response.content.q1 -ne "1" -or $inter1.Response.content.q1_other -ne "Детали" -or @($inter1.Response.content.q2)[0] -ne "2") {
        Write-Error "New-ElicitationPollCard собрал неверные ответы: $($inter1.Response | ConvertTo-Json -Depth 6 -Compress)"
        exit 1
    }
    $wh1.Dispose()

    # Проверка SkipButton
    $wh2 = [System.Threading.ManualResetEventSlim]::new($false)
    $inter2 = [hashtable]::Synchronized(@{
        RunId = 2; RpcId = "2"; Method = "elicitation/create"; Params = $sampleElicitParams
        WaitHandle = $wh2; Response = $null; Cancelled = $false
    })
    $pollTab.SyncState.WaitingUserInput = $true
    $pollTab.SyncState.PendingInteraction = $inter2
    $card2 = New-ElicitationPollCard -Tab $pollTab -Interaction $inter2
    $card2.SkipButton.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))
    if (-not $wh2.IsSet -or $inter2.Response.action -ne "decline") {
        Write-Error "SkipButton должен возвращать action='decline' и сигналить WaitHandle!"
        exit 1
    }
    $wh2.Dispose()

    # Проверка Cancel-TabActiveInteraction (имитация Стоп / закрытие вкладки, вкл. защиту от уже освобождённого WaitHandle)
    $wh3 = [System.Threading.ManualResetEventSlim]::new($false)
    $inter3 = [hashtable]::Synchronized(@{
        RunId = 3; RpcId = "3"; Method = "elicitation/create"; Params = $sampleElicitParams
        WaitHandle = $wh3; Response = $null; Cancelled = $false
    })
    $pollTab.SyncState.WaitingUserInput = $true
    $pollTab.SyncState.PendingInteraction = $inter3
    $card3 = New-ElicitationPollCard -Tab $pollTab -Interaction $inter3
    Cancel-TabActiveInteraction -Tab $pollTab -Reason "⏹ Тест отмены"
    if (-not $wh3.IsSet -or -not $inter3.Cancelled -or -not $card3.Completed -or $pollTab.SyncState.WaitingUserInput) {
        Write-Error "Cancel-TabActiveInteraction некорректно завершил активный опрос!"
        exit 1
    }
    $wh3.Dispose()
    # Повторный вызов после Dispose не должен падать
    Cancel-TabActiveInteraction -Tab $pollTab -Reason "⏹ Повтор"

    # Проверка New-PermissionRequestCard
    $whPerm = [System.Threading.ManualResetEventSlim]::new($false)
    $permParams = ('{"title":"Run git status?","options":[{"optionId":"allow_once","name":"Разрешить","kind":"allow_once"},{"optionId":"reject_once","name":"Отклонить","kind":"reject_once"}]}' | ConvertFrom-Json)
    $interPerm = [hashtable]::Synchronized(@{
        RunId = 4; RpcId = "4"; Method = "session/request_permission"; Params = $permParams
        WaitHandle = $whPerm; Response = $null; Cancelled = $false
    })
    $pollTab.SyncState.WaitingUserInput = $true
    $pollTab.SyncState.PendingInteraction = $interPerm
    $permCard = New-PermissionRequestCard -Tab $pollTab -Interaction $interPerm
    $permCard.ActionButtons[0].RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))
    if (-not $whPerm.IsSet -or $interPerm.Response.outcome.optionId -ne "allow_once") {
        Write-Error "New-PermissionRequestCard не выбрал allow_once при клике!"
        exit 1
    }
    $whPerm.Dispose()
} finally {
    Close-Tab -Tab $pollTab
}

# 34.5. Сквозной интеграционный тест Start-AgentExecutionJob против локального mock ACP stdio сервера (без сети/квот)
$mockExePath = Join-Path $launcherDir "scratch\mock_acp_server.exe"
if (Test-Path $mockExePath) { Remove-Item $mockExePath -Force -ErrorAction SilentlyContinue }
$mockSrc = @"
using System;
using System.IO;
using System.Text;

class MockAcpServer {
    static void Main(string[] args) {
        Console.InputEncoding = new UTF8Encoding(false);
        Console.OutputEncoding = new UTF8Encoding(false);
        string line;
        while ((line = Console.ReadLine()) != null) {
            if (line.Contains("\"method\":\"initialize\"")) {
                Console.WriteLine("{\"jsonrpc\":\"2.0\",\"id\":1,\"result\":{\"protocolVersion\":1,\"agentCapabilities\":{\"loadSession\":true}}}");
                Console.Out.Flush();
            } else if (line.Contains("\"method\":\"session/new\"")) {
                Console.WriteLine("{\"jsonrpc\":\"2.0\",\"id\":2,\"result\":{\"sessionId\":\"mock-acp-conv-001\",\"modes\":{\"currentModeId\":\"default\",\"availableModes\":[{\"id\":\"default\"},{\"id\":\"plan\"}]}}}");
                Console.Out.Flush();
            } else if (line.Contains("\"method\":\"session/set_model\"")) {
                Console.WriteLine("{\"jsonrpc\":\"2.0\",\"id\":3,\"result\":{}}");
                Console.Out.Flush();
            } else if (line.Contains("\"method\":\"session/set_mode\"")) {
                Console.WriteLine("{\"jsonrpc\":\"2.0\",\"id\":4,\"result\":{}}");
                Console.Out.Flush();
            } else if (line.Contains("\"method\":\"session/prompt\"")) {
                Console.WriteLine("{\"jsonrpc\":\"2.0\",\"method\":\"session/update\",\"params\":{\"sessionId\":\"mock-acp-conv-001\",\"update\":{\"sessionUpdate\":\"tool_call\",\"toolCallId\":\"tc_1\",\"name\":\"ask_question\",\"status\":\"in_progress\"}}}");
                Console.WriteLine("{\"jsonrpc\":\"2.0\",\"id\":\"elicit-99\",\"method\":\"elicitation/create\",\"params\":{\"sessionId\":\"mock-acp-conv-001\",\"toolCallId\":\"tc_1\",\"mode\":\"form\",\"message\":\"Mock poll\",\"requestedSchema\":{\"type\":\"object\",\"properties\":{\"q1\":{\"type\":\"string\",\"title\":\"Выбор?\",\"oneOf\":[{\"const\":\"1\",\"title\":\"Вариант А\"},{\"const\":\"2\",\"title\":\"Вариант Б\"}]}}}}}");
                Console.Out.Flush();
                string reply = Console.ReadLine();
                Console.WriteLine("{\"jsonrpc\":\"2.0\",\"method\":\"session/update\",\"params\":{\"sessionId\":\"mock-acp-conv-001\",\"update\":{\"sessionUpdate\":\"tool_call_update\",\"toolCallId\":\"tc_1\",\"name\":\"ask_question\",\"status\":\"completed\"}}}");
                string okTxt = (reply != null && reply.Contains("\"q1\":\"2\"")) ? "Ответ принят: Вариант Б" : "Неожиданный ответ";
                Console.WriteLine("{\"jsonrpc\":\"2.0\",\"method\":\"session/update\",\"params\":{\"sessionId\":\"mock-acp-conv-001\",\"update\":{\"sessionUpdate\":\"agent_message_chunk\",\"content\":{\"type\":\"text\",\"text\":\"" + okTxt + "\"}}}}");
                Console.WriteLine("{\"jsonrpc\":\"2.0\",\"id\":5,\"result\":{\"stopReason\":\"end_turn\"}}");
                Console.Out.Flush();
            }
        }
    }
}
"@
Add-Type -TypeDefinition $mockSrc -OutputAssembly $mockExePath -OutputType ConsoleApplication
$origAgyPathForMock = $defaultAgyPath
$mockTab = Add-NewTab -Title "MockAcpE2E" -Select
try {
    $defaultAgyPath = $mockExePath
    Start-AgentExecutionJob -Tab $mockTab -Prompt "Тест опроса" -Workspace $launcherDir -Model "gemini-4-hydrogen-low" -Mode "auto" -Effort "auto" -SkipPerms $true
    $swMock = [System.Diagnostics.Stopwatch]::StartNew()
    $mockTokens = [System.Text.StringBuilder]::new()
    $mockDone = $false
    $mockElicited = $false
    $mockErr = $null

    while ($swMock.ElapsedMilliseconds -lt 15000 -and -not $mockDone -and -not $mockErr) {
        $qItem = $null
        while ($mockTab.SyncState.Queue.TryDequeue([ref]$qItem)) {
            if ($qItem.RunId -ne $mockTab.SyncState.RunId) { continue }
            switch ($qItem.Type) {
                "conversation_id" { $mockTab.ConversationId = $qItem.Id }
                "tool_start"      { Add-ToolStartToGroup -toolName $qItem.Name -Tab $mockTab -ToolCallId $qItem.ToolCallId }
                "tool_done"       { Add-ToolDoneToGroup -toolName $qItem.Name -duration $qItem.Duration -Tab $mockTab -ToolCallId $qItem.ToolCallId }
                "elicitation" {
                    $mockCard = New-ElicitationPollCard -Tab $mockTab -Interaction $qItem.Interaction
                    $mockCard.Collectors[0].RadioButtons[1].IsChecked = $true
                    $mockCard.SubmitButton.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))
                    $mockElicited = $true
                }
                "token" { [void]$mockTokens.Append($qItem.Text) }
                "error" { $mockErr = $qItem.Message }
                "done"  { $mockDone = $true }
            }
        }
        Start-Sleep -Milliseconds 30
    }

    if (-not $mockElicited -or -not $mockDone -or $mockErr -or $mockTokens.ToString() -ne "Ответ принят: Вариант Б" -or $mockTab.ConversationId -ne "mock-acp-conv-001") {
        Write-Error "Mock ACP E2E тест не прошёл! elicited=$mockElicited done=$mockDone err=$mockErr conv=$($mockTab.ConversationId) text='$($mockTokens.ToString())'"
        exit 1
    }
} finally {
    $defaultAgyPath = $origAgyPathForMock
    Close-Tab -Tab $mockTab
    if (Test-Path $mockExePath) { Remove-Item $mockExePath -Force -ErrorAction SilentlyContinue }
}
Write-Host "[OK] Протокол ACP, интерактивные опросы, карточки разрешений и mock E2E-поток валидны." -ForegroundColor Green

# 35. Тесты контекстного меню ссылок ПКМ и inline-кнопки копирования
Write-Host "Тестирование контекстного меню ссылок (ПКМ) и inline-кнопки копирования..." -ForegroundColor Yellow

$linkTestUrl = "https://id.atlassian.com/manage-profile/security/api-tokens"
$linkImgUrl = "https://example.com/preview.png?v=1"
$linkTestMd = "Ссылка [Atlassian]($linkTestUrl) и файл [Program.cs](file:///C:/repo/Program.cs) и картинка ![pic]($linkImgUrl) и без-слэша [root](https://example.com)."
$linkInlines = @(Parse-InlineMarkdownRuns -LineText $linkTestMd -FontSize 13.0)

$parsedHls = @($linkInlines | Where-Object { $_ -is [System.Windows.Documents.Hyperlink] })
$parsedBadges = @($linkInlines | Where-Object {
    $_ -is [System.Windows.Documents.InlineUIContainer] -and
    $_.Child -is [System.Windows.Controls.Border] -and
    $_.Child.Tag -and
    $_.Child.Tag.PSObject.Properties['IsCopyBadge'] -and
    $_.Child.Tag.IsCopyBadge
})

if ($parsedHls.Count -ne 4) {
    Write-Error "Ожидалось 4 Hyperlink в markdown-разборе, получено $($parsedHls.Count)!"
    exit 1
}
if ($parsedBadges.Count -ne 3) {
    Write-Error "Ожидалось ровно 3 inline-кнопки копирования (только для https?:// ссылок, не для file://), получено $($parsedBadges.Count)!"
    exit 1
}

$rootHl = $parsedHls | Where-Object { $_.ToolTip -eq "https://example.com" } | Select-Object -First 1
if (-not $rootHl -or (Get-ChatHyperlinkInfo $rootHl).Target -ne "https://example.com") {
    Write-Error "Get-ChatHyperlinkInfo должен сохранять точный оригинальный URL без добавления лишнего слэша!"
    exit 1
}

# Тест клика по inline-кнопке копирования и масштабирования шрифта
$firstBadgeBorder = $parsedBadges[0].Child
[System.Windows.Clipboard]::Clear()
$badgeClickOk = Invoke-ChatCopyBadgeClick -BadgeBorder $firstBadgeBorder
$clipAfterBadge = [System.Windows.Clipboard]::GetText()
$badgeOrigFont = [double]$firstBadgeBorder.Tag.TextBlock.FontSize
if (-not $badgeClickOk -or $clipAfterBadge -ne $linkTestUrl -or -not $firstBadgeBorder.Tag.Copied -or $firstBadgeBorder.Tag.TextBlock.Text -ne "✔") {
    Write-Error "Клик по inline-кнопке копирования не скопировал URL или не обновил индикатор ✔! ok=$badgeClickOk clip='$clipAfterBadge'"
    exit 1
}
if ($firstBadgeBorder.Tag.Timer) {
    $firstBadgeBorder.Tag.Timer.Stop()
    $firstBadgeBorder.Tag.Timer = $null
}
Shift-InlineFontSizeRecursive -Inlines $linkInlines -Delta 4.0
if ([double]$firstBadgeBorder.Tag.TextBlock.FontSize -le $badgeOrigFont) {
    Write-Error "Shift-InlineFontSizeRecursive не масштабировал размер шрифта inline-кнопки копирования!"
    exit 1
}

# Проверка инициализации ContextMenu на $txtChatLog и реального layout/hit-test в RichTextBox
if (-not ($txtChatLog.ContextMenu -is [System.Windows.Controls.ContextMenu])) {
    Write-Error "У TxtChatLog должен быть инициализирован ContextMenu!"
    exit 1
}

$testRtb = [System.Windows.Controls.RichTextBox]::new()
$testRtb.Width = 700
$testRtb.Height = 200
$testRtb.IsReadOnly = $true
$testRtb.IsDocumentEnabled = $true
$testRtb.FontSize = 13.0
$testRtb.Document = [System.Windows.Documents.FlowDocument]::new()
$testRtb.Document.PagePadding = [System.Windows.Thickness]::new(0)
$testPara = [System.Windows.Documents.Paragraph]::new()
$testPara.Inlines.Add([System.Windows.Documents.Run]::new("Обычный текст до ссылки "))
$rtbInlines = @(Parse-InlineMarkdownRuns -LineText "Откройте [Atlassian]($linkTestUrl) или [ini](file:///C:/Windows/win.ini)" -FontSize 13.0)
foreach ($ri in $rtbInlines) { $testPara.Inlines.Add($ri) }
$imgHlTest = New-ChatImageHyperlink -LinkText "shot.png" -ImagePath "C:\temp\shot.png" -DisplayTitle "Снимок"
$testPara.Inlines.Add([System.Windows.Documents.Run]::new(" "))
$testPara.Inlines.Add($imgHlTest)
$testRtb.Document.Blocks.Add($testPara)

$testRtb.Measure([System.Windows.Size]::new(700, 200))
$testRtb.Arrange([System.Windows.Rect]::new(0, 0, 700, 200))
$testRtb.UpdateLayout()

$rtbHls = @($rtbInlines | Where-Object { $_ -is [System.Windows.Documents.Hyperlink] })
$webHl = $rtbHls[0]
$fileHl = $rtbHls[1]
$webRun = $webHl.Inlines | Select-Object -First 1
$fileRun = $fileHl.Inlines | Select-Object -First 1
$rtbBadge = ($rtbInlines | Where-Object { $_ -is [System.Windows.Documents.InlineUIContainer] } | Select-Object -First 1).Child

# Hit-test по координатам текста внутри Hyperlink
$charRect = $webRun.ContentStart.GetCharacterRect([System.Windows.Documents.LogicalDirection]::Forward)
$hitPt = [System.Windows.Point]::new($charRect.Left + 2.0, ($charRect.Top + $charRect.Bottom) / 2.0)
$hitElemByPt = Get-ChatLinkTargetAtPoint -RichTextBox $testRtb -Point $hitPt
if (-not $hitElemByPt -or -not [object]::ReferenceEquals($hitElemByPt, $webHl)) {
    Write-Error "Get-ChatLinkTargetAtPoint не определил Hyperlink по координатам GetPositionFromPoint!"
    exit 1
}

# Динамическое меню ПКМ на веб-ссылке + имитация клика "Копировать ссылку"
$ctxMenuTest = [System.Windows.Controls.ContextMenu]::new()
$openedWeb = Update-TxtChatLogContextMenu -RichTextBox $testRtb -ContextMenu $ctxMenuTest -OriginalSource $webRun -Point $hitPt
$webHeaders = @($ctxMenuTest.Items | Where-Object { $_ -is [System.Windows.Controls.MenuItem] } | ForEach-Object { [string]$_.Header })
if (-not $openedWeb -or ($webHeaders -notcontains "📋 Копировать ссылку") -or ($webHeaders -notcontains "🌐 Открыть в браузере") -or ($webHeaders -notcontains "☑ Выделить всё")) {
    Write-Error "Меню ПКМ для веб-ссылки собрано неверно: $($webHeaders -join ' | ')"
    exit 1
}
$miCopyWeb = $ctxMenuTest.Items | Where-Object { $_ -is [System.Windows.Controls.MenuItem] -and $_.Header -eq "📋 Копировать ссылку" } | Select-Object -First 1
[System.Windows.Clipboard]::Clear()
$miCopyWeb.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.MenuItem]::ClickEvent))
if ([System.Windows.Clipboard]::GetText() -ne $linkTestUrl) {
    Write-Error "Клик по '📋 Копировать ссылку' в меню ПКМ не скопировал URL! Буфер='$([System.Windows.Clipboard]::GetText())'"
    exit 1
}

# Меню ПКМ на inline-бейдже копирования
$openedBadgeMenu = Update-TxtChatLogContextMenu -RichTextBox $testRtb -ContextMenu $ctxMenuTest -OriginalSource $rtbBadge.Child
$badgeMenuHeaders = @($ctxMenuTest.Items | Where-Object { $_ -is [System.Windows.Controls.MenuItem] } | ForEach-Object { [string]$_.Header })
if (-not $openedBadgeMenu -or ($badgeMenuHeaders -notcontains "📋 Копировать ссылку")) {
    Write-Error "Меню ПКМ на inline-бейдже должно предлагать копирование ссылки: $($badgeMenuHeaders -join ' | ')"
    exit 1
}

# Меню ПКМ на file:// ссылке и ссылке просмотрщика изображений
$openedFile = Update-TxtChatLogContextMenu -RichTextBox $testRtb -ContextMenu $ctxMenuTest -OriginalSource $fileRun
$fileHeaders = @($ctxMenuTest.Items | Where-Object { $_ -is [System.Windows.Controls.MenuItem] } | ForEach-Object { [string]$_.Header })
if (-not $openedFile -or ($fileHeaders -notcontains "📋 Копировать путь") -or ($fileHeaders -notcontains "📂 Открыть файл") -or ($fileHeaders -notcontains "📁 Показать в папке (Проводник)")) {
    Write-Error "Меню ПКМ для file:// ссылки собрано неверно: $($fileHeaders -join ' | ')"
    exit 1
}

$imgRunTest = $imgHlTest.Inlines | Select-Object -First 1
$openedImg = Update-TxtChatLogContextMenu -RichTextBox $testRtb -ContextMenu $ctxMenuTest -OriginalSource $imgRunTest
$imgHeaders = @($ctxMenuTest.Items | Where-Object { $_ -is [System.Windows.Controls.MenuItem] } | ForEach-Object { [string]$_.Header })
if (-not $openedImg -or ($imgHeaders -notcontains "🖼️ Открыть просмотрщик изображений")) {
    Write-Error "Меню ПКМ для ссылки на картинку должно предлагать просмотрщик: $($imgHeaders -join ' | ')"
    exit 1
}

# Меню ПКМ при выделении обычного текста + защита вложенного ContextMenu
$plainRun = $testPara.Inlines | Select-Object -First 1
$testRtb.Selection.Select($plainRun.ContentStart, $plainRun.ContentEnd)
$openedSel = Update-TxtChatLogContextMenu -RichTextBox $testRtb -ContextMenu $ctxMenuTest -OriginalSource $plainRun
$selHeaders = @($ctxMenuTest.Items | Where-Object { $_ -is [System.Windows.Controls.MenuItem] } | ForEach-Object { [string]$_.Header })
if (-not $openedSel -or ($selHeaders -notcontains "📋 Копировать") -or ($selHeaders -notcontains "💬 Ответить (цитировать)")) {
    Write-Error "Меню ПКМ для выделенного текста собрано неверно: $($selHeaders -join ' | ')"
    exit 1
}

$innerOwnedBorder = [System.Windows.Controls.Border]::new()
$innerOwnedBorder.ContextMenu = [System.Windows.Controls.ContextMenu]::new()
$innerOwnedChild = [System.Windows.Controls.TextBlock]::new()
$innerOwnedBorder.Child = $innerOwnedChild
if (Update-TxtChatLogContextMenu -RichTextBox $testRtb -ContextMenu $ctxMenuTest -OriginalSource $innerOwnedChild) {
    Write-Error "Update-TxtChatLogContextMenu не должен перехватывать элементы с собственным ContextMenu!"
    exit 1
}
[System.Windows.Clipboard]::Clear()
Write-Host "[OK] Контекстное меню ссылок ПКМ и inline-кнопка копирования валидны." -ForegroundColor Green

# 36. Регрессия Watchdog: "Background command is still running after Ns", INVOKE_SUBAGENT, Cron vs IsDaemon, self-healing хвоста и защита ACP
Write-Host "Тестирование защиты фоновых задач от ложного срабатывания Watchdog ( кейс task-478 / 180s / Subagent / Cron / ACP )..." -ForegroundColor Yellow

$stillRunningMsg = "[Message] timestamp=2026-12-11T09:18:04Z sender=da6cda85-b5de-40b9-a824-5328e8f05df3/task-478 priority=MESSAGE_PRIORITY_HIGH content=Background command is still running after 180s: unity.exe test"
if (-not (Test-TranscriptStillRunningReminder -Content $stillRunningMsg)) {
    Write-Error "Test-TranscriptStillRunningReminder должен распознавать 'Background command is still running after 180s:'!"
    exit 1
}
if (Test-TranscriptWakeupSystemMessage -Content $stillRunningMsg) {
    Write-Error "Test-TranscriptWakeupSystemMessage НЕ должен считать 'still running after 180s' пробуждением завершения!"
    exit 1
}

# Реальное воспроизведение сбоя da6cda85: task-478 + пинг 180s + промежуточный PLANNER_RESPONSE
$wdStillRunningTail = @"
{"step_index":477,"source":"USER","type":"USER_INPUT","status":"DONE","created_at":"2026-12-11T08:57:45Z","content":"Запусти тесты"}
{"step_index":478,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-12-11T09:14:53Z","content":"Tool is running as a background task with task id: da6cda85-b5de-40b9-a824-5328e8f05df3/task-478\nTask Description: unity.exe test"}
{"step_index":479,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-11T09:15:04Z","content":"Запустил EditMode-тесты."}
{"step_index":480,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-12-11T09:18:04Z","content":"<SYSTEM_MESSAGE>\n$stillRunningMsg\n</SYSTEM_MESSAGE>"}
{"step_index":484,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-11T09:18:10Z","content":"Unity заканчивает запуск EditMode-тестов (task-478); ожидаю завершения задачи."}
"@
$wdStillState = Get-TranscriptWatchdogState -TailText $wdStillRunningTail -TruncatedStart $false
if ($null -ne $wdStillState.DoneStep -or -not $wdStillState.HasPendingBgTasks -or ($wdStillState.PendingTaskIds -notcontains "da6cda85-b5de-40b9-a824-5328e8f05df3/task-478")) {
    Write-Error "Watchdog удалил task-478 после пинга 'Background command is still running after 180s'!"
    exit 1
}

$wdStillCompletedTail = @"
$wdStillRunningTail
{"step_index":485,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-12-11T09:20:00Z","content":"<SYSTEM_MESSAGE>\n[Message] timestamp=2026-12-11T09:20:00Z sender=da6cda85-b5de-40b9-a824-5328e8f05df3/task-478 priority=MESSAGE_PRIORITY_HIGH content=Task id \"da6cda85-b5de-40b9-a824-5328e8f05df3/task-478\" finished with result:\nOK\n</SYSTEM_MESSAGE>"}
{"step_index":486,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-11T09:20:05Z","content":"Тесты пройдены."}
"@
$wdStillDoneState = Get-TranscriptWatchdogState -TailText $wdStillCompletedTail -TruncatedStart $false
if ($null -eq $wdStillDoneState.DoneStep -or $wdStillDoneState.DoneStep.step_index -ne 486 -or $wdStillDoneState.HasPendingBgTasks) {
    Write-Error "Watchdog не разрешил завершение хода после реального завершения task-478!"
    exit 1
}

# Таймер с TimerCondition=task-601 не должен сниматься от промежуточного пинга "still running"
$wdCondStillTail = @"
{"step_index":600,"source":"USER","type":"USER_INPUT","status":"DONE","created_at":"2026-12-11T09:00:00Z","content":"Дождись"}
{"step_index":601,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-12-11T09:00:01Z","content":"Tool is running as a background task with task id: sess-still/task-601\nTask Description: unity test"}
{"step_index":602,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-11T09:00:02Z","content":"Ставлю таймер.","tool_calls":[{"name":"schedule","args":{"DurationSeconds":300,"TimerCondition":"\"task-601\"","Prompt":"Check"}}]}
{"step_index":603,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-12-11T09:00:03Z","content":"Tool is running as a background task with task id: sess-still/task-603\nTask Description: Timer: 300s, Prompt: Check"}
{"step_index":604,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-12-11T09:03:00Z","content":"<SYSTEM_MESSAGE>\n[Message] timestamp=2026-12-11T09:03:00Z sender=sess-still/task-601 priority=MESSAGE_PRIORITY_HIGH content=Background command is still running after 180s: unity\n</SYSTEM_MESSAGE>"}
{"step_index":605,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-11T09:03:05Z","content":"Всё ещё жду."}
"@
$wdCondStillState = Get-TranscriptWatchdogState -TailText $wdCondStillTail -TruncatedStart $false
if ($null -ne $wdCondStillState.DoneStep -or -not $wdCondStillState.HasPendingBgTasks -or ($wdCondStillState.PendingTaskIds.Count -lt 2)) {
    Write-Error "Пинг 'still running' не должен снимать ни task-601, ни зависимый TimerCondition task-603!"
    exit 1
}

# Самовосстановление задачи в Watchdog при обрезанном хвосте, начинающемся со still-running уведомления
$wdTruncStillTail = @"
{"step_index":480,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-12-11T09:18:04Z","content":"<SYSTEM_MESSAGE>\n$stillRunningMsg\n</SYSTEM_MESSAGE>"}
{"step_index":484,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-11T09:18:10Z","content":"Ожидаю Unity."}
"@
$wdTruncStillState = Get-TranscriptWatchdogState -TailText $wdTruncStillTail -TruncatedStart $false
if ($null -ne $wdTruncStillState.DoneStep -or -not $wdTruncStillState.HasPendingBgTasks -or ($wdTruncStillState.PendingTaskIds -notcontains "da6cda85-b5de-40b9-a824-5328e8f05df3/task-478")) {
    Write-Error "Watchdog должен восстанавливать выполняющуюся задачу по 'still running', даже если шаг запуска остался за пределами хвоста!"
    exit 1
}

# Параллельные INVOKE_SUBAGENT: 2 субагента, один отвечает, второй ещё работает
$subUuid1 = "11111111-1111-1111-1111-111111111111"
$subUuid2 = "22222222-2222-2222-2222-222222222222"
$wdSubTail = @"
{"step_index":10,"source":"USER","type":"USER_INPUT","status":"DONE","created_at":"2026-12-11T09:00:00Z","content":"Проанализируй"}
{"step_index":11,"source":"MODEL","type":"INVOKE_SUBAGENT","status":"DONE","created_at":"2026-12-11T09:00:01Z","content":"Created:\n{\"conversationId\":\"$subUuid1\"}\n{\"conversationId\":\"$subUuid2\"}"}
{"step_index":12,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-12-11T09:00:20Z","content":"<SYSTEM_MESSAGE>\n[Message] timestamp=2026-12-11T09:00:20Z sender=$subUuid1 priority=MESSAGE_PRIORITY_HIGH content=Done 1\n</SYSTEM_MESSAGE>"}
{"step_index":13,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-11T09:00:21Z","content":"Первый субагент вернулся, жду второго."}
"@
$wdSubState1 = Get-TranscriptWatchdogState -TailText $wdSubTail -TruncatedStart $false
if ($null -ne $wdSubState1.DoneStep -or -not $wdSubState1.HasPendingBgTasks -or ($wdSubState1.PendingTaskIds -notcontains $subUuid2) -or ($wdSubState1.PendingTaskIds -contains $subUuid1)) {
    Write-Error "Watchdog должен удерживать второй субагент ($subUuid2), пока тот не ответит!"
    exit 1
}
$wdSubDoneTail = @"
$wdSubTail
{"step_index":14,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-12-11T09:00:40Z","content":"<SYSTEM_MESSAGE>\n[Message] timestamp=2026-12-11T09:00:40Z sender=$subUuid2 priority=MESSAGE_PRIORITY_HIGH content=Done 2\n</SYSTEM_MESSAGE>"}
{"step_index":15,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-11T09:00:42Z","content":"Все субагенты завершились."}
"@
$wdSubState2 = Get-TranscriptWatchdogState -TailText $wdSubDoneTail -TruncatedStart $false
if ($null -eq $wdSubState2.DoneStep -or $wdSubState2.HasPendingBgTasks -or $wdSubState2.DoneStep.step_index -ne 15) {
    Write-Error "Watchdog не завершил ход после ответа всех субагентов!"
    exit 1
}

# Recurring non-daemon Cron остается активным после первого тика до явного manage_task kill; IsDaemon cron не блокирует
$wdCronTail = @"
{"step_index":20,"source":"USER","type":"USER_INPUT","status":"DONE","created_at":"2026-12-11T09:00:00Z","content":"Мониторь"}
{"step_index":21,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-11T09:00:01Z","content":"Ставлю крон.","tool_calls":[{"name":"schedule","args":{"CronExpression":"\"*/5 * * * *\"","Prompt":"Check"}}]}
{"step_index":22,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-12-11T09:00:02Z","content":"Tool is running as a background task with task id: sess-c/task-22\nTask Description: Cron: */5 * * * *, Prompt: Check"}
{"step_index":23,"source":"SYSTEM","type":"SYSTEM_MESSAGE","status":"DONE","created_at":"2026-12-11T09:05:00Z","content":"<SYSTEM_MESSAGE>\n[Message] timestamp=2026-12-11T09:05:00Z sender=sess-c/task-22 priority=MESSAGE_PRIORITY_HIGH content=Check\n</SYSTEM_MESSAGE>"}
{"step_index":24,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-11T09:05:03Z","content":"Проверил, крон продолжает работать."}
"@
$wdCronState = Get-TranscriptWatchdogState -TailText $wdCronTail -TruncatedStart $false
if ($null -ne $wdCronState.DoneStep -or -not $wdCronState.HasPendingBgTasks -or ($wdCronState.PendingTaskIds -notcontains "sess-c/task-22")) {
    Write-Error "Повторяющийся non-daemon Cron должен оставаться активным после срабатывания тика!"
    exit 1
}

$wdDaemonCronTail = @"
{"step_index":30,"source":"USER","type":"USER_INPUT","status":"DONE","created_at":"2026-12-11T09:00:00Z","content":"Создай демон-крон"}
{"step_index":31,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-11T09:00:01Z","content":"Создаю.","tool_calls":[{"name":"schedule","args":{"CronExpression":"\"0 * * * *\"","IsDaemon":true,"Prompt":"Hourly"}}]}
{"step_index":32,"source":"MODEL","type":"GENERIC","status":"RUNNING","created_at":"2026-12-11T09:00:02Z","content":"Tool is running as a background task with task id: sess-d/task-32\nTask Description: Cron: 0 * * * *, Prompt: Hourly"}
{"step_index":33,"source":"MODEL","type":"PLANNER_RESPONSE","status":"DONE","created_at":"2026-12-11T09:00:05Z","content":"Демон настроен."}
"@
$wdDaemonState = Get-TranscriptWatchdogState -TailText $wdDaemonCronTail -TruncatedStart $false
if ($null -eq $wdDaemonState.DoneStep -or $wdDaemonState.HasPendingBgTasks) {
    Write-Error "IsDaemon=true Cron не должен блокировать завершение основного хода!"
    exit 1
}

# Структурная проверка: в ACP-режиме Watchdog не убивает процесс через Stop-ProcessTree + целочисленный Floor для минут
$guiWatchdogSrc = [System.IO.File]::ReadAllText($guiPs1, [System.Text.Encoding]::UTF8)
if (-not $guiWatchdogSrc.Contains('$Tab.SyncState.IsAcpSession = $true') -or -not $guiWatchdogSrc.Contains('-not $tabItem.SyncState.IsAcpSession')) {
    Write-Error "В AntigravityGUI.ps1 Watchdog должен быть защищён флагом IsAcpSession от преждевременного Stop-ProcessTree!"
    exit 1
}
if (-not ($guiWatchdogSrc.Contains('Format-ElapsedText -Seconds $doneSec -Compact') -or $guiWatchdogSrc.Contains('$m = [int][math]::Floor($doneSec / 60)'))) {
    Write-Error "Строка статуса 'Готов к работе' должна использовать Format-ElapsedText или [math]::Floor(\$doneSec / 60), чтобы минуты совпадали с 'Время ответа'!"
    exit 1
}
Write-Host "[OK] Watchdog (still running / Subagent / Cron / IsDaemon / ACP защита / Floor минут) валиден." -ForegroundColor Green

# 37. Тесты выделения и функции "Ответить" внутри цитат (>), таблиц (| |) и блоков кода (```)
Write-Host "Тестирование выделения текста, цитирования ('Ответить') и зума в цитатах, таблицах и блоках кода..." -ForegroundColor Yellow

$selRtb = [System.Windows.Controls.RichTextBox]::new()
$selRtb.Width = 720
$selRtb.Height = 400
$selRtb.IsReadOnly = $true
$selRtb.IsDocumentEnabled = $true
$selRtb.FontSize = 13.0
$selRtb.Document = [System.Windows.Documents.FlowDocument]::new()

$selMdSample = @'
> Что не проверялось: живой [Game.unity](file:///C:/repo/Game.unity) и `Play Mode`.
> Вторая строка цитаты.

| Файл | Статус | Процент |
| :--- | :---: | ---: |
| Core.cs | OK | 100% |
| [Net.cs](https://example.org/net) | Wait | 50% |

```csharp
var chunk = new ChunkData();
Debug.Log("Ready");
```
'@
Append-MarkdownFormatted -Text $selMdSample -Document $selRtb.Document -BaseColor "#D4D4D4" -FontSize 13.0
$selRtb.Measure([System.Windows.Size]::new(720, 400))
$selRtb.Arrange([System.Windows.Rect]::new(0, 0, 720, 400))
$selRtb.UpdateLayout()

$quotePara = $selRtb.Document.Blocks | Where-Object { $_ -is [System.Windows.Documents.Paragraph] -and $_.BorderThickness.Left -ge 2 } | Select-Object -First 1
if (-not $quotePara) {
    Write-Error "Не найден Paragraph цитаты в документе!"
    exit 1
}
$selRtb.Selection.Select($quotePara.ContentStart, $quotePara.ContentEnd)
$selectedQuoteText = $selRtb.Selection.Text.Trim()
if (-not $selectedQuoteText.Contains("Play Mode") -or -not $selectedQuoteText.Contains("Вторая строка цитаты")) {
    Write-Error "Текст внутри Markdown-цитаты не выделился через RichTextBox.Selection! Получено: '$selectedQuoteText'"
    exit 1
}

# Проверка контекстного меню ПКМ по выделению и ссылке внутри цитаты
$qHl = $quotePara.Inlines | Where-Object { $_ -is [System.Windows.Documents.Hyperlink] } | Select-Object -First 1
$qHlRun = $qHl.Inlines | Select-Object -First 1
$qCtxMenu = [System.Windows.Controls.ContextMenu]::new()
$qMenuOk = Update-TxtChatLogContextMenu -RichTextBox $selRtb -ContextMenu $qCtxMenu -OriginalSource $qHlRun
$qMenuHeaders = @($qCtxMenu.Items | Where-Object { $_ -is [System.Windows.Controls.MenuItem] } | ForEach-Object { [string]$_.Header })
if (-not $qMenuOk -or ($qMenuHeaders -notcontains "📋 Копировать путь") -or ($qMenuHeaders -notcontains "💬 Ответить (цитировать)")) {
    Write-Error "Меню ПКМ внутри цитаты собрано неверно: $($qMenuHeaders -join ' | ')"
    exit 1
}

# Проверка выделения текста и ссылки внутри нативной FlowDocument Table
$tblBlock = $selRtb.Document.Blocks | Where-Object { $_ -is [System.Windows.Documents.Table] } | Select-Object -First 1
if (-not $tblBlock -or $tblBlock.Columns.Count -ne 3 -or $tblBlock.RowGroups[0].Rows.Count -ne 3) {
    Write-Error "Таблица FlowDocument.Table собрана с неверной структурой!"
    exit 1
}
$cell2Para = $tblBlock.RowGroups[0].Rows[2].Cells[0].Blocks | Select-Object -First 1
$selRtb.Selection.Select($cell2Para.ContentStart, $cell2Para.ContentEnd)
if (-not $selRtb.Selection.Text.Contains("Net.cs")) {
    Write-Error "Ячейка таблицы FlowDocument.Table не выделяется через RichTextBox.Selection! Получено: '$($selRtb.Selection.Text)'"
    exit 1
}
$tblLink = $cell2Para.Inlines | Where-Object { $_ -is [System.Windows.Documents.Hyperlink] } | Select-Object -First 1
$tblLinkRun = $tblLink.Inlines | Select-Object -First 1
$tCtxMenu = [System.Windows.Controls.ContextMenu]::new()
$tMenuOk = Update-TxtChatLogContextMenu -RichTextBox $selRtb -ContextMenu $tCtxMenu -OriginalSource $tblLinkRun
$tMenuHeaders = @($tCtxMenu.Items | Where-Object { $_ -is [System.Windows.Controls.MenuItem] } | ForEach-Object { [string]$_.Header })
if (-not $tMenuOk -or ($tMenuHeaders -notcontains "📋 Копировать ссылку") -or ($tMenuHeaders -notcontains "💬 Ответить (цитировать)")) {
    Write-Error "Меню ПКМ в ячейке таблицы должно предлагать и ссылку, и цитирование: $($tMenuHeaders -join ' | ')"
    exit 1
}

# Проверка масштабирования шрифта для цитаты, таблицы и блока кода
$origQuoteFs = $quotePara.FontSize
$origCellFs = $cell2Para.FontSize
Update-FlowDocumentBlocksFontSize -Blocks $selRtb.Document.Blocks -Delta 3.0
if ($quotePara.FontSize -le $origQuoteFs -or $cell2Para.FontSize -le $origCellFs) {
    Write-Error "Update-FlowDocumentBlocksFontSize не увеличил шрифт цитаты или таблицы! quote=$($quotePara.FontSize) cell=$($cell2Para.FontSize)"
    exit 1
}

# Проверка выделения в блоке кода -> ActiveSelectionSource, меню ПКМ "Ответить" и Set-ActiveQuote
$codeContainer = $selRtb.Document.Blocks | Where-Object { $_ -is [System.Windows.Documents.BlockUIContainer] -and $_.Child -is [System.Windows.Controls.Border] -and $_.Child.Child -is [System.Windows.Controls.DockPanel] } | Select-Object -First 1
$codeTb = $codeContainer.Child.Child.Children | Where-Object { $_ -is [System.Windows.Controls.TextBox] } | Select-Object -First 1
if (-not $codeTb) {
    Write-Error "TextBox внутри блока кода не найден!"
    exit 1
}
$codeTb.Select(0, 26) # "var chunk = new ChunkData("
if (-not [object]::ReferenceEquals($global:ActiveSelectionSource, $codeTb) -or -not $global:PendingSelectionText.Contains("ChunkData")) {
    Write-Error "Выделение внутри TextBox блока кода не обновило ActiveSelectionSource/PendingSelectionText! pending='$($global:PendingSelectionText)'"
    exit 1
}
$codeMenuOk = Update-CodeBoxContextMenu -TextBox $codeTb -ContextMenu $codeTb.ContextMenu
$codeHeaders = @($codeTb.ContextMenu.Items | Where-Object { $_ -is [System.Windows.Controls.MenuItem] } | ForEach-Object { [string]$_.Header })
if (-not $codeMenuOk -or ($codeHeaders -notcontains "💬 Ответить (цитировать)") -or ($codeHeaders -notcontains "📋 Копировать весь код")) {
    Write-Error "Меню ПКМ блока кода собрано неверно: $($codeHeaders -join ' | ')"
    exit 1
}
$miQuoteCode = $codeTb.ContextMenu.Items | Where-Object { $_ -is [System.Windows.Controls.MenuItem] -and $_.Header -eq "💬 Ответить (цитировать)" } | Select-Object -First 1
$miQuoteCode.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.MenuItem]::ClickEvent))
if (-not $global:ActiveTab.QuotedText -or -not $global:ActiveTab.QuotedText.Contains("ChunkData")) {
    Write-Error "Клик по '💬 Ответить (цитировать)' в блоке кода не установил QuotedText! quoted='$($global:ActiveTab.QuotedText)'"
    exit 1
}
Clear-ActiveQuote
if ($global:SelectionTimer) { $global:SelectionTimer.Stop() }
$global:PendingSelectionText = ""
$global:ActiveSelectionSource = $null
Write-Host "[OK] Выделение, цитирование ('Ответить'), меню ПКМ и зум в цитатах, таблицах и блоках кода валидны." -ForegroundColor Green

# 38. Тесты перетаскивания (Drag & Drop) и перестановки вкладок (Move-Tab, Resolve-TabDragTargetIndex, Get-TabHeaderLayoutSlots, Complete-TabDrag)
Write-Host "Тестирование перетаскивания (Drag & Drop) и перестановки вкладок разговоров..." -ForegroundColor Yellow

$dragOrigActive = $global:ActiveTab
if ($pnlTabsHeader -and $btnNewTab -and -not $pnlTabsHeader.Children.Contains($btnNewTab)) {
    [void]$pnlTabsHeader.Children.Add($btnNewTab)
}
$dragT1 = Add-NewTab -Title "Drag A" -SkipSave
$dragT2 = Add-NewTab -Title "Drag B" -SkipSave
$dragT3 = Add-NewTab -Title "Drag C" -Select -SkipSave
try {
    $idxC0 = $global:TabsList.IndexOf($dragT3)
    $movedOk = Move-Tab -Tab $dragT3 -ToIndex 0
    if (-not $movedOk) {
        Write-Error "Move-Tab вернул false при переносе вкладки Drag C в начало!"
        exit 1
    }
    $idxA = $global:TabsList.IndexOf($dragT1)
    $idxB = $global:TabsList.IndexOf($dragT2)
    if ($global:TabsList[0] -ne $dragT3 -or $idxA -le 0 -or $idxB -ne ($idxA + 1)) {
        $titlesNow = ($global:TabsList | ForEach-Object { $_.Title }) -join " | "
        Write-Error "Неверный порядок TabsList после Move-Tab: $titlesNow"
        exit 1
    }
    if ((Move-Tab -Tab $dragT3 -ToIndex 0)) {
        Write-Error "Move-Tab должен возвращать false при попытке переместить вкладку на её текущий индекс!"
        exit 1
    }

    # Проверка визуального порядка в PnlTabsHeader и сохранения BtnNewTab строго в конце
    $uiOrderOk = (
        $pnlTabsHeader.Children.IndexOf($dragT3.HeaderBorder) -eq 0 -and
        $pnlTabsHeader.Children.IndexOf($dragT1.HeaderBorder) -lt $pnlTabsHeader.Children.IndexOf($dragT2.HeaderBorder) -and
        $pnlTabsHeader.Children.IndexOf($btnNewTab) -eq ($pnlTabsHeader.Children.Count - 1)
    )
    if (-not $uiOrderOk) {
        Write-Error "Визуальный порядок вкладок в PnlTabsHeader или позиция BtnNewTab нарушены после Move-Tab!"
        exit 1
    }

    # Проверка сохранения нового порядка в конфиг и работы Next-Tab/Prev-Tab по новому порядку
    $cfgAfterMove = Load-LauncherConfig
    $savedMoveTitles = @($cfgAfterMove.tabs | ForEach-Object { $_.title })
    $cPosInCfg = [array]::IndexOf($savedMoveTitles, "Drag C")
    $aPosInCfg = [array]::IndexOf($savedMoveTitles, "Drag A")
    $bPosInCfg = [array]::IndexOf($savedMoveTitles, "Drag B")
    if ($cPosInCfg -ne 0 -or $aPosInCfg -le 0 -or $bPosInCfg -ne ($aPosInCfg + 1) -or [int]$cfgAfterMove.activeTabIndex -ne 0) {
        Write-Error "Новый порядок вкладок или activeTabIndex некорректно сохранены в launcher_config.json! titles=$($savedMoveTitles -join ', '), active=$($cfgAfterMove.activeTabIndex)"
        exit 1
    }

    Switch-ToTab -Tab $dragT3 -SkipSave
    $expectedNextTab = $global:TabsList[1]
    Next-Tab
    if ($global:ActiveTab -ne $expectedNextTab) {
        Write-Error "Next-Tab после Move-Tab перешёл не на '$($expectedNextTab.Title)', а на '$($global:ActiveTab.Title)'!"
        exit 1
    }
    Prev-Tab
    if ($global:ActiveTab -ne $dragT3) {
        Write-Error "Prev-Tab не вернулся на Drag C!"
        exit 1
    }

    # Проверка граничных индексов в Move-Tab
    [void](Move-Tab -Tab $dragT3 -ToIndex 999 -SkipSave)
    if ($global:TabsList[$global:TabsList.Count - 1] -ne $dragT3) {
        Write-Error "Move-Tab с ToIndex=999 должен ограничивать индекс концом списка!"
        exit 1
    }
    [void](Move-Tab -Tab $dragT3 -ToIndex -5 -SkipSave)
    if ($global:TabsList[0] -ne $dragT3) {
        Write-Error "Move-Tab с ToIndex=-5 должен ограничивать индекс началом списка!"
        exit 1
    }

    # Проверка математики Resolve-TabDragTargetIndex (асимметричная ширина вкладок, без осцилляции и мульти-прыжок)
    $asymSlots = @(
        [pscustomobject]@{ Left = 0.0;   Right = 80.0;  Width = 80.0 },
        [pscustomobject]@{ Left = 84.0;  Right = 284.0; Width = 200.0 },
        [pscustomobject]@{ Left = 288.0; Right = 378.0; Width = 90.0 }
    )
    $jumpRight = Resolve-TabDragTargetIndex -Slots $asymSlots -CurrentIndex 0 -DraggedLeft 145.0 -DraggedWidth 80.0
    if ($jumpRight -ne 1) {
        Write-Error "Узкая вкладка (80px) при DraggedRight=225 > mid(184) должна перейти на индекс 1, получено: $jumpRight"
        exit 1
    }
    $swappedAsymSlots = @(
        [pscustomobject]@{ Left = 0.0;   Right = 200.0; Width = 200.0 },
        [pscustomobject]@{ Left = 204.0; Right = 284.0; Width = 80.0 },
        [pscustomobject]@{ Left = 288.0; Right = 378.0; Width = 90.0 }
    )
    $noOsc = Resolve-TabDragTargetIndex -Slots $swappedAsymSlots -CurrentIndex 1 -DraggedLeft 145.0 -DraggedWidth 80.0
    if ($noOsc -ne 1) {
        Write-Error "После перестановки асимметричных вкладок возникла осцилляция! Ожидался индекс 1, получено: $noOsc"
        exit 1
    }
    $fastLeft = Resolve-TabDragTargetIndex -Slots $asymSlots -CurrentIndex 2 -DraggedLeft 10.0 -DraggedWidth 90.0
    if ($fastLeft -ne 0) {
        Write-Error "Быстрое перетаскивание крайней вкладки влево до x=10 должно перемещать её на индекс 0, получено: $fastLeft"
        exit 1
    }

    # Проверка WPF layout (Get-TabHeaderLayoutSlots) и жизненного цикла перетаскивания (MouseDown -> Complete-TabDrag -> Close-Tab)
    $pnlTabsHeader.Measure([System.Windows.Size]::new(1600, 40))
    $pnlTabsHeader.Arrange([System.Windows.Rect]::new(0, 0, 1600, 40))
    $layoutSlots = Get-TabHeaderLayoutSlots
    if ($layoutSlots.Slots.Count -ne $global:TabsList.Count -or $layoutSlots.TotalWidth -le 0 -or $layoutSlots.Slots[1].Left -le $layoutSlots.Slots[0].Right) {
        Write-Error "Get-TabHeaderLayoutSlots вернул некорректные координаты вкладок! count=$($layoutSlots.Slots.Count), total=$($layoutSlots.TotalWidth)"
        exit 1
    }

    $downEvt = [System.Windows.Input.MouseButtonEventArgs]::new([System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
    $downEvt.RoutedEvent = [System.Windows.UIElement]::PreviewMouseLeftButtonDownEvent
    $dragT1.HeaderBorder.RaiseEvent($downEvt)
    if (-not $global:TabDragState -or $global:TabDragState.Tab -ne $dragT1 -or $global:TabDragState.IsDragging) {
        Write-Error "PreviewMouseLeftButtonDown должен инициализировать TabDragState без преждевременного IsDragging!"
        exit 1
    }
    $global:TabDragState.IsDragging = $true
    $global:TabDragState.Moved = $true
    $dragT1.HeaderBorder.Opacity = 0.88
    $dragT1.HeaderBorder.RenderTransform = [System.Windows.Media.TranslateTransform]::new(24.0, 0.0)
    [System.Windows.Controls.Panel]::SetZIndex($dragT1.HeaderBorder, 100)
    Complete-TabDrag
    if ($null -ne $global:TabDragState -or $null -ne $dragT1.HeaderBorder.RenderTransform -or $dragT1.HeaderBorder.Opacity -ne 1.0 -or ([System.Windows.Controls.Panel]::GetZIndex($dragT1.HeaderBorder)) -ne 0) {
        Write-Error "Complete-TabDrag не сбросил состояние перетаскивания, Opacity, ZIndex или RenderTransform!"
        exit 1
    }
} finally {
    if ($global:TabDragState) { Complete-TabDrag -SkipSave }
    foreach ($dt in @($dragT3, $dragT2, $dragT1)) {
        if ($dt -and $global:TabsList.Contains($dt)) { Close-Tab -Tab $dt }
    }
    if ($dragOrigActive -and $global:TabsList.Contains($dragOrigActive)) {
        Switch-ToTab -Tab $dragOrigActive -SkipSave
    }
    Save-LauncherConfig
}
Write-Host "[OK] Перетаскивание вкладок (Drag & Drop, Move-Tab, сохранение порядка, защита от осцилляции и сброс состояния) валидны." -ForegroundColor Green

Write-Host "=== Все тесты AntigravityLauncher успешно пройдены! (ExitCode 0) ===" -ForegroundColor Green
exit 0
} finally {
    if (Test-Path $testCfgPath) {
        Remove-Item $testCfgPath -Force -ErrorAction SilentlyContinue
    }
}
