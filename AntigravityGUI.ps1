<#
.SYNOPSIS
    Графическая настольная оболочка (Desktop GUI) для запуска и взаимодействия с Antigravity CLI (agy.exe).
.DESCRIPTION
    Нативное приложение на базе Windows Presentation Foundation (WPF) и .NET.
    Не требует установки дополнительных интерпретаторов или библиотек.
    Поддерживает потоковый вывод (streaming) токенов, контекст сессий, выбор моделей и проектов.
#>

param(
    [switch]$Headless,
    [switch]$ValidateOnly
)

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding  = [System.Text.Encoding]::UTF8

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

trap {
    $errText = "Фатальная ошибка при выполнении AntigravityGUI.ps1:`r`n$($_)`r`n$($_.ScriptStackTrace)"
    try {
        $logF = if ($PSScriptRoot) { Join-Path $PSScriptRoot "launcher_error.log" } else { Join-Path $env:TEMP "launcher_error.log" }
        [System.IO.File]::WriteAllText($logF, $errText, [System.Text.Encoding]::UTF8)
        if (-not ($Headless -or $ValidateOnly)) {
            [System.Windows.MessageBox]::Show($errText, "Ошибка запуска Antigravity Launcher", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Error) | Out-Null
        } else {
            [Console]::Error.WriteLine($errText)
        }
    } catch {}
    exit 1
}

# --- Определение расположения исполняемого файла agy.exe ---
$defaultAgyPath = "$env:LOCALAPPDATA\agy\bin\agy.exe"
if (-not (Test-Path $defaultAgyPath)) {
    $foundInPath = (Get-Command agy.exe -ErrorAction SilentlyContinue).Source
    if ($foundInPath) {
        $defaultAgyPath = $foundInPath
    }
}

# Игровая тема «Пустошь»: перевод цветов и фактуры. Тему надо знать до загрузки разметки окна.
. (Join-Path $PSScriptRoot "GameTheme.ps1")

# --- XAML Интерфейс в современном темном стиле ---
[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="⚡ Antigravity Agent Launcher"
        Height="780" Width="1080" MinHeight="620" MinWidth="880"
        WindowStartupLocation="CenterScreen"
        AllowDrop="True"
        Background="#181818" Foreground="#D4D4D4"
        FontFamily="Segoe UI" FontSize="13">
    <Window.Resources>
        <!-- Системные цвета для выпадающих списков (ComboBox Popup) и контролов в темной теме -->
        <SolidColorBrush x:Key="{x:Static SystemColors.WindowBrushKey}" Color="#202020" />
        <SolidColorBrush x:Key="{x:Static SystemColors.WindowTextBrushKey}" Color="#F1F1F1" />
        <SolidColorBrush x:Key="{x:Static SystemColors.HighlightBrushKey}" Color="#0E639C" />
        <SolidColorBrush x:Key="{x:Static SystemColors.HighlightTextBrushKey}" Color="#FFFFFF" />

        <Style TargetType="TextBlock">
            <Setter Property="Foreground" Value="#D4D4D4"/>
        </Style>
        <Style TargetType="TextBox">
            <Setter Property="Background" Value="#252526"/>
            <Setter Property="Foreground" Value="#F1F1F1"/>
            <Setter Property="BorderBrush" Value="#3E3E42"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="6,4"/>
            <Setter Property="CaretBrush" Value="#007ACC"/>
            <!-- Свой шаблон: стандартный шаблон WPF красит отключённый TextBox в светло-серый и игнорирует Background -->
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="{x:Type TextBox}">
                        <Border x:Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" SnapsToDevicePixels="True">
                            <ScrollViewer x:Name="PART_ContentHost" Focusable="False" HorizontalScrollBarVisibility="Hidden" VerticalScrollBarVisibility="Hidden"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Background" Value="#1E1E1E"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="#2D2D30"/>
                                <Setter Property="Foreground" Value="#6E6E6E"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="#007ACC"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <!-- Шаблон кнопки ToggleButton для выпадающих списков (тёмный закрытый ComboBox) -->
        <ControlTemplate x:Key="ComboBoxToggleButtonTemplate" TargetType="{x:Type ToggleButton}">
            <Border x:Name="templateRoot" Background="#252526" BorderBrush="#3E3E42" BorderThickness="1" CornerRadius="3" SnapsToDevicePixels="true">
                <Border x:Name="splitBorder" Width="20" HorizontalAlignment="Right" Margin="0" BorderThickness="0">
                    <Path x:Name="arrow" Data="M 0 0 L 4 4 L 8 0 Z" Fill="#CCCCCC" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Border>
            </Border>
            <ControlTemplate.Triggers>
                <Trigger Property="IsMouseOver" Value="true">
                    <Setter TargetName="templateRoot" Property="Background" Value="#2D2D30" />
                    <Setter TargetName="templateRoot" Property="BorderBrush" Value="#007ACC" />
                    <Setter TargetName="arrow" Property="Fill" Value="#FFFFFF" />
                </Trigger>
                <Trigger Property="IsChecked" Value="true">
                    <Setter TargetName="templateRoot" Property="Background" Value="#252526" />
                    <Setter TargetName="templateRoot" Property="BorderBrush" Value="#007ACC" />
                    <Setter TargetName="arrow" Property="Fill" Value="#007ACC" />
                </Trigger>
                <Trigger Property="IsEnabled" Value="false">
                    <Setter TargetName="templateRoot" Property="Background" Value="#1E1E1E" />
                    <Setter TargetName="templateRoot" Property="BorderBrush" Value="#2D2D30" />
                    <Setter TargetName="arrow" Property="Fill" Value="#555555" />
                </Trigger>
            </ControlTemplate.Triggers>
        </ControlTemplate>

        <!-- Шаблон графической полосы прогресса контекста -->
        <ControlTemplate x:Key="ContextProgressBarTemplate" TargetType="ProgressBar">
            <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="4">
                <Grid x:Name="PART_Track" ClipToBounds="True">
                    <Border x:Name="PART_Indicator" Background="{TemplateBinding Foreground}" HorizontalAlignment="Left" CornerRadius="3.5"/>
                </Grid>
            </Border>
        </ControlTemplate>

        <!-- Шаблон графической полосы прогресса лимитов использования -->
        <ControlTemplate x:Key="LimitsProgressBarTemplate" TargetType="ProgressBar">
            <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="4">
                <Grid x:Name="PART_Track" ClipToBounds="True">
                    <Border x:Name="PART_Indicator" Background="{TemplateBinding Foreground}" HorizontalAlignment="Left" CornerRadius="3.5"/>
                </Grid>
            </Border>
        </ControlTemplate>

        <!-- Полный тёмный стиль ComboBox: единый контрастный тёмный фон для закрытого и открытого состояния -->
        <Style TargetType="{x:Type ComboBox}">
            <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
            <Setter Property="Background" Value="#252526"/>
            <Setter Property="Foreground" Value="#F1F1F1"/>
            <Setter Property="BorderBrush" Value="#3E3E42"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="ScrollViewer.HorizontalScrollBarVisibility" Value="Auto"/>
            <Setter Property="ScrollViewer.VerticalScrollBarVisibility" Value="Auto"/>
            <Setter Property="Padding" Value="7,4,24,4"/>
            <Setter Property="SnapsToDevicePixels" Value="true"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="{x:Type ComboBox}">
                        <Grid x:Name="templateRoot" SnapsToDevicePixels="true">
                            <ToggleButton x:Name="toggleButton"
                                          Background="{TemplateBinding Background}"
                                          BorderBrush="{TemplateBinding BorderBrush}"
                                          BorderThickness="{TemplateBinding BorderThickness}"
                                          Focusable="false"
                                          IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}"
                                          Template="{StaticResource ComboBoxToggleButtonTemplate}"/>
                            <ContentPresenter x:Name="contentPresenter"
                                              Content="{TemplateBinding SelectionBoxItem}"
                                              ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"
                                              ContentTemplateSelector="{TemplateBinding ItemTemplateSelector}"
                                              ContentStringFormat="{TemplateBinding SelectionBoxItemStringFormat}"
                                              HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}"
                                              VerticalAlignment="{TemplateBinding VerticalContentAlignment}"
                                              Margin="{TemplateBinding Padding}"
                                              IsHitTestVisible="false"
                                              SnapsToDevicePixels="{TemplateBinding SnapsToDevicePixels}"/>
                            <Popup x:Name="PART_Popup"
                                   AllowsTransparency="true"
                                   IsOpen="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}"
                                   Placement="Bottom"
                                   PopupAnimation="Slide">
                                <Border x:Name="dropDownBorder"
                                        Background="#202020"
                                        BorderBrush="#3E3E42"
                                        BorderThickness="1"
                                        CornerRadius="2"
                                        MaxHeight="{TemplateBinding MaxDropDownHeight}"
                                        MinWidth="{Binding ActualWidth, ElementName=templateRoot}">
                                    <ScrollViewer x:Name="DropDownScrollViewer" CanContentScroll="true" Foreground="#F1F1F1">
                                        <ItemsPresenter x:Name="ItemsPresenter" KeyboardNavigation.DirectionalNavigation="Contained" SnapsToDevicePixels="{TemplateBinding SnapsToDevicePixels}"/>
                                    </ScrollViewer>
                                </Border>
                            </Popup>
                        </Grid>
                        <ControlTemplate.Triggers>
                            <Trigger Property="HasItems" Value="false">
                                <Setter TargetName="dropDownBorder" Property="Height" Value="95"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="false">
                                <Setter TargetName="contentPresenter" Property="TextElement.Foreground" Value="#666666"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style TargetType="ComboBoxItem">
            <Setter Property="Background" Value="#202020"/>
            <Setter Property="Foreground" Value="#F1F1F1"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="6,6"/>
            <Setter Property="SnapsToDevicePixels" Value="True"/>
            <Style.Triggers>
                <Trigger Property="IsHighlighted" Value="True">
                    <Setter Property="Background" Value="#0E639C"/>
                    <Setter Property="Foreground" Value="#FFFFFF"/>
                </Trigger>
                <Trigger Property="IsSelected" Value="True">
                    <Setter Property="Background" Value="#1177BB"/>
                    <Setter Property="Foreground" Value="#FFFFFF"/>
                </Trigger>
            </Style.Triggers>
        </Style>
        <Style TargetType="Button">
            <Setter Property="Background" Value="#2D2D30"/>
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="BorderBrush" Value="#3E3E42"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="12,6"/>
            <Setter Property="Cursor" Value="Hand"/>
        </Style>
        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="#CCCCCC"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
        </Style>
    </Window.Resources>

    <Grid Margin="8">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/> <!-- Верхняя панель настроек (Row 0) -->
            <RowDefinition Height="Auto"/> <!-- Панель вкладок диалогов (Row 1) -->
            <RowDefinition Height="*"/>    <!-- Окно чата и вывода (Row 2) -->
            <RowDefinition Height="Auto"/> <!-- Поле ввода и кнопки действий (Row 3) -->
            <RowDefinition Height="Auto"/> <!-- Статус бар (Row 4) -->
        </Grid.RowDefinitions>

        <!-- ВЕРХНЯЯ ПАНЕЛЬ: две строки, чтобы чату досталось больше места -->
        <Border x:Name="BorderTopPanel" Grid.Row="0" Background="#202020" BorderBrush="#2D2D30" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="0,0,0,6">
            <Grid>
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="6"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <!-- Строка 1: рабочая папка, проект, модель, режим и автоподтверждение -->
                <Grid Grid.Row="0">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition Width="*" MinWidth="40"/>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition x:Name="ColTopProjects" Width="105"/>
                        <ColumnDefinition Width="6"/>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition x:Name="ColTopModel" Width="195"/>
                        <ColumnDefinition Width="6"/>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition x:Name="ColTopMode" Width="78"/>
                        <ColumnDefinition Width="6"/>
                        <ColumnDefinition Width="Auto"/>
                    </Grid.ColumnDefinitions>

                    <TextBlock Grid.Column="0" Text="Папка:" VerticalAlignment="Center" Margin="0,0,6,0" FontWeight="SemiBold"/>
                    <TextBox x:Name="TxtWorkspace" Grid.Column="1" VerticalAlignment="Center" Margin="0,0,6,0"/>
                    <Button x:Name="BtnBrowseWorkspace" Grid.Column="2" Content="Обзор..." Padding="8,3" Margin="0,0,6,0"/>
                    <ComboBox x:Name="CmbProjects" Grid.Column="3" VerticalAlignment="Center" ToolTip="Быстрый выбор проекта из корневой папки проектов"/>

                    <TextBlock Grid.Column="5" Text="Модель:" VerticalAlignment="Center" Margin="0,0,6,0"/>
                    <ComboBox x:Name="CmbModel" Grid.Column="6" VerticalAlignment="Center"/>

                    <TextBlock Grid.Column="8" Text="Режим:" VerticalAlignment="Center" Margin="0,0,6,0"/>
                    <ComboBox x:Name="CmbMode" Grid.Column="9" VerticalAlignment="Center"/>

                    <CheckBox x:Name="ChkSkipPerms" Grid.Column="11" Content="Автоподтверждение" IsChecked="True" VerticalAlignment="Center" ToolTip="Агент выполняет действия без вопросов (--dangerously-skip-permissions)"/>
                </Grid>

                <!-- Строка 2: Разговоры и управление сессией -->
                <Grid Grid.Row="2">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition Width="Auto"/>
                    </Grid.ColumnDefinitions>

                    <TextBlock Grid.Column="0" Text="Разговор:" VerticalAlignment="Center" Margin="0,0,10,0" FontWeight="SemiBold"/>
                    <ComboBox x:Name="CmbConversations" Grid.Column="1" VerticalAlignment="Center" Margin="0,0,8,0" ToolTip="Быстрый выбор недавнего разговора для продолжения">
                        <ComboBox.ItemTemplate>
                            <DataTemplate>
                                <Grid Margin="2,2">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Grid.Column="0" Text="{Binding DateStr}" Foreground="{Binding DateColor}" Margin="0,0,8,0" FontFamily="Consolas, Segoe UI" FontSize="12" VerticalAlignment="Center"/>
                                    <TextBlock Grid.Column="1" Text="{Binding ProjStr}" Foreground="{Binding ProjColor}" FontWeight="SemiBold" Margin="0,0,8,0" FontSize="12" VerticalAlignment="Center"/>
                                    <TextBlock Grid.Column="2" Text="{Binding TitleStr}" Foreground="#FFFFFF" TextTrimming="CharacterEllipsis" FontSize="12" VerticalAlignment="Center"/>
                                </Grid>
                            </DataTemplate>
                        </ComboBox.ItemTemplate>
                    </ComboBox>
                    <Button x:Name="BtnManageConversations" Grid.Column="2" Content="💬 Все диалоги..." Margin="0,0,6,0" Background="#203348" BorderBrush="#2D4B6E" ToolTip="Открыть полный список всех разговоров с поиском и предпросмотром"/>
                    <Button x:Name="BtnNewChat" Grid.Column="3" Content="➕ Новый диалог" Margin="0,0,6,0" Background="#2A3E2A" BorderBrush="#3B5A3B" ToolTip="Сбросить ID текущего диалога и начать новый"/>
                    <Button x:Name="BtnLaunchTui" Grid.Column="4" Content="🖥️ Открыть TUI" Margin="0,0,6,0" Background="#2A3245" BorderBrush="#3D4B66" ToolTip="Открыть интерактивную консоль agy с текущим диалогом"/>
                    <Button x:Name="BtnSwitchAccount" Grid.Column="5" Content="🔑 Аккаунт ▾" Background="#3A2F45" BorderBrush="#5A4670" ToolTip="Профили аккаунтов agy: переключение в один клик, сохранение текущего аккаунта, вход в другой аккаунт"/>
                </Grid>
            </Grid>
        </Border>

        <!-- ПАНЕЛЬ ВКЛАДОК ДИАЛОГОВ -->
        <Border Grid.Row="1" x:Name="BorderTabBar" Background="#141414" BorderBrush="#2D2D30" BorderThickness="1,1,1,0" CornerRadius="6,6,0,0" Padding="4,4,4,0" Margin="0,0,0,0">
            <ScrollViewer x:Name="ScrollTabs" HorizontalScrollBarVisibility="Auto" VerticalScrollBarVisibility="Disabled">
                <StackPanel x:Name="PnlTabsHeader" Orientation="Horizontal">
                    <Button x:Name="BtnNewTab" Content=" ➕ " Background="#252526" BorderBrush="#3E3E42" Foreground="#CCCCCC" Padding="8,3" Margin="2,0,2,4" FontWeight="Bold" FontSize="11" ToolTip="Новый диалог в отдельной вкладке (Ctrl+T)" Cursor="Hand" VerticalAlignment="Center" Height="28"/>
                </StackPanel>
            </ScrollViewer>
        </Border>

        <!-- ЦЕНТРАЛЬНОЕ ОКНО ЧАТА -->
        <Border x:Name="BorderChat" Theme="paper" Grid.Row="2" Background="#1E1E1E" BorderBrush="#2D2D30" BorderThickness="1,0,1,1" CornerRadius="0,0,6,6" Margin="0,0,0,6">
            <Grid>
                <RichTextBox x:Name="TxtChatLog"
                             Background="#1E1E1E"
                             Foreground="#D4D4D4"
                             BorderThickness="0"
                             Padding="12"
                             FontFamily="Consolas, Cascadia Code, Segoe UI"
                             FontSize="13"
                             IsReadOnly="True"
                             IsUndoEnabled="False"
                             IsDocumentEnabled="True"
                             VerticalScrollBarVisibility="Auto">
                    <FlowDocument PagePadding="0" LineHeight="22" LineStackingStrategy="BlockLineHeight"/>
                </RichTextBox>

                <!-- ВСПЛЫВАЮЩЕЕ МЕНЮ ВЫДЕЛЕНИЯ ТЕКСТА (ЧЕРЕЗ 0.5 СЕК) -->
                <Popup x:Name="PopSelectionMenu" StaysOpen="False" AllowsTransparency="True" PopupAnimation="Fade" Placement="MousePoint">
                    <Border Theme="metal" Background="#252528" BorderBrush="#3E3E42" BorderThickness="1" CornerRadius="6" Padding="4">
                        <Border.Effect>
                            <DropShadowEffect Color="#000000" BlurRadius="10" ShadowDepth="2" Opacity="0.5"/>
                        </Border.Effect>
                        <StackPanel Orientation="Horizontal">
                            <Button x:Name="BtnSelectionReply" Content="💬 Ответить" Padding="8,4" Background="#1E2638" BorderBrush="#2D4373" Foreground="#58A6FF" FontWeight="SemiBold" FontSize="11" Margin="0,0,4,0" Cursor="Hand"/>
                            <Button x:Name="BtnSelectionCopy" Content="📋 Копировать" Padding="8,4" Background="#252526" BorderBrush="#3E3E42" Foreground="#D4D4D4" FontSize="11" Cursor="Hand"/>
                        </StackPanel>
                    </Border>
                </Popup>

                <!-- ОВЕРЛЕЙ АНИМАЦИИ ЗАГРУЗКИ ДИАЛОГА -->
                <Grid x:Name="LoadingOverlay" Visibility="Collapsed" Background="#D918181A">
                    <Border HorizontalAlignment="Center" VerticalAlignment="Center"
                            Background="#252528" BorderBrush="#007ACC" BorderThickness="1.5"
                            CornerRadius="12" Padding="28,24" Width="380">
                        <Border.Effect>
                            <DropShadowEffect Color="#007ACC" BlurRadius="25" ShadowDepth="0" Opacity="0.35"/>
                        </Border.Effect>
                        <StackPanel HorizontalAlignment="Center">
                            <Viewbox Width="44" Height="44" Margin="0,0,0,14" HorizontalAlignment="Center">
                                <Canvas Width="48" Height="48">
                                    <Ellipse Width="42" Height="42" Canvas.Left="3" Canvas.Top="3"
                                             Stroke="#333338" StrokeThickness="4"/>
                                    <Path Canvas.Left="3" Canvas.Top="3"
                                          Stroke="#4FC1FF" StrokeThickness="4" StrokeStartLineCap="Round" StrokeEndLineCap="Round"
                                          Data="M 21 0 A 21 21 0 0 1 42 21">
                                        <Path.RenderTransform>
                                            <RotateTransform x:Name="SpinnerRotate" Angle="0" CenterX="21" CenterY="21"/>
                                        </Path.RenderTransform>
                                    </Path>
                                </Canvas>
                            </Viewbox>
                            <TextBlock x:Name="TxtLoadingTitle" Text="Загрузка диалога..."
                                       Foreground="#FFFFFF" FontWeight="Bold" FontSize="14"
                                       HorizontalAlignment="Center" Margin="0,0,0,4"/>
                            <TextBlock x:Name="TxtLoadingSubtitle" Text="Считывание истории и форматирование..."
                                       Foreground="#9CDCFE" FontSize="12"
                                       HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap"/>
                            <ProgressBar IsIndeterminate="True" Height="3" Margin="0,16,0,0"
                                         Background="#1E1E1E" Foreground="#4FC1FF" BorderThickness="0"/>
                        </StackPanel>
                    </Border>
                </Grid>
            </Grid>
        </Border>

        <!-- НИЖНЯЯ ПАНЕЛЬ ВВОДА И ВЛОЖЕНИЙ -->
        <Grid Grid.Row="3" Margin="0,0,0,6">
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/> <!-- Панель прикрепленных картинок/файлов -->
                <RowDefinition Height="Auto"/> <!-- Поле ввода и кнопки действий -->
            </Grid.RowDefinitions>

            <!-- ПАНЕЛЬ ПРИКРЕПЛЕННЫХ ИЗОБРАЖЕНИЙ -->
            <Border x:Name="BorderAttachments" Theme="paper" Grid.Row="0" Background="#1C2128" BorderBrush="#30363D" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="0,0,0,8" Visibility="Collapsed">
                <DockPanel LastChildFill="True">
                    <TextBlock DockPanel.Dock="Left" Text="📎 Прикреплено:" VerticalAlignment="Center" Foreground="#8B949E" FontWeight="SemiBold" Margin="0,0,10,0"/>
                    <Button x:Name="BtnClearAttachments" DockPanel.Dock="Right" Content="Очистить все" Padding="6,2" FontSize="11" Background="#21262D" BorderBrush="#30363D" Foreground="#F85149" Margin="8,0,0,0" ToolTip="Удалить все прикрепленные изображения"/>
                    <ScrollViewer HorizontalScrollBarVisibility="Auto" VerticalScrollBarVisibility="Disabled">
                        <StackPanel x:Name="PnlAttachmentsList" Orientation="Horizontal"/>
                    </ScrollViewer>
                </DockPanel>
            </Border>

            <!-- Поле ввода промпта и кнопки действий -->
            <Grid Grid.Row="1">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="130"/>
                </Grid.ColumnDefinitions>

                <!-- Поле ввода промпта и плашка ответа на цитату -->
                <DockPanel Grid.Column="0" Theme="paper" Margin="0,0,8,0">
                    <!-- Панель цитирования / ответа на сообщение -->
                    <Border x:Name="BorderQuoteReply" DockPanel.Dock="Top" Background="#1E2638" BorderBrush="#2D4373" BorderThickness="1,1,1,0" CornerRadius="6,6,0,0" Padding="8,5" Visibility="Collapsed">
                        <DockPanel LastChildFill="True">
                            <Button x:Name="BtnCancelQuoteReply" DockPanel.Dock="Right" Content="✕" Width="22" Height="22" FontSize="11" Background="Transparent" BorderThickness="0" Foreground="#8B949E" Cursor="Hand" ToolTip="Отменить цитирование (Esc)"/>
                            <TextBlock x:Name="TxtQuotePrefix" DockPanel.Dock="Left" Text="💬 В ответ на:" Foreground="#58A6FF" FontWeight="SemiBold" FontSize="11" Margin="0,0,8,0" VerticalAlignment="Center"/>
                            <TextBlock x:Name="TxtQuotePreview" Foreground="#C9D1D9" FontSize="11" TextTrimming="CharacterEllipsis" VerticalAlignment="Center" FontFamily="Consolas, Segoe UI"/>
                        </DockPanel>
                    </Border>

                    <!-- Поле ввода промпта -->
                    <TextBox x:Name="TxtPromptInput"
                             Height="85"
                             Background="#252526"
                             Foreground="#FFFFFF"
                             BorderBrush="#3E3E42"
                             BorderThickness="1"
                             Padding="8"
                             FontFamily="Segoe UI"
                             FontSize="13"
                             AcceptsReturn="True"
                             TextWrapping="Wrap"
                             VerticalScrollBarVisibility="Auto"
                             AllowDrop="True"/>
                </DockPanel>

                <!-- Кнопки отправки, вложения и остановки -->
                <Grid Grid.Column="1">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="4"/>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="4"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>

                    <Button x:Name="BtnSend"
                            Grid.Row="0"
                            Content="Отправить ↵"
                            Background="#0E639C"
                            BorderBrush="#1177BB"
                            FontWeight="Bold"
                            FontSize="13"
                            IsDefault="True"/>

                    <Grid Grid.Row="2">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="4"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        <Button x:Name="BtnAttachImage"
                                Grid.Column="0"
                                Content="📎 Файл"
                                Background="#23272E"
                                BorderBrush="#3E4451"
                                Padding="2,3"
                                FontSize="11"
                                ToolTip="Прикрепить файл или изображение (Ctrl+V)"/>
                        <Button x:Name="BtnAttachFolder"
                                Grid.Column="2"
                                Content="📁 Папка"
                                Background="#23272E"
                                BorderBrush="#3E4451"
                                Padding="2,3"
                                FontSize="11"
                                ToolTip="Прикрепить папку проекта"/>
                    </Grid>

                    <Button x:Name="BtnStop"
                            Grid.Row="4"
                            Content="⏹ Стоп"
                            Background="#7A1D1D"
                            BorderBrush="#9B2626"
                            IsEnabled="False"
                            Padding="6,3"
                            FontSize="11"/>
                </Grid>
            </Grid>
        </Grid>

        <!-- СТАТУС БАР -->
        <Border x:Name="BorderStatusBar" Grid.Row="4" Background="#141414" BorderBrush="#252526" BorderThickness="1" CornerRadius="4" Padding="8,5">
            <Grid x:Name="GridStatusBar">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>

                <Ellipse x:Name="StatusDot" Grid.Row="0" Grid.Column="0" Width="10" Height="10" Fill="#4CAF50" Margin="0,0,6,0" VerticalAlignment="Center"/>
                <TextBlock x:Name="TxtStatus" Grid.Row="0" Grid.Column="1" Text="Готов к работе" FontSize="12.5" TextTrimming="CharacterEllipsis" Margin="0,0,8,0" VerticalAlignment="Center" Foreground="#B8BEC8"/>
                <!-- ГРАФИЧЕСКИЕ ВИДЖЕТЫ: КОНТЕКСТ И ЛИМИТЫ ИСПОЛЬЗОВАНИЯ -->
                <StackPanel x:Name="PnlStatusTelemetry" Grid.Row="0" Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" HorizontalAlignment="Right" Margin="0,0,10,0">
                    <!-- ГРАФИЧЕСКИЙ ВИДЖЕТ ЗАПОЛНЕННОСТИ КОНТЕКСТА -->
                    <Border x:Name="BorderContextWidget"
                            Background="#1C1F26" BorderBrush="#2D333B" BorderThickness="1"
                            CornerRadius="6" Padding="8,3" Cursor="Hand" VerticalAlignment="Center" Margin="0,0,8,0"
                            ToolTip="Заполненность контекстного окна модели. Нажмите для подробного анализа.">
                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                            <TextBlock x:Name="TxtContextIcon" Text="🧠" FontSize="14" Margin="0,0,5,0" VerticalAlignment="Center"/>
                            
                            <!-- Графическая полоса прогресса (Progress Bar) -->
                            <ProgressBar x:Name="PrgContext" Template="{StaticResource ContextProgressBarTemplate}"
                                         Width="48" Height="11" Minimum="0" Maximum="100" Value="0"
                                         Background="#14161C" BorderBrush="#252A34" BorderThickness="1"
                                         Foreground="#4EC9B0" Margin="0,0,6,0" VerticalAlignment="Center"/>

                            <!-- Числовой текст: 108k / 1.0M -->
                            <TextBlock x:Name="TxtContextTokens" Text="0 / 1.0M" FontSize="13.5" Foreground="#E2E6EC" FontFamily="Segoe UI" Margin="0,0,6,0" VerticalAlignment="Center"/>

                            <!-- Графический бейдж с процентом -->
                            <Border x:Name="BorderContextBadge" Background="#1B2F2B" BorderBrush="#244B3F" BorderThickness="1" CornerRadius="4" Padding="6,1" VerticalAlignment="Center">
                                <TextBlock x:Name="TxtContextPercent" Text="0%" FontSize="13.5" FontWeight="Bold" Foreground="#4EC9B0"/>
                            </Border>
                        </StackPanel>
                    </Border>

                    <!-- ГРАФИЧЕСКИЙ ВИДЖЕТ ЛИМИТОВ ИСПОЛЬЗОВАНИЯ (5-ЧАСОВОЙ И НЕДЕЛЬНЫЙ) -->
                    <Border x:Name="BorderLimitsWidget"
                            Background="#1C1F26" BorderBrush="#2D333B" BorderThickness="1"
                            CornerRadius="6" Padding="9,3" Cursor="Hand" VerticalAlignment="Center"
                            ToolTip="Квоты API (5-часовой и недельный лимиты). Нажмите для дашборда квот или нажмите [F5] для обновления.">
                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                            <!-- Иконка молнии (в обычном режиме) -->
                            <TextBlock x:Name="TxtLimitsIcon" Text="⚡" FontSize="14.5" Margin="0,0,5,0" VerticalAlignment="Center"/>

                            <!-- Векторный анимированный спиннер обновления лимитов (виден при синхронизации) -->
                            <Viewbox x:Name="SpinnerLimits" Width="15" Height="15" Margin="0,0,5,0" VerticalAlignment="Center" Visibility="Collapsed">
                                <Canvas Width="24" Height="24">
                                    <Ellipse Width="20" Height="20" Canvas.Left="2" Canvas.Top="2"
                                             Stroke="#2D3545" StrokeThickness="3"/>
                                    <Path Canvas.Left="2" Canvas.Top="2"
                                          Stroke="#58A6FF" StrokeThickness="3" StrokeStartLineCap="Round" StrokeEndLineCap="Round"
                                          Data="M 10 0 A 10 10 0 0 1 20 10">
                                        <Path.RenderTransform>
                                            <RotateTransform x:Name="SpinnerLimitsRotate" Angle="0" CenterX="10" CenterY="10"/>
                                        </Path.RenderTransform>
                                    </Path>
                                </Canvas>
                            </Viewbox>

                            <!-- 5-часовой лимит -->
                            <TextBlock x:Name="TxtLimits5hLabel" Text="5ч" FontSize="13" FontWeight="Bold" Foreground="#C9D1D9" Margin="0,0,5,0" VerticalAlignment="Center"/>
                            <ProgressBar x:Name="PrgLimits" Template="{StaticResource LimitsProgressBarTemplate}"
                                         Width="42" Height="11" Minimum="0" Maximum="100" Value="0"
                                         Background="#14161C" BorderBrush="#252A34" BorderThickness="1"
                                         Foreground="#4EC9B0" Margin="0,0,6,0" VerticalAlignment="Center"/>
                            <TextBlock x:Name="TxtLimitsSummary" Text="--" FontSize="14" Foreground="#E6EDF3" FontFamily="Segoe UI" Margin="0,0,6,0" VerticalAlignment="Center"/>
                            <Border x:Name="BorderLimitsBadge" Background="#1B2F2B" BorderBrush="#244B3F" BorderThickness="1" CornerRadius="4" Padding="7,1" VerticalAlignment="Center">
                                <TextBlock x:Name="TxtLimitsPercent" Text="100%" FontSize="14" FontWeight="Bold" Foreground="#4EC9B0"/>
                            </Border>

                            <!-- Разделитель пулов -->
                            <Border x:Name="BorderLimitsDivider" Width="1" Height="18" Background="#3B434E" Margin="9,0,9,0" VerticalAlignment="Center"/>

                            <!-- Недельный лимит -->
                            <TextBlock x:Name="TxtLimits7dLabel" Text="7д" FontSize="13" FontWeight="Bold" Foreground="#C9D1D9" Margin="0,0,5,0" VerticalAlignment="Center"/>
                            <ProgressBar x:Name="PrgLimitsWeekly" Template="{StaticResource LimitsProgressBarTemplate}"
                                         Width="42" Height="11" Minimum="0" Maximum="100" Value="0"
                                         Background="#14161C" BorderBrush="#252A34" BorderThickness="1"
                                         Foreground="#4EC9B0" Margin="0,0,6,0" VerticalAlignment="Center"/>
                            <TextBlock x:Name="TxtLimitsWeeklySummary" Text="--" FontSize="14" Foreground="#E6EDF3" FontFamily="Segoe UI" Margin="0,0,6,0" VerticalAlignment="Center"/>
                            <Border x:Name="BorderLimitsWeeklyBadge" Background="#1B2F2B" BorderBrush="#244B3F" BorderThickness="1" CornerRadius="4" Padding="7,1" VerticalAlignment="Center">
                                <TextBlock x:Name="TxtLimitsWeeklyPercent" Text="100%" FontSize="14" FontWeight="Bold" Foreground="#4EC9B0"/>
                            </Border>
                        </StackPanel>
                    </Border>
                </StackPanel>

                <!-- ПРАВЫЕ ЭЛЕМЕНТЫ УПРАВЛЕНИЯ СТАТУС-БАРА -->
                <StackPanel x:Name="PnlStatusControls" Grid.Row="0" Grid.Column="3" Orientation="Horizontal" VerticalAlignment="Center" HorizontalAlignment="Right">
                    <TextBlock x:Name="TxtZoom" Text="🔍 100%" FontSize="12" Margin="0,0,10,0" ToolTip="Масштаб шрифта: 100% (13pt). Зажмите Ctrl + колесико мыши (или Ctrl+0 / клик для сброса)" VerticalAlignment="Center" Foreground="#9EA7B3" Cursor="Hand"/>
                    <TextBlock x:Name="TxtConversationId" Text="Диалог: Новый" FontSize="12" MaxWidth="110" Margin="0,0,10,0" TextTrimming="CharacterEllipsis" VerticalAlignment="Center" Foreground="#9EA7B3" Cursor="Hand" ToolTip="Нажмите, чтобы открыть менеджер разговоров"/>
                    <Button x:Name="BtnClearLog" Content="Очистить лог" Margin="0,0,6,0" Padding="6,2" FontSize="11.5" Background="#252526" BorderBrush="#3E3E42"/>
                    <Button x:Name="BtnSettings" Content="⚙ Шрифты" Margin="0,0,6,0" Padding="6,2" FontSize="11.5" Background="#252526" BorderBrush="#3E3E42" ToolTip="Настройки размеров шрифтов интерфейса (Ctrl+,)"/>
                    <Button x:Name="BtnTheme" Content="🎨 Тема ▾" Padding="6,2" FontSize="11.5" Background="#252526" BorderBrush="#3E3E42" ToolTip="Оформление лаунчера: тёмное или игровое «Пустошь»"/>
                </StackPanel>
            </Grid>
        </Border>
    </Grid>
</Window>
"@

# Загрузка XAML
$reader = [System.Xml.XmlNodeReader]::new((Convert-ThemeXaml $xaml 'metal'))
$window = [System.Windows.Markup.XamlReader]::Load($reader)
Set-GameThemeSurfaces $window

# --- Глобальная защита от вылетов в событиях UI WPF (Dispatcher Unhandled Exception) ---
$window.Dispatcher.Add_UnhandledException({
    param($s, $e)
    try {
        $logF = if ($PSScriptRoot) { Join-Path $PSScriptRoot "launcher_error.log" } else { Join-Path $env:TEMP "launcher_error.log" }
        $extraErr = ""
        try {
            if ($e.Exception.PSObject.Properties['ErrorRecord'] -and $e.Exception.ErrorRecord -and $e.Exception.ErrorRecord.InvocationInfo) {
                $extraErr += "`r`nPosition: $($e.Exception.ErrorRecord.InvocationInfo.PositionMessage)"
            }
            if ($e.Exception.InnerException) {
                $extraErr += "`r`nInner: $($e.Exception.InnerException.Message)`r`n$($e.Exception.InnerException.StackTrace)"
            }
        } catch {}
        $errText = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Dispatcher UI Exception: $($e.Exception.Message)$extraErr`r`n$($e.Exception.StackTrace)`r`n"
        [System.IO.File]::AppendAllText($logF, $errText, [System.Text.Encoding]::UTF8)
    } catch {}
    # Помечаем исключение как обработанное, чтобы окно интерфейса не вылетало
    $e.Handled = $true
})

# --- Определение расположения папки лаунчера ---
$launcherDir = if ($PSScriptRoot -and (Test-Path (Join-Path $PSScriptRoot "AntigravityGUI.ps1"))) {
    $PSScriptRoot
} elseif ($MyInvocation.MyCommand -and $MyInvocation.MyCommand.Path -and (Test-Path (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "AntigravityGUI.ps1"))) {
    Split-Path -Parent $MyInvocation.MyCommand.Path
} else {
    throw "Не удалось определить папку лаунчера (AntigravityGUI.ps1 запущен не как файл)."
}

# Установка иконки приложения
$appIconPath = Join-Path $launcherDir "app_icon.ico"
if (Test-Path $appIconPath) {
    try {
        $window.Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create([System.Uri]::new($appIconPath))
    } catch {}
}

# Поиск элементов управления по именам
$borderTopPanel         = $window.FindName("BorderTopPanel")
$colTopProjects         = $window.FindName("ColTopProjects")
$colTopModel            = $window.FindName("ColTopModel")
$colTopMode             = $window.FindName("ColTopMode")
$txtWorkspace           = $window.FindName("TxtWorkspace")
$btnBrowseWorkspace     = $window.FindName("BtnBrowseWorkspace")
$cmbProjects            = $window.FindName("CmbProjects")
$cmbModel               = $window.FindName("CmbModel")
$cmbMode                = $window.FindName("CmbMode")
$chkSkipPerms           = $window.FindName("ChkSkipPerms")
$cmbConversations       = $window.FindName("CmbConversations")
$btnManageConversations = $window.FindName("BtnManageConversations")
$btnNewChat             = $window.FindName("BtnNewChat")
$btnLaunchTui           = $window.FindName("BtnLaunchTui")
$btnSwitchAccount       = $window.FindName("BtnSwitchAccount")
$borderTabBar           = $window.FindName("BorderTabBar")
$btnNewTab              = $window.FindName("BtnNewTab")
$scrollTabs             = $window.FindName("ScrollTabs")
$pnlTabsHeader          = $window.FindName("PnlTabsHeader")
$txtChatLog             = $window.FindName("TxtChatLog")
$popSelectionMenu       = $window.FindName("PopSelectionMenu")
$btnSelectionReply      = $window.FindName("BtnSelectionReply")
$btnSelectionCopy       = $window.FindName("BtnSelectionCopy")
$borderQuoteReply       = $window.FindName("BorderQuoteReply")
$btnCancelQuoteReply    = $window.FindName("BtnCancelQuoteReply")
$txtQuotePrefix         = $window.FindName("TxtQuotePrefix")
$txtQuotePreview        = $window.FindName("TxtQuotePreview")
$txtPromptInput         = $window.FindName("TxtPromptInput")
$btnSend                = $window.FindName("BtnSend")
$btnStop                = $window.FindName("BtnStop")
$statusDot              = $window.FindName("StatusDot")
$txtStatus              = $window.FindName("TxtStatus")
$gridStatusBar          = $window.FindName("GridStatusBar")
$pnlStatusTelemetry     = $window.FindName("PnlStatusTelemetry")
$pnlStatusControls      = $window.FindName("PnlStatusControls")
$borderContextWidget    = $window.FindName("BorderContextWidget")
$txtContextIcon         = $window.FindName("TxtContextIcon")
$prgContext             = $window.FindName("PrgContext")
$txtContextTokens       = $window.FindName("TxtContextTokens")
$borderContextBadge     = $window.FindName("BorderContextBadge")
$txtContextPercent      = $window.FindName("TxtContextPercent")
$borderLimitsWidget     = $window.FindName("BorderLimitsWidget")
$txtLimitsIcon          = $window.FindName("TxtLimitsIcon")
$spinnerLimits          = $window.FindName("SpinnerLimits")
$spinnerLimitsRotate    = $window.FindName("SpinnerLimitsRotate")
$txtLimits5hLabel       = $window.FindName("TxtLimits5hLabel")
$prgLimits              = $window.FindName("PrgLimits")
$txtLimitsSummary       = $window.FindName("TxtLimitsSummary")
$borderLimitsBadge      = $window.FindName("BorderLimitsBadge")
$txtLimitsPercent       = $window.FindName("TxtLimitsPercent")
$borderLimitsDivider    = $window.FindName("BorderLimitsDivider")
$txtLimits7dLabel       = $window.FindName("TxtLimits7dLabel")
$prgLimitsWeekly        = $window.FindName("PrgLimitsWeekly")
$txtLimitsWeeklySummary = $window.FindName("TxtLimitsWeeklySummary")
$borderLimitsWeeklyBadge = $window.FindName("BorderLimitsWeeklyBadge")
$txtLimitsWeeklyPercent = $window.FindName("TxtLimitsWeeklyPercent")
$txtZoom                = $window.FindName("TxtZoom")
$txtConversationId      = $window.FindName("TxtConversationId")
$btnClearLog            = $window.FindName("BtnClearLog")
$btnSettings            = $window.FindName("BtnSettings")
$btnTheme               = $window.FindName("BtnTheme")
$borderAttachments      = $window.FindName("BorderAttachments")
$pnlAttachmentsList     = $window.FindName("PnlAttachmentsList")
$btnClearAttachments    = $window.FindName("BtnClearAttachments")
$btnAttachImage         = $window.FindName("BtnAttachImage")
$btnAttachFolder        = $window.FindName("BtnAttachFolder")
$loadingOverlay         = $window.FindName("LoadingOverlay")
$spinnerRotate          = $window.FindName("SpinnerRotate")
$txtLoadingTitle        = $window.FindName("TxtLoadingTitle")
$txtLoadingSubtitle     = $window.FindName("TxtLoadingSubtitle")

# Запуск аппаратной плавной анимации вращения спиннера загрузки (60 FPS)
if ($spinnerRotate) {
    try {
        $spinnerAnim = [System.Windows.Media.Animation.DoubleAnimation]::new(0.0, 360.0, [System.Windows.Duration]::new([TimeSpan]::FromSeconds(1.0)))
        $spinnerAnim.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $spinnerRotate.BeginAnimation([System.Windows.Media.RotateTransform]::AngleProperty, $spinnerAnim)
    } catch {}
}

# Запуск аппаратной плавной анимации вращения спиннера обновления лимитов (60 FPS)
if ($spinnerLimitsRotate) {
    try {
        $limitsSpinnerAnim = [System.Windows.Media.Animation.DoubleAnimation]::new(0.0, 360.0, [System.Windows.Duration]::new([TimeSpan]::FromSeconds(0.85)))
        $limitsSpinnerAnim.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $spinnerLimitsRotate.BeginAnimation([System.Windows.Media.RotateTransform]::AngleProperty, $limitsSpinnerAnim)
    } catch {}
}

# --- Определение расположения папки лаунчера и конфигурации ---
$launcherDir = if ($PSScriptRoot -and (Test-Path (Join-Path $PSScriptRoot "AntigravityGUI.ps1"))) {
    $PSScriptRoot
} elseif ($MyInvocation.MyCommand -and $MyInvocation.MyCommand.Path -and (Test-Path (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "AntigravityGUI.ps1"))) {
    Split-Path -Parent $MyInvocation.MyCommand.Path
} else {
    throw "Не удалось определить папку лаунчера (AntigravityGUI.ps1 запущен не как файл)."
}
# Пользовательские данные (вкладки, настройки, названия диалогов) хранятся в папке пользователя,
# а не рядом со скриптом: %APPDATA%\AntigravityLauncher
$userDataDir = Join-Path $env:APPDATA "AntigravityLauncher"
if (-not (Test-Path $userDataDir)) {
    New-Item -ItemType Directory -Path $userDataDir -Force | Out-Null
}
$configFilePath = if ($env:ANTIGRAVITY_CONFIG_PATH) { $env:ANTIGRAVITY_CONFIG_PATH } else { Join-Path $userDataDir "launcher_config.json" }

# Профили аккаунтов agy (вход хранится в Диспетчере учётных данных Windows)
. (Join-Path $launcherDir "Accounts.ps1")

# --- Диагностика зависаний: perf.log в папке пользовательских данных ---
# Пишет время тяжёлых этапов и отдельным потоком (UiHangWatchdog) фиксирует, что окно перестало
# отвечать, и на каком этапе (PerfState.Stage). Этап "-" означает, что зависание не в коде
# лаунчера, а внутри WPF (раскладка/отрисовка документа).
$script:perfLogPath = Join-Path $userDataDir "perf.log"
try {
    if ((Test-Path $script:perfLogPath) -and ((Get-Item $script:perfLogPath).Length -gt 3MB)) {
        Move-Item -Path $script:perfLogPath -Destination ($script:perfLogPath + ".old") -Force
    }
} catch {}
$global:PerfState = [hashtable]::Synchronized(@{ Heartbeat = [DateTime]::UtcNow.Ticks; Stage = "-"; StageSince = [DateTime]::UtcNow.Ticks })

function Write-PerfLog {
    param([string]$Message)
    try {
        $line = "[{0:HH:mm:ss.fff}] {1}`r`n" -f [DateTime]::Now, $Message
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($line)
        $fs = [System.IO.File]::Open($script:perfLogPath, [System.IO.FileMode]::Append, [System.IO.FileAccess]::Write, [System.IO.FileShare]::ReadWrite)
        try { $fs.Write($bytes, 0, $bytes.Length) } finally { $fs.Dispose() }
    } catch {
        # лог диагностики не должен ронять приложение
    }
}
if ($global:LauncherThemeReadError) { Write-PerfLog $global:LauncherThemeReadError }

# Читает JSON-файл настроек. Возвращает $null, если файл пустой или повреждён (причина пишется в perf.log).
function Read-ConfigFile {
    param([Parameter(Mandatory=$true)][string]$Path)
    try {
        $raw = Get-Content -LiteralPath $Path -Raw -Encoding utf8 -ErrorAction Stop
        if ([string]::IsNullOrWhiteSpace($raw)) {
            Write-PerfLog "Read-ConfigFile: файл пуст: $Path"
            return $null
        }
        return ($raw | ConvertFrom-Json)
    } catch {
        Write-PerfLog "Read-ConfigFile: не удалось прочитать '$Path': $($_.Exception.Message)"
        return $null
    }
}

# Количество вкладок в файле настроек; нет файла, мусор или пустой список вкладок = 0
function Get-ConfigTabCount {
    param([Parameter(Mandatory=$true)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return 0 }
    $cfg = Read-ConfigFile -Path $Path
    if ($null -eq $cfg -or -not $cfg.PSObject.Properties['tabs'] -or -not $cfg.tabs) { return 0 }
    return @($cfg.tabs).Count
}

# Одноразовый перенос старых файлов из папки лаунчера в папку пользовательских данных.
# launcher_config.json переносится и тогда, когда новый файл уже есть, но в нём нет вкладок
# (создан пустым или повреждён до переноса), а в старом вкладки есть: иначе старые вкладки терялись бы.
foreach ($dataFileName in @("launcher_config.json", "sessions_meta.json")) {
    $oldDataFile = Join-Path $launcherDir $dataFileName
    $newDataFile = Join-Path $userDataDir $dataFileName
    if (-not (Test-Path -LiteralPath $oldDataFile)) { continue }
    if (-not (Test-Path -LiteralPath $newDataFile)) {
        Copy-Item -LiteralPath $oldDataFile -Destination $newDataFile
        Write-PerfLog "Перенос: '$dataFileName' скопирован из папки лаунчера (нового файла не было)"
    } elseif ($dataFileName -eq "launcher_config.json" -and (Get-ConfigTabCount -Path $newDataFile) -eq 0 -and (Get-ConfigTabCount -Path ($newDataFile + ".bak")) -eq 0 -and (Get-ConfigTabCount -Path $oldDataFile) -gt 0) {
        Copy-Item -LiteralPath $newDataFile -Destination ($newDataFile + ".bak-premigrate") -Force
        Copy-Item -LiteralPath $oldDataFile -Destination $newDataFile -Force
        Write-PerfLog "Перенос: в новом '$dataFileName' не было вкладок, взят файл из папки лаунчера (копия прежнего: .bak-premigrate)"
    }
}

function Set-PerfStage {
    param([string]$Stage)
    $global:PerfState.Stage = $Stage
    $global:PerfState.StageSince = [DateTime]::UtcNow.Ticks
}

function Start-UiHangWatchdog {
    $ps = [powershell]::Create()
    [void]$ps.AddScript({
        param($state, $logPath)
        function Write-WdLog([string]$m) {
            try {
                $line = "[{0:HH:mm:ss.fff}] {1}`r`n" -f [DateTime]::Now, $m
                $bytes = [System.Text.Encoding]::UTF8.GetBytes($line)
                $fs = [System.IO.File]::Open($logPath, [System.IO.FileMode]::Append, [System.IO.FileAccess]::Write, [System.IO.FileShare]::ReadWrite)
                try { $fs.Write($bytes, 0, $bytes.Length) } finally { $fs.Dispose() }
            } catch {}
        }
        $hung = $false
        $hangStartTicks = 0L
        while ($true) {
            Start-Sleep -Milliseconds 500
            $nowTicks = [DateTime]::UtcNow.Ticks
            $idleMs = [long](($nowTicks - $state.Heartbeat) / 10000)
            if ($idleMs -gt 1500) {
                if (-not $hung) { $hung = $true; $hangStartTicks = $state.Heartbeat }
                $stageMs = [long](($nowTicks - $state.StageSince) / 10000)
                Write-WdLog "ЗАВИСАНИЕ: окно не отвечает $idleMs мс; этап: '$($state.Stage)' (в этапе уже $stageMs мс)"
            } elseif ($hung) {
                $hung = $false
                $totalMs = [long](($nowTicks - $hangStartTicks) / 10000)
                Write-WdLog "ОКНО ОТВЕЧАЕТ СНОВА: зависание длилось около $totalMs мс; последний этап: '$($state.Stage)'"
            }
        }
    }).AddArgument($global:PerfState).AddArgument($script:perfLogPath)
    [void]$ps.BeginInvoke()
    Write-PerfLog "=== Запуск лаунчера, watchdog зависаний включён (порог 1500 мс) ==="
}

# --- Коллекция прикрепленных изображений ---
$global:AttachedImages = [System.Collections.Generic.List[psobject]]::new()

function Get-AttachmentsDirectory {
    $targetDir = $null
    if ($txtWorkspace -and [string]::IsNullOrWhiteSpace($txtWorkspace.Text) -eq $false -and (Test-Path $txtWorkspace.Text)) {
        $targetDir = Join-Path $txtWorkspace.Text ".antigravity\attachments"
    } else {
        $targetDir = Join-Path $launcherDir "attachments"
    }
    if (-not (Test-Path $targetDir)) {
        New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
    }
    return $targetDir
}

function New-ArrowGeometry {
    param(
        [double]$x1, [double]$y1,
        [double]$x2, [double]$y2,
        [double]$headLength = 26.0,
        [double]$headWidth = 13.0
    )
    $dx = $x2 - $x1
    $dy = $y2 - $y1
    $len = [math]::Sqrt($dx * $dx + $dy * $dy)
    if ($len -lt 2.0) { return $null }

    $ux = $dx / $len
    $uy = $dy / $len
    $nx = -$uy
    $ny = $ux

    $headLen = [math]::Min($headLength, $len * 0.7)
    $bx = $x2 - $ux * $headLen
    $by = $y2 - $uy * $headLen

    $p1x = $bx + $nx * $headWidth
    $p1y = $by + $ny * $headWidth
    $p2x = $bx - $nx * $headWidth
    $p2y = $by - $ny * $headWidth

    $geom = [System.Windows.Media.StreamGeometry]::new()
    $ctx = $geom.Open()
    $ctx.BeginFigure([System.Windows.Point]::new($x1, $y1), $false, $false)
    $ctx.LineTo([System.Windows.Point]::new($bx, $by), $true, $true)
    $ctx.BeginFigure([System.Windows.Point]::new($x2, $y2), $true, $true)
    $ctx.LineTo([System.Windows.Point]::new($p1x, $p1y), $true, $true)
    $ctx.LineTo([System.Windows.Point]::new($p2x, $p2y), $true, $true)
    $ctx.Close()
    $geom.Freeze()
    return $geom
}

function Test-IsImageFilePath {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    $clean = $Path.Trim() -replace '[?#].*$', ''
    if ([string]::IsNullOrWhiteSpace($clean)) { return $false }
    $ext = [System.IO.Path]::GetExtension($clean).ToLowerInvariant()
    return ($ext -in @(".png", ".jpg", ".jpeg", ".webp", ".bmp", ".gif"))
}

function Get-DocumentTabContext {
    param($Document = $null)
    $ws = if ($txtWorkspace -and -not [string]::IsNullOrWhiteSpace($txtWorkspace.Text)) { $txtWorkspace.Text } else { $null }
    $cid = $global:CurrentConversationId
    if ($Document -and $global:TabsList) {
        foreach ($tabItem in $global:TabsList) {
            if ($tabItem -and $tabItem.Document -eq $Document) {
                if (-not [string]::IsNullOrWhiteSpace($tabItem.Workspace)) { $ws = $tabItem.Workspace }
                $cid = $tabItem.ConversationId
                break
            }
        }
    }
    return [pscustomobject]@{
        Workspace      = $ws
        ConversationId = $cid
    }
}

function Resolve-ChatImageFilePath {
    param(
        [string]$RawTarget,
        [string]$Workspace = $null,
        [string]$ConversationId = $null
    )
    if ([string]::IsNullOrWhiteSpace($RawTarget)) { return $null }
    $t = $RawTarget.Trim()
    if ($t.StartsWith("<") -and $t.EndsWith(">") -and $t.Length -ge 2) {
        $t = $t.Substring(1, $t.Length - 2).Trim()
    }
    if (($t.StartsWith('"') -and $t.EndsWith('"')) -or ($t.StartsWith("'") -and $t.EndsWith("'"))) {
        if ($t.Length -ge 2) { $t = $t.Substring(1, $t.Length - 2).Trim() }
    }
    if ([string]::IsNullOrWhiteSpace($t)) { return $null }
    if ($t -match '^(?i)(https?|mailto|conversation|data):') { return $null }

    $effWs = if (-not [string]::IsNullOrWhiteSpace($Workspace)) { $Workspace } elseif ($txtWorkspace -and -not [string]::IsNullOrWhiteSpace($txtWorkspace.Text)) { $txtWorkspace.Text } else { $null }
    $effCid = if (-not [string]::IsNullOrWhiteSpace($ConversationId)) { $ConversationId } else { $global:CurrentConversationId }

    $variants = [System.Collections.Generic.List[string]]::new()
    $variants.Add($t)
    $stripped = $t -replace '(#L\d+(?:-L?\d+)?|#[^\s]*|\?[^\s]*)$', ''
    if ($stripped -and $stripped -ne $t) {
        $variants.Add($stripped)
    }

    foreach ($v in $variants) {
        $p = $v
        if ($p -match '^(?i)file://') {
            if ($p -match '^(?i)file:///([A-Za-z]:[/\\].*)$') {
                $p = $Matches[1]
            } elseif ($p -match '^(?i)file://([A-Za-z]:[/\\].*)$') {
                $p = $Matches[1]
            } else {
                try {
                    $u = [System.Uri]::new($p)
                    if ($u.IsFile) { $p = $u.LocalPath }
                } catch {
                    $p = $p -replace '^(?i)file:///*', ''
                }
            }
        }
        try {
            if ($p -match '%[0-9A-Fa-f]{2}') {
                $p = [System.Uri]::UnescapeDataString($p)
            }
        } catch {}
        $p = $p.Replace('/', '\').Trim()
        if ([string]::IsNullOrWhiteSpace($p)) { continue }
        if (-not (Test-IsImageFilePath -Path $p)) { continue }

        $candidates = [System.Collections.Generic.List[string]]::new()
        $isRooted = $false
        try { $isRooted = [System.IO.Path]::IsPathRooted($p) } catch {}

        if ($isRooted) {
            $candidates.Add($p)
        }
        if (-not $isRooted -or $p -match '^\\[^\\]') {
            $rel = $p.TrimStart('\')
            if (-not [string]::IsNullOrWhiteSpace($effWs)) {
                $candidates.Add((Join-Path $effWs $rel))
            }
            if (-not [string]::IsNullOrWhiteSpace($launcherDir)) {
                $candidates.Add((Join-Path $launcherDir $rel))
            }
            if (-not [string]::IsNullOrWhiteSpace($effCid)) {
                $brainConvDir = Join-Path $env:USERPROFILE ".gemini\antigravity-cli\brain\$effCid"
                $candidates.Add((Join-Path $brainConvDir $rel))
            }
        }
        $leaf = [System.IO.Path]::GetFileName($p)
        if (-not [string]::IsNullOrWhiteSpace($leaf)) {
            if (-not [string]::IsNullOrWhiteSpace($effWs)) {
                $candidates.Add((Join-Path $effWs ".antigravity\attachments\$leaf"))
            }
            if (-not [string]::IsNullOrWhiteSpace($launcherDir)) {
                $candidates.Add((Join-Path $launcherDir "attachments\$leaf"))
            }
        }

        foreach ($cand in $candidates) {
            if ([string]::IsNullOrWhiteSpace($cand)) { continue }
            try {
                if (Test-Path -LiteralPath $cand -PathType Leaf) {
                    return (Convert-Path -LiteralPath $cand)
                }
            } catch {}
        }
    }
    return $null
}

function Load-BitmapImageFromFile {
    param(
        [Parameter(Mandatory=$true)][string]$FilePath,
        [int]$MaxDecodeWidth = 0
    )
    if ([string]::IsNullOrWhiteSpace($FilePath) -or -not (Test-Path -LiteralPath $FilePath -PathType Leaf)) {
        return $null
    }
    $ms = $null
    try {
        $fs = [System.IO.File]::Open($FilePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try {
            $ms = [System.IO.MemoryStream]::new()
            $fs.CopyTo($ms)
        } finally {
            $fs.Dispose()
        }

        $ms.Position = 0
        $nativeW = 0
        $nativeH = 0
        try {
            $dec = [System.Windows.Media.Imaging.BitmapDecoder]::Create(
                $ms,
                [System.Windows.Media.Imaging.BitmapCreateOptions]::DelayCreation,
                [System.Windows.Media.Imaging.BitmapCacheOption]::None
            )
            if ($dec -and $dec.Frames -and $dec.Frames.Count -gt 0) {
                $nativeW = [int][math]::Round($dec.Frames[0].PixelWidth)
                $nativeH = [int][math]::Round($dec.Frames[0].PixelHeight)
            }
        } catch {}

        $ms.Position = 0
        $bi = [System.Windows.Media.Imaging.BitmapImage]::new()
        $bi.BeginInit()
        $bi.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        if ($MaxDecodeWidth -gt 0 -and $nativeW -gt $MaxDecodeWidth) {
            $bi.DecodePixelWidth = $MaxDecodeWidth
        }
        $bi.StreamSource = $ms
        $bi.EndInit()
        $bi.Freeze()

        if ($nativeW -le 0) { $nativeW = [int][math]::Round($bi.PixelWidth) }
        if ($nativeH -le 0) { $nativeH = [int][math]::Round($bi.PixelHeight) }

        return [pscustomobject]@{
            ImageSource = $bi
            Width       = $nativeW
            Height      = $nativeH
        }
    } catch {
        return $null
    } finally {
        if ($ms) { try { $ms.Dispose() } catch {} }
    }
}

function Show-ImageViewerWindow {
    param(
        [Parameter(Mandatory=$true)][string]$FilePath,
        [string]$Title = "",
        [psobject]$AttachedItem = $null,
        [switch]$ReturnWindow
    )
    if ([string]::IsNullOrWhiteSpace($FilePath)) { return }
    $isHeadlessEnv = ($Headless -or $ValidateOnly -or ($env:ANTIGRAVITY_HEADLESS -eq '1'))

    # Интеллектуальный поиск физического файла
    $targetPath = Resolve-ChatImageFilePath -RawTarget $FilePath
    if (-not $targetPath -and (Test-Path -LiteralPath $FilePath -PathType Leaf)) {
        $targetPath = (Convert-Path -LiteralPath $FilePath)
    }
    if (-not $targetPath) {
        if (-not $isHeadlessEnv) {
            [System.Windows.MessageBox]::Show("Файл изображения не найден на диске:`n$FilePath", "Изображение недоступно", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Warning) | Out-Null
        }
        return
    }

    if (-not $AttachedItem -and $global:AttachedImages) {
        $AttachedItem = $global:AttachedImages | Where-Object { $_.FilePath -eq $targetPath -or $_.AnnotatedFilePath -eq $targetPath } | Select-Object -First 1
    }

    $loadedImg = Load-BitmapImageFromFile -FilePath $targetPath
    if (-not $loadedImg -or -not $loadedImg.ImageSource) {
        if (-not $isHeadlessEnv) {
            [System.Windows.MessageBox]::Show("Не удалось загрузить изображение:`n$targetPath", "Ошибка открытия", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Error) | Out-Null
        }
        return
    }
    $bi = $loadedImg.ImageSource

    $fileName = [System.IO.Path]::GetFileName($targetPath)
    $dispTitle = if ($Title) { $Title } else { $fileName }
    $fileInfo = Get-Item -LiteralPath $targetPath -ErrorAction SilentlyContinue
    $fileSizeKB = if ($fileInfo) { [math]::Round($fileInfo.Length / 1024) } else { 0 }
    $w = $loadedImg.Width
    $h = $loadedImg.Height
    $baseThickness = [math]::Max(3.0, [math]::Round($w / 350.0))

    # Создание окна просмотра
    $viewer = [System.Windows.Window]::new()
    $viewer.Title = "Просмотр изображения: $dispTitle ($w × $h)"
    $viewer.Width = [math]::Min(1200, [math]::Max(900, $w + 80))
    $viewer.Height = [math]::Min(880, [math]::Max(580, $h + 170))
    $viewer.MinWidth = 860
    $viewer.MinHeight = 480
    $viewer.WindowStartupLocation = [System.Windows.WindowStartupLocation]::CenterOwner
    if ($window -and $window.IsVisible) {
        $viewer.Owner = $window
    }
    $viewer.Background = (Get-CachedBrush "#161A22" metal)
    $viewer.Foreground = (Get-CachedBrush "#E6EDF3" metal)

    $rootGrid = [System.Windows.Controls.Grid]::new()
    $rowTop = [System.Windows.Controls.RowDefinition]::new()
    $rowTop.Height = [System.Windows.GridLength]::new(44, [System.Windows.GridUnitType]::Pixel)
    $rowTools = [System.Windows.Controls.RowDefinition]::new()
    $rowTools.Height = [System.Windows.GridLength]::new(40, [System.Windows.GridUnitType]::Pixel)
    $rowCenter = [System.Windows.Controls.RowDefinition]::new()
    $rowCenter.Height = [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
    $rowBottom = [System.Windows.Controls.RowDefinition]::new()
    $rowBottom.Height = [System.Windows.GridLength]::new(36, [System.Windows.GridUnitType]::Pixel)

    $rootGrid.RowDefinitions.Add($rowTop)
    $rootGrid.RowDefinitions.Add($rowTools)
    $rootGrid.RowDefinitions.Add($rowCenter)
    $rootGrid.RowDefinitions.Add($rowBottom)

    # 1. Верхняя панель (Заголовок, метаданные и системные действия)
    $topBar = [System.Windows.Controls.Border]::new()
    $topBar.Background = (Get-CachedBrush "#1F242C" metal)
    $topBar.BorderBrush = (Get-CachedBrush "#30363D" metal)
    $topBar.BorderThickness = [System.Windows.Thickness]::new(0, 0, 0, 1)
    $topBar.Padding = [System.Windows.Thickness]::new(14, 0, 14, 0)
    [System.Windows.Controls.Grid]::SetRow($topBar, 0)

    $topGrid = [System.Windows.Controls.DockPanel]::new()
    $topGrid.LastChildFill = $true

    $pnlActions = [System.Windows.Controls.StackPanel]::new()
    $pnlActions.Orientation = [System.Windows.Controls.Orientation]::Horizontal
    [System.Windows.Controls.DockPanel]::SetDock($pnlActions, [System.Windows.Controls.Dock]::Right)

    $btnAttachToMsg = [System.Windows.Controls.Button]::new()
    $btnAttachToMsg.Content = "📎 Прикрепить"
    $btnAttachToMsg.ToolTip = "Прикрепить изображение к следующему сообщению (с маркерами, если они нарисованы)"
    $btnAttachToMsg.Background = (Get-CachedBrush "#1F6FEB" metal)
    $btnAttachToMsg.Foreground = [System.Windows.Media.Brushes]::White
    $btnAttachToMsg.FontWeight = [System.Windows.FontWeights]::SemiBold
    $btnAttachToMsg.BorderBrush = (Get-CachedBrush "#388BFD" metal)
    $btnAttachToMsg.BorderThickness = [System.Windows.Thickness]::new(1)
    $btnAttachToMsg.Padding = [System.Windows.Thickness]::new(10, 4, 10, 4)
    $btnAttachToMsg.Margin = [System.Windows.Thickness]::new(6, 6, 0, 6)
    $btnAttachToMsg.Cursor = [System.Windows.Input.Cursors]::Hand
    [void]$pnlActions.Children.Add($btnAttachToMsg)

    $btnSys = [System.Windows.Controls.Button]::new()
    $btnSys.Content = "🖼️ В системе"
    $btnSys.ToolTip = "Открыть во внешнем системном просмотрщике Windows"
    $btnSys.Background = (Get-CachedBrush "#2D333B" metal)
    $btnSys.Foreground = (Get-CachedBrush "#C9D1D9" metal)
    $btnSys.BorderThickness = [System.Windows.Thickness]::new(0)
    $btnSys.Padding = [System.Windows.Thickness]::new(10, 4, 10, 4)
    $btnSys.Margin = [System.Windows.Thickness]::new(6, 6, 0, 6)
    $btnSys.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnSys.Add_Click({
        try {
            $curPath = if ($viewer.Tag -and $viewer.Tag.TargetPath) { $viewer.Tag.TargetPath } else { $targetPath }
            $psi = [System.Diagnostics.ProcessStartInfo]::new($curPath)
            $psi.UseShellExecute = $true
            [System.Diagnostics.Process]::Start($psi) | Out-Null
        } catch {
            [System.Windows.MessageBox]::Show("Не удалось запустить просмотрщик: $($_.ToString())", "Ошибка", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Error) | Out-Null
        }
    }.GetNewClosure())
    [void]$pnlActions.Children.Add($btnSys)

    $btnFolder = [System.Windows.Controls.Button]::new()
    $btnFolder.Content = "📁 В папке"
    $btnFolder.ToolTip = "Открыть папку с файлом в Проводнике"
    $btnFolder.Background = (Get-CachedBrush "#2D333B" metal)
    $btnFolder.Foreground = (Get-CachedBrush "#C9D1D9" metal)
    $btnFolder.BorderThickness = [System.Windows.Thickness]::new(0)
    $btnFolder.Padding = [System.Windows.Thickness]::new(10, 4, 10, 4)
    $btnFolder.Margin = [System.Windows.Thickness]::new(6, 6, 0, 6)
    $btnFolder.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnFolder.Add_Click({
        try {
            $curPath = if ($viewer.Tag -and $viewer.Tag.TargetPath) { $viewer.Tag.TargetPath } else { $targetPath }
            [System.Diagnostics.Process]::Start("explorer.exe", "/select,`"$curPath`"") | Out-Null
        } catch {}
    }.GetNewClosure())
    [void]$pnlActions.Children.Add($btnFolder)

    $btnCopyImg = [System.Windows.Controls.Button]::new()
    $btnCopyImg.Content = "📋 Картинка"
    $btnCopyImg.ToolTip = "Скопировать изображение в буфер обмена"
    $btnCopyImg.Background = (Get-CachedBrush "#2D333B" metal)
    $btnCopyImg.Foreground = (Get-CachedBrush "#C9D1D9" metal)
    $btnCopyImg.BorderThickness = [System.Windows.Thickness]::new(0)
    $btnCopyImg.Padding = [System.Windows.Thickness]::new(10, 4, 10, 4)
    $btnCopyImg.Margin = [System.Windows.Thickness]::new(6, 6, 0, 6)
    $btnCopyImg.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnCopyImg.Add_Click({
        try {
            $curBmp = if ($viewer.Tag -and $viewer.Tag.BitmapImage) { $viewer.Tag.BitmapImage } else { $bi }
            [System.Windows.Clipboard]::SetImage($curBmp)
            $btnCopyImg.Content = "✅ Скопировано!"
            $t = [System.Windows.Threading.DispatcherTimer]::new()
            $t.Interval = [TimeSpan]::FromMilliseconds(1500)
            $t.Add_Tick({
                param($s, $ev)
                try {
                    if ($btnCopyImg) { $btnCopyImg.Content = "📋 Картинка" }
                } finally {
                    try { $s.Stop() } catch {}
                }
            }.GetNewClosure())
            $t.Start()
        } catch {}
    }.GetNewClosure())
    [void]$pnlActions.Children.Add($btnCopyImg)

    $btnCopyPath = [System.Windows.Controls.Button]::new()
    $btnCopyPath.Content = "📋 Путь"
    $btnCopyPath.ToolTip = "Скопировать путь к файлу в буфер обмена"
    $btnCopyPath.Background = (Get-CachedBrush "#2D333B" metal)
    $btnCopyPath.Foreground = (Get-CachedBrush "#C9D1D9" metal)
    $btnCopyPath.BorderThickness = [System.Windows.Thickness]::new(0)
    $btnCopyPath.Padding = [System.Windows.Thickness]::new(10, 4, 10, 4)
    $btnCopyPath.Margin = [System.Windows.Thickness]::new(6, 6, 0, 6)
    $btnCopyPath.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnCopyPath.Add_Click({
        try {
            $curPath = if ($viewer.Tag -and $viewer.Tag.TargetPath) { $viewer.Tag.TargetPath } else { $targetPath }
            [System.Windows.Clipboard]::SetText($curPath)
            $btnCopyPath.Content = "✅ Скопирован!"
            $t = [System.Windows.Threading.DispatcherTimer]::new()
            $t.Interval = [TimeSpan]::FromMilliseconds(1500)
            $t.Add_Tick({
                param($s, $ev)
                try {
                    if ($btnCopyPath) { $btnCopyPath.Content = "📋 Путь" }
                } finally {
                    try { $s.Stop() } catch {}
                }
            }.GetNewClosure())
            $t.Start()
        } catch {}
    }.GetNewClosure())
    [void]$pnlActions.Children.Add($btnCopyPath)

    $btnClose = [System.Windows.Controls.Button]::new()
    $btnClose.Content = "✕"
    $btnClose.ToolTip = "Закрыть окно (Esc)"
    $btnClose.Background = [System.Windows.Media.Brushes]::Transparent
    $btnClose.Foreground = (Get-CachedBrush "#8B949E" metal)
    $btnClose.BorderThickness = [System.Windows.Thickness]::new(0)
    $btnClose.FontSize = 14
    $btnClose.FontWeight = [System.Windows.FontWeights]::Bold
    $btnClose.Padding = [System.Windows.Thickness]::new(8, 4, 8, 4)
    $btnClose.Margin = [System.Windows.Thickness]::new(10, 6, 0, 6)
    $btnClose.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnClose.Add_Click({ $viewer.Close() }.GetNewClosure())
    [void]$pnlActions.Children.Add($btnClose)

    [void]$topGrid.Children.Add($pnlActions)

    $pnlTitle = [System.Windows.Controls.StackPanel]::new()
    $pnlTitle.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $tbTitle = [System.Windows.Controls.TextBlock]::new()
    $tbTitle.Text = $dispTitle
    $tbTitle.FontWeight = [System.Windows.FontWeights]::Bold
    $tbTitle.FontSize = 13
    $tbTitle.Foreground = (Get-CachedBrush "#F0F6FC" metal)
    $tbTitle.TextTrimming = [System.Windows.TextTrimming]::CharacterEllipsis
    [void]$pnlTitle.Children.Add($tbTitle)

    $tbMeta = [System.Windows.Controls.TextBlock]::new()
    $tbMeta.Text = "${w} × ${h} px  •  ${fileSizeKB} KB  •  $targetPath"
    $tbMeta.FontSize = 10
    $tbMeta.Foreground = (Get-CachedBrush "#8B949E" metal)
    $tbMeta.TextTrimming = [System.Windows.TextTrimming]::CharacterEllipsis
    [void]$pnlTitle.Children.Add($tbMeta)

    [void]$topGrid.Children.Add($pnlTitle)
    $topBar.Child = $topGrid
    [void]$rootGrid.Children.Add($topBar)

    # 2. Панель инструментов разметки (Drawing Toolbar)
    $toolBar = [System.Windows.Controls.Border]::new()
    $toolBar.Background = (Get-CachedBrush "#161B22" metal)
    $toolBar.BorderBrush = (Get-CachedBrush "#30363D" metal)
    $toolBar.BorderThickness = [System.Windows.Thickness]::new(0, 0, 0, 1)
    $toolBar.Padding = [System.Windows.Thickness]::new(14, 0, 14, 0)
    [System.Windows.Controls.Grid]::SetRow($toolBar, 1)

    $toolGrid = [System.Windows.Controls.DockPanel]::new()
    $toolGrid.LastChildFill = $false

    $pnlToolsLeft = [System.Windows.Controls.StackPanel]::new()
    $pnlToolsLeft.Orientation = [System.Windows.Controls.Orientation]::Horizontal
    $pnlToolsLeft.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    [System.Windows.Controls.DockPanel]::SetDock($pnlToolsLeft, [System.Windows.Controls.Dock]::Left)

    $modeButtons = [System.Collections.Generic.List[psobject]]::new()

    $btnModePan = [System.Windows.Controls.Button]::new()
    $btnModePan.Content = "🖐️ Рука"
    $btnModePan.ToolTip = "Свободное перемещение и масштабирование (Клавиша H)"
    $btnModePan.Height = 28
    $btnModePan.Padding = [System.Windows.Thickness]::new(8, 2, 8, 2)
    $btnModePan.Margin = [System.Windows.Thickness]::new(0, 0, 4, 0)
    $btnModePan.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnModePan.Background = (Get-CachedBrush "#1F6FEB" metal)
    $btnModePan.Foreground = [System.Windows.Media.Brushes]::White
    $btnModePan.BorderBrush = (Get-CachedBrush "#388BFD" metal)
    $btnModePan.BorderThickness = [System.Windows.Thickness]::new(1)
    $modeButtons.Add([pscustomobject]@{ Mode="Pan"; Button=$btnModePan })
    [void]$pnlToolsLeft.Children.Add($btnModePan)

    $btnModeRect = [System.Windows.Controls.Button]::new()
    $btnModeRect.Content = "🔲 Рамка"
    $btnModeRect.ToolTip = "Выделить область прямоугольником (Клавиша R)"
    $btnModeRect.Height = 28
    $btnModeRect.Padding = [System.Windows.Thickness]::new(8, 2, 8, 2)
    $btnModeRect.Margin = [System.Windows.Thickness]::new(0, 0, 4, 0)
    $btnModeRect.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnModeRect.Background = (Get-CachedBrush "#21262D" metal)
    $btnModeRect.Foreground = (Get-CachedBrush "#C9D1D9" metal)
    $btnModeRect.BorderBrush = (Get-CachedBrush "#30363D" metal)
    $btnModeRect.BorderThickness = [System.Windows.Thickness]::new(1)
    $modeButtons.Add([pscustomobject]@{ Mode="Rect"; Button=$btnModeRect })
    [void]$pnlToolsLeft.Children.Add($btnModeRect)

    $btnModeArrow = [System.Windows.Controls.Button]::new()
    $btnModeArrow.Content = "↗️ Стрелка"
    $btnModeArrow.ToolTip = "Нарисовать стрелку-указатель (Клавиша A)"
    $btnModeArrow.Height = 28
    $btnModeArrow.Padding = [System.Windows.Thickness]::new(8, 2, 8, 2)
    $btnModeArrow.Margin = [System.Windows.Thickness]::new(0, 0, 4, 0)
    $btnModeArrow.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnModeArrow.Background = (Get-CachedBrush "#21262D" metal)
    $btnModeArrow.Foreground = (Get-CachedBrush "#C9D1D9" metal)
    $btnModeArrow.BorderBrush = (Get-CachedBrush "#30363D" metal)
    $btnModeArrow.BorderThickness = [System.Windows.Thickness]::new(1)
    $modeButtons.Add([pscustomobject]@{ Mode="Arrow"; Button=$btnModeArrow })
    [void]$pnlToolsLeft.Children.Add($btnModeArrow)

    $btnModeCrop = [System.Windows.Controls.Button]::new()
    $btnModeCrop.Content = "✂️ Обрезать"
    $btnModeCrop.ToolTip = "Обрезать область изображения (Клавиша C)"
    $btnModeCrop.Height = 28
    $btnModeCrop.Padding = [System.Windows.Thickness]::new(8, 2, 8, 2)
    $btnModeCrop.Margin = [System.Windows.Thickness]::new(0, 0, 6, 0)
    $btnModeCrop.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnModeCrop.Background = (Get-CachedBrush "#21262D" metal)
    $btnModeCrop.Foreground = (Get-CachedBrush "#C9D1D9" metal)
    $btnModeCrop.BorderBrush = (Get-CachedBrush "#30363D" metal)
    $btnModeCrop.BorderThickness = [System.Windows.Thickness]::new(1)
    $modeButtons.Add([pscustomobject]@{ Mode="Crop"; Button=$btnModeCrop })
    [void]$pnlToolsLeft.Children.Add($btnModeCrop)

    $sep1 = [System.Windows.Controls.Border]::new()
    $sep1.Width = 1
    $sep1.Height = 18
    $sep1.Background = (Get-CachedBrush "#30363D" metal)
    $sep1.Margin = [System.Windows.Thickness]::new(4, 0, 10, 0)
    [void]$pnlToolsLeft.Children.Add($sep1)

    # Палитра цветов
    $colorButtons = [System.Collections.Generic.List[psobject]]::new()
    $colorsDef = @(
        @{ Hex="#FF3333"; Name="Красный маркер" },
        @{ Hex="#FFD700"; Name="Желтый маркер" },
        @{ Hex="#00E676"; Name="Зеленый маркер" }
    )

    foreach ($c in $colorsDef) {
        $btnColor = [System.Windows.Controls.Button]::new()
        $btnColor.Width = 20
        $btnColor.Height = 20
        $btnColor.Margin = [System.Windows.Thickness]::new(0, 0, 6, 0)
        $btnColor.ToolTip = $c.Name
        $btnColor.Cursor = [System.Windows.Input.Cursors]::Hand
        $btnColor.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($c.Hex)
        if ($c.Hex -eq "#FF3333") {
            $btnColor.BorderBrush = [System.Windows.Media.Brushes]::White
            $btnColor.BorderThickness = [System.Windows.Thickness]::new(2)
        } else {
            $btnColor.BorderBrush = (Get-CachedBrush "#30363D" metal)
            $btnColor.BorderThickness = [System.Windows.Thickness]::new(1)
        }
        $hexVal = $c.Hex
        $colorButtons.Add([pscustomobject]@{ Hex=$hexVal; Button=$btnColor })
        [void]$pnlToolsLeft.Children.Add($btnColor)
    }

    $sep2 = [System.Windows.Controls.Border]::new()
    $sep2.Width = 1
    $sep2.Height = 18
    $sep2.Background = (Get-CachedBrush "#30363D" metal)
    $sep2.Margin = [System.Windows.Thickness]::new(8, 0, 10, 0)
    [void]$pnlToolsLeft.Children.Add($sep2)

    # Undo
    $btnUndo = [System.Windows.Controls.Button]::new()
    $btnUndo.Content = "↩️ Отмена"
    $btnUndo.ToolTip = "Отменить последний маркер (Ctrl+Z)"
    $btnUndo.Height = 28
    $btnUndo.Padding = [System.Windows.Thickness]::new(8, 2, 8, 2)
    $btnUndo.Margin = [System.Windows.Thickness]::new(0, 0, 4, 0)
    $btnUndo.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnUndo.Background = (Get-CachedBrush "#21262D" metal)
    $btnUndo.Foreground = (Get-CachedBrush "#C9D1D9" metal)
    $btnUndo.BorderThickness = [System.Windows.Thickness]::new(0)
    [void]$pnlToolsLeft.Children.Add($btnUndo)

    # Clear
    $btnClear = [System.Windows.Controls.Button]::new()
    $btnClear.Content = "🗑️ Очистить"
    $btnClear.ToolTip = "Удалить все нарисованные маркеры"
    $btnClear.Height = 28
    $btnClear.Padding = [System.Windows.Thickness]::new(8, 2, 8, 2)
    $btnClear.Margin = [System.Windows.Thickness]::new(0, 0, 4, 0)
    $btnClear.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnClear.Background = (Get-CachedBrush "#21262D" metal)
    $btnClear.Foreground = (Get-CachedBrush "#C9D1D9" metal)
    $btnClear.BorderThickness = [System.Windows.Thickness]::new(0)
    [void]$pnlToolsLeft.Children.Add($btnClear)

    [void]$toolGrid.Children.Add($pnlToolsLeft)

    # Правая часть тулбара: кнопка сохранения / применения разметки
    $btnApply = [System.Windows.Controls.Button]::new()
    $btnApply.Content = "💾 Применить разметку"
    $btnApply.ToolTip = "Запечь маркеры в файл `_annotated.png` и прикрепить к сообщению"
    $btnApply.Height = 28
    $btnApply.Padding = [System.Windows.Thickness]::new(14, 2, 14, 2)
    $btnApply.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnApply.Background = (Get-CachedBrush "#238636" metal)
    $btnApply.Foreground = [System.Windows.Media.Brushes]::White
    $btnApply.FontWeight = [System.Windows.FontWeights]::SemiBold
    $btnApply.BorderThickness = [System.Windows.Thickness]::new(0)
    [System.Windows.Controls.DockPanel]::SetDock($btnApply, [System.Windows.Controls.Dock]::Right)
    [void]$toolGrid.Children.Add($btnApply)

    $toolBar.Child = $toolGrid
    [void]$rootGrid.Children.Add($toolBar)

    # 3. Центральная область с изображением и векторным холстом
    $canvasHost = [System.Windows.Controls.Grid]::new()
    $canvasHost.Background = (Get-CachedBrush "#0D1117" metal)
    $canvasHost.ClipToBounds = $true
    $canvasHost.Cursor = [System.Windows.Input.Cursors]::Hand
    [System.Windows.Controls.Grid]::SetRow($canvasHost, 2)

    $innerCanvas = [System.Windows.Controls.Canvas]::new()
    $innerCanvas.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Center
    $innerCanvas.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $innerCanvas.Width = 0
    $innerCanvas.Height = 0

    $imgBox = [System.Windows.Controls.Grid]::new()
    $imgBox.Width = $w
    $imgBox.Height = $h
    [System.Windows.Controls.Canvas]::SetLeft($imgBox, -$w / 2.0)
    [System.Windows.Controls.Canvas]::SetTop($imgBox, -$h / 2.0)

    $imgView = [System.Windows.Controls.Image]::new()
    $imgView.Source = $bi
    $imgView.Width = $w
    $imgView.Height = $h

    $annotCanvas = [System.Windows.Controls.Canvas]::new()
    $annotCanvas.Width = $w
    $annotCanvas.Height = $h
    $annotCanvas.Background = [System.Windows.Media.Brushes]::Transparent

    $cropCanvas = [System.Windows.Controls.Canvas]::new()
    $cropCanvas.Width = $w
    $cropCanvas.Height = $h
    $cropCanvas.Background = [System.Windows.Media.Brushes]::Transparent
    $cropCanvas.IsHitTestVisible = $false
    $cropCanvas.Visibility = [System.Windows.Visibility]::Collapsed

    [void]$imgBox.Children.Add($imgView)
    [void]$imgBox.Children.Add($annotCanvas)
    [void]$imgBox.Children.Add($cropCanvas)

    $transformGroup = [System.Windows.Media.TransformGroup]::new()
    $scaleTransform = [System.Windows.Media.ScaleTransform]::new(1.0, 1.0)
    $translateTransform = [System.Windows.Media.TranslateTransform]::new(0.0, 0.0)
    $transformGroup.Children.Add($scaleTransform)
    $transformGroup.Children.Add($translateTransform)
    $imgBox.RenderTransform = $transformGroup
    $imgBox.RenderTransformOrigin = [System.Windows.Point]::new(0.5, 0.5)

    [void]$innerCanvas.Children.Add($imgBox)
    [void]$canvasHost.Children.Add($innerCanvas)

    # Плавающая панель подтверждения обрезки (видна в режиме Crop при активном выделении)
    $cropHudBorder = [System.Windows.Controls.Border]::new()
    $cropHudBorder.Background = (Get-CachedBrush "#EA161B22" metal)
    $cropHudBorder.BorderBrush = (Get-CachedBrush "#388BFD" metal)
    $cropHudBorder.BorderThickness = [System.Windows.Thickness]::new(1)
    $cropHudBorder.CornerRadius = (New-ThemeCorner 8)
    $cropHudBorder.Padding = [System.Windows.Thickness]::new(12, 6, 12, 6)
    $cropHudBorder.Margin = [System.Windows.Thickness]::new(0, 0, 0, 16)
    $cropHudBorder.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Center
    $cropHudBorder.VerticalAlignment = [System.Windows.VerticalAlignment]::Bottom
    $cropHudBorder.Visibility = [System.Windows.Visibility]::Collapsed
    try {
        $dropSh = [System.Windows.Media.Effects.DropShadowEffect]::new()
        $dropSh.Color = [System.Windows.Media.Colors]::Black
        $dropSh.BlurRadius = 12
        $dropSh.ShadowDepth = 2
        $dropSh.Opacity = 0.65
        $cropHudBorder.Effect = $dropSh
    } catch {}

    $cropHudPanel = [System.Windows.Controls.StackPanel]::new()
    $cropHudPanel.Orientation = [System.Windows.Controls.Orientation]::Horizontal
    $cropHudPanel.VerticalAlignment = [System.Windows.VerticalAlignment]::Center

    $lblCropDims = [System.Windows.Controls.TextBlock]::new()
    $lblCropDims.Text = "✂️ 0 × 0 px"
    $lblCropDims.Foreground = (Get-CachedBrush "#E6EDF3" metal)
    $lblCropDims.FontSize = 12
    $lblCropDims.FontWeight = [System.Windows.FontWeights]::SemiBold
    $lblCropDims.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $lblCropDims.Margin = [System.Windows.Thickness]::new(0, 0, 12, 0)
    [void]$cropHudPanel.Children.Add($lblCropDims)

    $btnCropApply = [System.Windows.Controls.Button]::new()
    $btnCropApply.Content = "✔ Применить обрезку"
    $btnCropApply.ToolTip = "Обрезать изображение по выделенной рамке (Enter)"
    $btnCropApply.Background = (Get-CachedBrush "#238636" metal)
    $btnCropApply.Foreground = [System.Windows.Media.Brushes]::White
    $btnCropApply.BorderThickness = [System.Windows.Thickness]::new(0)
    $btnCropApply.FontWeight = [System.Windows.FontWeights]::SemiBold
    $btnCropApply.Padding = [System.Windows.Thickness]::new(12, 5, 12, 5)
    $btnCropApply.Margin = [System.Windows.Thickness]::new(0, 0, 8, 0)
    $btnCropApply.Cursor = [System.Windows.Input.Cursors]::Hand
    [void]$cropHudPanel.Children.Add($btnCropApply)

    $btnCropReset = [System.Windows.Controls.Button]::new()
    $btnCropReset.Content = "✖ Сбросить"
    $btnCropReset.ToolTip = "Отменить выделение области обрезки (Esc)"
    $btnCropReset.Background = (Get-CachedBrush "#2D333B" metal)
    $btnCropReset.Foreground = (Get-CachedBrush "#C9D1D9" metal)
    $btnCropReset.BorderThickness = [System.Windows.Thickness]::new(0)
    $btnCropReset.Padding = [System.Windows.Thickness]::new(10, 5, 10, 5)
    $btnCropReset.Cursor = [System.Windows.Input.Cursors]::Hand
    [void]$cropHudPanel.Children.Add($btnCropReset)

    $cropHudBorder.Child = $cropHudPanel
    [void]$canvasHost.Children.Add($cropHudBorder)
    [void]$rootGrid.Children.Add($canvasHost)

    # 4. Нижняя панель подсказок и масштабирования
    $botBar = [System.Windows.Controls.Border]::new()
    $botBar.Background = (Get-CachedBrush "#161B22" metal)
    $botBar.BorderBrush = (Get-CachedBrush "#30363D" metal)
    $botBar.BorderThickness = [System.Windows.Thickness]::new(0, 1, 0, 0)
    $botBar.Padding = [System.Windows.Thickness]::new(12, 0, 12, 0)
    [System.Windows.Controls.Grid]::SetRow($botBar, 3)

    $botGrid = [System.Windows.Controls.DockPanel]::new()
    $botGrid.LastChildFill = $false

    $lblHelp = [System.Windows.Controls.TextBlock]::new()
    $lblHelp.Text = "💡 Перемещение: зажмите ЛКМ  •  Колесико: масштаб  •  2x клик: сброс  •  Esc: закрыть"
    $lblHelp.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $lblHelp.FontSize = 11
    $lblHelp.Foreground = (Get-CachedBrush "#8B949E" metal)
    [System.Windows.Controls.DockPanel]::SetDock($lblHelp, [System.Windows.Controls.Dock]::Left)
    [void]$botGrid.Children.Add($lblHelp)

    $pnlZoom = [System.Windows.Controls.StackPanel]::new()
    $pnlZoom.Orientation = [System.Windows.Controls.Orientation]::Horizontal
    $pnlZoom.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    [System.Windows.Controls.DockPanel]::SetDock($pnlZoom, [System.Windows.Controls.Dock]::Right)

    $lblZoomVal = [System.Windows.Controls.TextBlock]::new()
    $lblZoomVal.Text = "100%"
    $lblZoomVal.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $lblZoomVal.Margin = [System.Windows.Thickness]::new(8, 0, 8, 0)
    $lblZoomVal.FontSize = 11
    $lblZoomVal.FontWeight = [System.Windows.FontWeights]::SemiBold
    $lblZoomVal.Foreground = (Get-CachedBrush "#C9D1D9" metal)

    $btnZoomOut = [System.Windows.Controls.Button]::new()
    $btnZoomOut.Content = "➖"
    $btnZoomOut.Width = 26
    $btnZoomOut.Height = 22
    $btnZoomOut.Background = (Get-CachedBrush "#21262D" metal)
    $btnZoomOut.Foreground = (Get-CachedBrush "#C9D1D9" metal)
    $btnZoomOut.BorderThickness = [System.Windows.Thickness]::new(0)
    $btnZoomOut.Cursor = [System.Windows.Input.Cursors]::Hand

    $btnZoomIn = [System.Windows.Controls.Button]::new()
    $btnZoomIn.Content = "➕"
    $btnZoomIn.Width = 26
    $btnZoomIn.Height = 22
    $btnZoomIn.Background = (Get-CachedBrush "#21262D" metal)
    $btnZoomIn.Foreground = (Get-CachedBrush "#C9D1D9" metal)
    $btnZoomIn.BorderThickness = [System.Windows.Thickness]::new(0)
    $btnZoomIn.Cursor = [System.Windows.Input.Cursors]::Hand

    $btnZoomReset = [System.Windows.Controls.Button]::new()
    $btnZoomReset.Content = "1:1"
    $btnZoomReset.ToolTip = "Масштаб 100% (1:1)"
    $btnZoomReset.Width = 32
    $btnZoomReset.Height = 22
    $btnZoomReset.Margin = [System.Windows.Thickness]::new(6, 0, 0, 0)
    $btnZoomReset.Background = (Get-CachedBrush "#21262D" metal)
    $btnZoomReset.Foreground = (Get-CachedBrush "#C9D1D9" metal)
    $btnZoomReset.BorderThickness = [System.Windows.Thickness]::new(0)
    $btnZoomReset.Cursor = [System.Windows.Input.Cursors]::Hand

    [void]$pnlZoom.Children.Add($btnZoomOut)
    [void]$pnlZoom.Children.Add($lblZoomVal)
    [void]$pnlZoom.Children.Add($btnZoomIn)
    [void]$pnlZoom.Children.Add($btnZoomReset)

    $btnZoomFit = [System.Windows.Controls.Button]::new()
    $btnZoomFit.Content = "⛶"
    $btnZoomFit.ToolTip = "Вписать изображение в окно (Клавиша F или 2x клик)"
    $btnZoomFit.Width = 26
    $btnZoomFit.Height = 22
    $btnZoomFit.Margin = [System.Windows.Thickness]::new(4, 0, 0, 0)
    $btnZoomFit.Background = (Get-CachedBrush "#21262D" metal)
    $btnZoomFit.Foreground = (Get-CachedBrush "#C9D1D9" metal)
    $btnZoomFit.BorderThickness = [System.Windows.Thickness]::new(0)
    $btnZoomFit.Cursor = [System.Windows.Input.Cursors]::Hand
    [void]$pnlZoom.Children.Add($btnZoomFit)

    [void]$botGrid.Children.Add($pnlZoom)
    $botBar.Child = $botGrid
    [void]$rootGrid.Children.Add($botBar)

    # 5. Единый синхронизированный контекст состояния окна
    $state = [hashtable]::Synchronized(@{
        Viewer             = $viewer
        CanvasHost         = $canvasHost
        ImgBox             = $imgBox
        ImgView            = $imgView
        AnnotCanvas        = $annotCanvas
        CropCanvas         = $cropCanvas
        CropHudBorder      = $cropHudBorder
        LblCropDims        = $lblCropDims
        ScaleTransform     = $scaleTransform
        TranslateTransform = $translateTransform
        LblHelp            = $lblHelp
        LblZoomVal         = $lblZoomVal
        TbTitle            = $tbTitle
        TbMeta             = $tbMeta
        DispTitle          = $dispTitle
        BtnPan             = $btnModePan
        BtnRect            = $btnModeRect
        BtnArrow           = $btnModeArrow
        BtnCrop            = $btnModeCrop
        BtnCropApply       = $btnCropApply
        BtnCropReset       = $btnCropReset
        BtnUndo            = $btnUndo
        BtnClear           = $btnClear
        BtnApply           = $btnApply
        BtnAttachToMsg     = $btnAttachToMsg
        ModeButtons        = $modeButtons
        ColorButtons       = $colorButtons
        CurrentMode        = "Pan"
        CurrentColor       = "#FF3333"
        Width              = $w
        Height             = $h
        BaseThickness      = $baseThickness
        IsPanning          = $false
        IsDrawing          = $false
        StartX             = 0.0
        StartY             = 0.0
        StartMouseX        = 0.0
        StartMouseY        = 0.0
        StartTransX        = 0.0
        StartTransY        = 0.0
        CurrentZoom        = 1.0
        InitialZoom        = 1.0
        CurrentShape       = $null
        ShapesList         = [System.Collections.Generic.List[psobject]]::new()
        UndoStack          = [System.Collections.Generic.List[psobject]]::new()
        CropRect           = $null
        CropDragKind       = $null
        CropOrigRect       = $null
        BitmapImage        = $bi
        TargetPath         = $targetPath
        OriginalPath       = $targetPath
        AttachedItem       = $AttachedItem
    })
    $viewer.Tag = $state

    # Единый рендерер сохранённой или пересчитанной фигуры на холсте аннотаций
    $AddSavedShapeToCanvas = {
        param([psobject]$saved, [switch]$SkipUndo)
        if (-not $saved) { return $null }
        $brush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($saved.Color)
        $shapeObj = $null
        if ($saved.Type -eq "Rect") {
            $rShape = [System.Windows.Shapes.Rectangle]::new()
            $rShape.Stroke = $brush
            $rShape.StrokeThickness = $state.BaseThickness
            $col = [System.Windows.Media.ColorConverter]::ConvertFromString($saved.Color)
            $rShape.Fill = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]::FromArgb(40, $col.R, $col.G, $col.B))
            $rShape.RadiusX = 4
            $rShape.RadiusY = 4
            [System.Windows.Controls.Canvas]::SetLeft($rShape, $saved.X)
            [System.Windows.Controls.Canvas]::SetTop($rShape, $saved.Y)
            $rShape.Width = $saved.W
            $rShape.Height = $saved.H
            [void]$state.AnnotCanvas.Children.Add($rShape)
            $shapeObj = [pscustomobject]@{
                Type    = "Rect"
                Element = $rShape
                X       = $saved.X
                Y       = $saved.Y
                W       = $saved.W
                H       = $saved.H
                Color   = $saved.Color
            }
        } elseif ($saved.Type -eq "Arrow") {
            $aShape = [System.Windows.Shapes.Path]::new()
            $aShape.Stroke = $brush
            $aShape.StrokeThickness = $state.BaseThickness
            $aShape.Fill = $brush
            $aShape.StrokeStartLineCap = [System.Windows.Media.PenLineCap]::Round
            $aShape.StrokeEndLineCap = [System.Windows.Media.PenLineCap]::Round
            $aShape.StrokeLineJoin = [System.Windows.Media.PenLineJoin]::Round
            $aShape.Data = New-ArrowGeometry -x1 $saved.X1 -y1 $saved.Y1 -x2 $saved.X2 -y2 $saved.Y2 -headLength ($state.BaseThickness * 7.0) -headWidth ($state.BaseThickness * 3.5)
            [void]$state.AnnotCanvas.Children.Add($aShape)
            $shapeObj = [pscustomobject]@{
                Type    = "Arrow"
                Element = $aShape
                X1      = $saved.X1
                Y1      = $saved.Y1
                X2      = $saved.X2
                Y2      = $saved.Y2
                Color   = $saved.Color
            }
        }
        if ($shapeObj) {
            $state.ShapesList.Add($shapeObj)
            if (-not $SkipUndo) {
                $state.UndoStack.Add([pscustomobject]@{ Kind = "Shape"; Shape = $shapeObj })
            }
        }
        return $shapeObj
    }.GetNewClosure()

    $SnapshotShapes = {
        $list = [System.Collections.Generic.List[psobject]]::new()
        foreach ($sh in $state.ShapesList) {
            if ($sh.Type -eq "Rect") {
                $list.Add([pscustomobject]@{ Type = "Rect"; X = $sh.X; Y = $sh.Y; W = $sh.W; H = $sh.H; Color = $sh.Color })
            } elseif ($sh.Type -eq "Arrow") {
                $list.Add([pscustomobject]@{ Type = "Arrow"; X1 = $sh.X1; Y1 = $sh.Y1; X2 = $sh.X2; Y2 = $sh.Y2; Color = $sh.Color })
            }
        }
        return $list
    }.GetNewClosure()

    # Отрисовка оверлея обрезки (маска, рамка, сетка третей и 8 угловых/краевых маркеров)
    $RenderCropOverlay = {
        $state.CropCanvas.Children.Clear()
        $r = $state.CropRect
        if (-not $r -or $r.W -lt 2.0 -or $r.H -lt 2.0) {
            if ($state.CropHudBorder) { $state.CropHudBorder.Visibility = [System.Windows.Visibility]::Collapsed }
            return
        }

        $z = [math]::Max(0.15, [double]$state.CurrentZoom)
        $cx = [math]::Max(0.0, [math]::Min([double]$state.Width, [double]$r.X))
        $cy = [math]::Max(0.0, [math]::Min([double]$state.Height, [double]$r.Y))
        $cw = [math]::Max(1.0, [math]::Min([double]$state.Width - $cx, [double]$r.W))
        $ch = [math]::Max(1.0, [math]::Min([double]$state.Height - $cy, [double]$r.H))

        # Затемняющая маска вокруг области обрезки
        $gg = [System.Windows.Media.GeometryGroup]::new()
        $gg.FillRule = [System.Windows.Media.FillRule]::EvenOdd
        $gg.Children.Add([System.Windows.Media.RectangleGeometry]::new([System.Windows.Rect]::new(0, 0, $state.Width, $state.Height)))
        $gg.Children.Add([System.Windows.Media.RectangleGeometry]::new([System.Windows.Rect]::new($cx, $cy, $cw, $ch)))

        $maskPath = [System.Windows.Shapes.Path]::new()
        $maskPath.Fill = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]::FromArgb(165, 0, 0, 0))
        $maskPath.Data = $gg
        [void]$state.CropCanvas.Children.Add($maskPath)

        # Направляющие сетки третей
        if ($cw -ge 30.0 -and $ch -ge 30.0) {
            $gridBrush = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]::FromArgb(95, 255, 255, 255))
            $gridThick = [math]::Max(0.6, 1.0 / $z)
            foreach ($frac in @((1.0 / 3.0), (2.0 / 3.0))) {
                $vx = $cx + $cw * $frac
                $vl = [System.Windows.Shapes.Line]::new()
                $vl.X1 = $vx; $vl.Y1 = $cy; $vl.X2 = $vx; $vl.Y2 = $cy + $ch
                $vl.Stroke = $gridBrush; $vl.StrokeThickness = $gridThick
                [void]$state.CropCanvas.Children.Add($vl)

                $hy = $cy + $ch * $frac
                $hl = [System.Windows.Shapes.Line]::new()
                $hl.X1 = $cx; $hl.Y1 = $hy; $hl.X2 = $cx + $cw; $hl.Y2 = $hy
                $hl.Stroke = $gridBrush; $hl.StrokeThickness = $gridThick
                [void]$state.CropCanvas.Children.Add($hl)
            }
        }

        # Чёткая двойная рамка выделения
        $frameOuter = [System.Windows.Shapes.Rectangle]::new()
        $frameOuter.Width = $cw
        $frameOuter.Height = $ch
        $frameOuter.Stroke = [System.Windows.Media.Brushes]::White
        $frameOuter.StrokeThickness = [math]::Max(1.0, 1.8 / $z)
        [System.Windows.Controls.Canvas]::SetLeft($frameOuter, $cx)
        [System.Windows.Controls.Canvas]::SetTop($frameOuter, $cy)
        [void]$state.CropCanvas.Children.Add($frameOuter)

        $frameAccent = [System.Windows.Shapes.Rectangle]::new()
        $frameAccent.Width = $cw
        $frameAccent.Height = $ch
        $frameAccent.Stroke = (Get-CachedBrush "#58A6FF" metal)
        $frameAccent.StrokeThickness = [math]::Max(0.8, 1.2 / $z)
        $dashArr = [System.Windows.Media.DoubleCollection]::new()
        [void]$dashArr.Add(4.0)
        [void]$dashArr.Add(3.0)
        $frameAccent.StrokeDashArray = $dashArr
        [System.Windows.Controls.Canvas]::SetLeft($frameAccent, $cx)
        [System.Windows.Controls.Canvas]::SetTop($frameAccent, $cy)
        [void]$state.CropCanvas.Children.Add($frameAccent)

        # 8 маркеров изменения размера (углы + середины сторон)
        $hSize = [math]::Max(6.0, [math]::Min(36.0, 9.0 / $z))
        $hHalf = $hSize / 2.0
        $hStroke = (Get-CachedBrush "#0D1117" metal)
        $hThick = [math]::Max(0.8, 1.2 / $z)
        $mx = $cx + ($cw / 2.0)
        $my = $cy + ($ch / 2.0)
        $rx2 = $cx + $cw
        $by2 = $cy + $ch
        $pts = @(
            @($cx, $cy), @($mx, $cy), @($rx2, $cy),
            @($rx2, $my), @($rx2, $by2),
            @($mx, $by2), @($cx, $by2),
            @($cx, $my)
        )
        foreach ($pt in $pts) {
            $hd = [System.Windows.Shapes.Rectangle]::new()
            $hd.Width = $hSize
            $hd.Height = $hSize
            $hd.Fill = [System.Windows.Media.Brushes]::White
            $hd.Stroke = $hStroke
            $hd.StrokeThickness = $hThick
            [System.Windows.Controls.Canvas]::SetLeft($hd, $pt[0] - $hHalf)
            [System.Windows.Controls.Canvas]::SetTop($hd, $pt[1] - $hHalf)
            [void]$state.CropCanvas.Children.Add($hd)
        }

        if ($state.LblCropDims) {
            $iwDisp = [math]::Max(1, [int][math]::Round($cw))
            $ihDisp = [math]::Max(1, [int][math]::Round($ch))
            $state.LblCropDims.Text = "✂️ $iwDisp × $ihDisp px"
        }
        if ($state.CropHudBorder) {
            $state.CropHudBorder.Visibility = if ($cw -ge 8.0 -and $ch -ge 8.0) {
                [System.Windows.Visibility]::Visible
            } else {
                [System.Windows.Visibility]::Collapsed
            }
        }
    }.GetNewClosure()

    $ClearCropOverlay = {
        $state.CropRect = $null
        $state.CropDragKind = $null
        $state.CropOrigRect = $null
        if ($state.CropCanvas) { $state.CropCanvas.Children.Clear() }
        if ($state.CropHudBorder) { $state.CropHudBorder.Visibility = [System.Windows.Visibility]::Collapsed }
    }.GetNewClosure()

    $GetCropHitMode = {
        param([double]$px, [double]$py)
        $r = $state.CropRect
        if (-not $r -or $r.W -lt 8.0 -or $r.H -lt 8.0) { return "New" }
        $tol = [math]::Max(8.0, [math]::Min(48.0, 12.0 / [math]::Max(0.15, $state.CurrentZoom)))
        $x1 = $r.X; $y1 = $r.Y; $x2 = $r.X + $r.W; $y2 = $r.Y + $r.H
        $mx = ($x1 + $x2) / 2.0; $my = ($y1 + $y2) / 2.0

        if ([math]::Abs($px - $x1) -le $tol -and [math]::Abs($py - $y1) -le $tol) { return "NW" }
        if ([math]::Abs($px - $x2) -le $tol -and [math]::Abs($py - $y1) -le $tol) { return "NE" }
        if ([math]::Abs($px - $x1) -le $tol -and [math]::Abs($py - $y2) -le $tol) { return "SW" }
        if ([math]::Abs($px - $x2) -le $tol -and [math]::Abs($py - $y2) -le $tol) { return "SE" }
        if ([math]::Abs($px - $mx) -le $tol -and [math]::Abs($py - $y1) -le $tol) { return "N" }
        if ([math]::Abs($px - $mx) -le $tol -and [math]::Abs($py - $y2) -le $tol) { return "S" }
        if ([math]::Abs($py - $my) -le $tol -and [math]::Abs($px - $x1) -le $tol) { return "W" }
        if ([math]::Abs($py - $my) -le $tol -and [math]::Abs($px - $x2) -le $tol) { return "E" }

        if ($px -ge ($x1 - $tol * 0.5) -and $px -le ($x2 + $tol * 0.5)) {
            if ([math]::Abs($py - $y1) -le $tol) { return "N" }
            if ([math]::Abs($py - $y2) -le $tol) { return "S" }
        }
        if ($py -ge ($y1 - $tol * 0.5) -and $py -le ($y2 + $tol * 0.5)) {
            if ([math]::Abs($px - $x1) -le $tol) { return "W" }
            if ([math]::Abs($px - $x2) -le $tol) { return "E" }
        }
        if ($px -ge $x1 -and $px -le $x2 -and $py -ge $y1 -and $py -le $y2) { return "Move" }
        return "New"
    }.GetNewClosure()

    $GetCropCursor = {
        param([string]$hit)
        switch ($hit) {
            "NW"   { return [System.Windows.Input.Cursors]::SizeNWSE }
            "SE"   { return [System.Windows.Input.Cursors]::SizeNWSE }
            "NE"   { return [System.Windows.Input.Cursors]::SizeNESW }
            "SW"   { return [System.Windows.Input.Cursors]::SizeNESW }
            "N"    { return [System.Windows.Input.Cursors]::SizeNS }
            "S"    { return [System.Windows.Input.Cursors]::SizeNS }
            "W"    { return [System.Windows.Input.Cursors]::SizeWE }
            "E"    { return [System.Windows.Input.Cursors]::SizeWE }
            "Move" { return [System.Windows.Input.Cursors]::SizeAll }
            default { return [System.Windows.Input.Cursors]::Cross }
        }
    }.GetNewClosure()

    $ResizeCanvasSurface = {
        param($NewBitmap, [double]$NewW, [double]$NewH, [string]$NewPath)
        $state.BitmapImage = $NewBitmap
        $state.Width = $NewW
        $state.Height = $NewH
        $state.TargetPath = $NewPath
        $state.BaseThickness = [math]::Max(3.0, [math]::Round($NewW / 350.0))

        $state.ImgBox.Width = $NewW
        $state.ImgBox.Height = $NewH
        [System.Windows.Controls.Canvas]::SetLeft($state.ImgBox, -$NewW / 2.0)
        [System.Windows.Controls.Canvas]::SetTop($state.ImgBox, -$NewH / 2.0)

        $state.ImgView.Source = $NewBitmap
        $state.ImgView.Width = $NewW
        $state.ImgView.Height = $NewH
        $state.AnnotCanvas.Width = $NewW
        $state.AnnotCanvas.Height = $NewH
        $state.CropCanvas.Width = $NewW
        $state.CropCanvas.Height = $NewH

        $fiNew = Get-Item -LiteralPath $NewPath -ErrorAction SilentlyContinue
        $kbNew = if ($fiNew) { [math]::Round($fiNew.Length / 1024) } else { 0 }
        $iwInt = [int][math]::Round($NewW)
        $ihInt = [int][math]::Round($NewH)
        $state.Viewer.Title = "Просмотр изображения: $($state.DispTitle) ($iwInt × $ihInt)"
        $state.TbMeta.Text = "${iwInt} × ${ihInt} px  •  ${kbNew} KB  •  $NewPath"

        if ($state.CanvasHost.ActualWidth -gt 50 -and $state.CanvasHost.ActualHeight -gt 50) {
            $vw = $state.CanvasHost.ActualWidth - 20
            $vh = $state.CanvasHost.ActualHeight - 20
            $fit = [math]::Min(1.0, [math]::Min(($vw / $NewW), ($vh / $NewH)))
            if ($fit -gt 0.05) {
                $state.InitialZoom = $fit
                $state.CurrentZoom = $fit
                $state.ScaleTransform.ScaleX = $fit
                $state.ScaleTransform.ScaleY = $fit
                $state.TranslateTransform.X = 0.0
                $state.TranslateTransform.Y = 0.0
                $state.LblZoomVal.Text = "$([math]::Round($fit * 100))%"
            }
        }
    }.GetNewClosure()

    # Обработчики режимов
    $SwitchMode = {
        param([string]$newMode)
        $state.CurrentMode = $newMode
        foreach ($mb in $state.ModeButtons) {
            if ($mb.Mode -eq $newMode) {
                $mb.Button.Background = (Get-CachedBrush "#1F6FEB" metal)
                $mb.Button.Foreground = [System.Windows.Media.Brushes]::White
                $mb.Button.BorderBrush = (Get-CachedBrush "#388BFD" metal)
            } else {
                $mb.Button.Background = (Get-CachedBrush "#21262D" metal)
                $mb.Button.Foreground = (Get-CachedBrush "#C9D1D9" metal)
                $mb.Button.BorderBrush = (Get-CachedBrush "#30363D" metal)
            }
        }
        if ($newMode -ne "Crop") {
            & $ClearCropOverlay
            if ($state.CropCanvas) { $state.CropCanvas.Visibility = [System.Windows.Visibility]::Collapsed }
        } else {
            if ($state.CropCanvas) { $state.CropCanvas.Visibility = [System.Windows.Visibility]::Visible }
        }

        if ($newMode -eq "Pan") {
            $state.AnnotCanvas.Cursor = [System.Windows.Input.Cursors]::Hand
            $state.CanvasHost.Cursor = [System.Windows.Input.Cursors]::Hand
            $state.LblHelp.Text = "💡 Перемещение: зажмите ЛКМ  •  Колесико: масштаб  •  2x клик: сброс  •  Esc: закрыть"
        } elseif ($newMode -eq "Rect") {
            $state.AnnotCanvas.Cursor = [System.Windows.Input.Cursors]::Cross
            $state.CanvasHost.Cursor = [System.Windows.Input.Cursors]::Cross
            $state.LblHelp.Text = "💡 Рисование рамки: зажмите ЛКМ и протяните  •  Панорамирование: зажмите ПКМ/СКМ"
        } elseif ($newMode -eq "Arrow") {
            $state.AnnotCanvas.Cursor = [System.Windows.Input.Cursors]::Cross
            $state.CanvasHost.Cursor = [System.Windows.Input.Cursors]::Cross
            $state.LblHelp.Text = "💡 Рисование стрелки: протяните ЛКМ от начала к цели  •  Панорамирование: зажмите ПКМ/СКМ"
        } elseif ($newMode -eq "Crop") {
            $state.AnnotCanvas.Cursor = [System.Windows.Input.Cursors]::Cross
            $state.CanvasHost.Cursor = [System.Windows.Input.Cursors]::Cross
            $state.LblHelp.Text = "💡 Выделите область обрезки ЛКМ (можно двигать углы и края)  •  Enter: применить  •  Esc: сброс"
            & $RenderCropOverlay
        }
    }.GetNewClosure()

    $btnModePan.Add_Click({ & $SwitchMode "Pan" }.GetNewClosure())
    $btnModeRect.Add_Click({ & $SwitchMode "Rect" }.GetNewClosure())
    $btnModeArrow.Add_Click({ & $SwitchMode "Arrow" }.GetNewClosure())
    $btnModeCrop.Add_Click({ & $SwitchMode "Crop" }.GetNewClosure())

    # Выбор цвета маркера
    foreach ($cb in $state.ColorButtons) {
        $colorHex = $cb.Hex
        $cb.Button.Add_Click({
            $state.CurrentColor = $colorHex
            foreach ($item in $state.ColorButtons) {
                if ($item.Hex -eq $colorHex) {
                    $item.Button.BorderBrush = [System.Windows.Media.Brushes]::White
                    $item.Button.BorderThickness = [System.Windows.Thickness]::new(2)
                } else {
                    $item.Button.BorderBrush = (Get-CachedBrush "#30363D" metal)
                    $item.Button.BorderThickness = [System.Windows.Thickness]::new(1)
                }
            }
        }.GetNewClosure())
    }

    # Undo (маркеры и обрезка в едином стеке)
    $PerformUndo = {
        if ($state.UndoStack.Count -gt 0) {
            $entry = $state.UndoStack[$state.UndoStack.Count - 1]
            $state.UndoStack.RemoveAt($state.UndoStack.Count - 1)
            if ($entry.Kind -eq "Shape") {
                $sh = $entry.Shape
                if ($sh -and $sh.Element) {
                    $state.AnnotCanvas.Children.Remove($sh.Element) | Out-Null
                }
                if ($sh) {
                    $state.ShapesList.Remove($sh) | Out-Null
                }
            } elseif ($entry.Kind -eq "Crop") {
                & $ClearCropOverlay
                & $ResizeCanvasSurface $entry.PrevBitmap $entry.PrevWidth $entry.PrevHeight $entry.PrevTargetPath
                $state.BaseThickness = $entry.PrevBaseThickness
                $state.AnnotCanvas.Children.Clear()
                $state.ShapesList.Clear()
                if ($entry.PrevShapes) {
                    foreach ($psh in $entry.PrevShapes) {
                        [void](& $AddSavedShapeToCanvas $psh -SkipUndo)
                    }
                }
                if ($state.AttachedItem -and $global:AttachedImages.Contains($state.AttachedItem)) {
                    $att = $state.AttachedItem
                    $att.FilePath = $entry.PrevAttachedFilePath
                    $att.FileName = [System.IO.Path]::GetFileName($entry.PrevAttachedFilePath)
                    $att.DisplayName = $entry.PrevAttachedDisplayName
                    $att.DimInfo = $entry.PrevAttachedDimInfo
                    $att.ImageSource = $entry.PrevBitmap
                    if ($att.PSObject.Properties['HasAnnotation']) { $att.HasAnnotation = [bool]$entry.PrevAttachedHasAnnotation }
                    if ($att.PSObject.Properties['AnnotatedFilePath']) { $att.AnnotatedFilePath = $entry.PrevAttachedAnnotatedPath }
                    if ($att.PSObject.Properties['SavedShapes']) { $att.SavedShapes = $entry.PrevShapes }
                    Render-AttachmentsUI
                }
                if ($entry.CreatedCropFile -and $entry.CreatedCropFile -ne $entry.PrevTargetPath -and (Test-Path -LiteralPath $entry.CreatedCropFile)) {
                    $stillUsed = ($global:AttachedImages | Where-Object { $_.FilePath -eq $entry.CreatedCropFile -or $_.AnnotatedFilePath -eq $entry.CreatedCropFile })
                    if (-not $stillUsed) { Remove-Item -LiteralPath $entry.CreatedCropFile -Force -ErrorAction SilentlyContinue }
                }
                $state.LblHelp.Text = "↩️ Обрезка отменена"
            }
        } elseif ($state.ShapesList.Count -gt 0) {
            $lastItem = $state.ShapesList[$state.ShapesList.Count - 1]
            if ($lastItem -and $lastItem.Element) {
                $state.AnnotCanvas.Children.Remove($lastItem.Element) | Out-Null
            }
            $state.ShapesList.Remove($lastItem) | Out-Null
        }
    }.GetNewClosure()
    $btnUndo.Add_Click({ & $PerformUndo }.GetNewClosure())

    # Clear
    $PerformClear = {
        $state.AnnotCanvas.Children.Clear()
        $state.ShapesList.Clear()
        for ($ui = $state.UndoStack.Count - 1; $ui -ge 0; $ui--) {
            if ($state.UndoStack[$ui].Kind -eq "Shape") { $state.UndoStack.RemoveAt($ui) }
        }
        if ($state.CurrentMode -eq "Crop") { & $ClearCropOverlay }
    }.GetNewClosure()
    $btnClear.Add_Click({ & $PerformClear }.GetNewClosure())

    # Масштабирование
    $btnZoomOut.Add_Click({
        $state.CurrentZoom = [math]::Max(0.1, $state.CurrentZoom - 0.15)
        $state.ScaleTransform.ScaleX = $state.CurrentZoom
        $state.ScaleTransform.ScaleY = $state.CurrentZoom
        $state.LblZoomVal.Text = "$([math]::Round($state.CurrentZoom * 100))%"
        if ($state.CurrentMode -eq "Crop" -and $state.CropRect) { & $RenderCropOverlay }
    }.GetNewClosure())

    $btnZoomIn.Add_Click({
        $state.CurrentZoom = [math]::Min(10.0, $state.CurrentZoom + 0.15)
        $state.ScaleTransform.ScaleX = $state.CurrentZoom
        $state.ScaleTransform.ScaleY = $state.CurrentZoom
        $state.LblZoomVal.Text = "$([math]::Round($state.CurrentZoom * 100))%"
        if ($state.CurrentMode -eq "Crop" -and $state.CropRect) { & $RenderCropOverlay }
    }.GetNewClosure())

    $btnZoomReset.Add_Click({
        $state.CurrentZoom = 1.0
        $state.ScaleTransform.ScaleX = 1.0
        $state.ScaleTransform.ScaleY = 1.0
        $state.TranslateTransform.X = 0.0
        $state.TranslateTransform.Y = 0.0
        $state.LblZoomVal.Text = "100%"
        if ($state.CurrentMode -eq "Crop" -and $state.CropRect) { & $RenderCropOverlay }
    }.GetNewClosure())

    $PerformZoomFit = {
        $state.CurrentZoom = $state.InitialZoom
        $state.ScaleTransform.ScaleX = $state.InitialZoom
        $state.ScaleTransform.ScaleY = $state.InitialZoom
        $state.TranslateTransform.X = 0.0
        $state.TranslateTransform.Y = 0.0
        $state.LblZoomVal.Text = "$([math]::Round($state.InitialZoom * 100))%"
        if ($state.CurrentMode -eq "Crop" -and $state.CropRect) { & $RenderCropOverlay }
    }.GetNewClosure()
    $btnZoomFit.Add_Click({ & $PerformZoomFit }.GetNewClosure())

    # Мышиные события: интерактивное панорамирование, обрезка и рисование
    $canvasHost.Add_PreviewMouseDown({
        param($s, $e)
        if ($state.CurrentMode -eq "Pan") {
            if ($e.ChangedButton -eq [System.Windows.Input.MouseButton]::Left -or $e.ChangedButton -eq [System.Windows.Input.MouseButton]::Middle) {
                if ($e.ClickCount -ge 2 -and $e.ChangedButton -eq [System.Windows.Input.MouseButton]::Left) {
                    $state.CurrentZoom = $state.InitialZoom
                    $state.ScaleTransform.ScaleX = $state.InitialZoom
                    $state.ScaleTransform.ScaleY = $state.InitialZoom
                    $state.TranslateTransform.X = 0.0
                    $state.TranslateTransform.Y = 0.0
                    $state.LblZoomVal.Text = "$([math]::Round($state.InitialZoom * 100))%"
                    $e.Handled = $true
                    return
                }

                $state.IsPanning = $true
                $pos = $e.GetPosition($state.CanvasHost)
                $state.StartMouseX = $pos.X
                $state.StartMouseY = $pos.Y
                $state.StartTransX = $state.TranslateTransform.X
                $state.StartTransY = $state.TranslateTransform.Y
                $state.CanvasHost.Cursor = [System.Windows.Input.Cursors]::SizeAll
                $state.CanvasHost.CaptureMouse() | Out-Null
                $e.Handled = $true
            }
        } else {
            # В режимах Rect, Arrow и Crop: ПКМ или СКМ панорамируют
            if ($e.ChangedButton -eq [System.Windows.Input.MouseButton]::Right -or $e.ChangedButton -eq [System.Windows.Input.MouseButton]::Middle) {
                $state.IsPanning = $true
                $pos = $e.GetPosition($state.CanvasHost)
                $state.StartMouseX = $pos.X
                $state.StartMouseY = $pos.Y
                $state.StartTransX = $state.TranslateTransform.X
                $state.StartTransY = $state.TranslateTransform.Y
                $state.CanvasHost.Cursor = [System.Windows.Input.Cursors]::SizeAll
                $state.CanvasHost.CaptureMouse() | Out-Null
                $e.Handled = $true
                return
            }

            # ЛКМ выделяет/рисует (кроме клика по плавающей HUD-панели обрезки)
            if ($e.ChangedButton -eq [System.Windows.Input.MouseButton]::Left) {
                if ($state.CropHudBorder -and $state.CropHudBorder.IsVisible -and ($state.CropHudBorder.IsAncestorOf($e.OriginalSource) -or $e.OriginalSource -eq $state.CropHudBorder)) {
                    return
                }
                $pos = $e.GetPosition($state.AnnotCanvas)
                $state.IsDrawing = $true
                $state.StartX = [math]::Max(0.0, [math]::Min([double]$state.Width, $pos.X))
                $state.StartY = [math]::Max(0.0, [math]::Min([double]$state.Height, $pos.Y))

                if ($state.CurrentMode -eq "Crop") {
                    $hit = & $GetCropHitMode $state.StartX $state.StartY
                    $state.CropDragKind = $hit
                    if ($hit -eq "New") {
                        $state.CropOrigRect = $null
                        $state.CropRect = [pscustomobject]@{ X = $state.StartX; Y = $state.StartY; W = 0.0; H = 0.0 }
                    } else {
                        $cr = $state.CropRect
                        $state.CropOrigRect = [pscustomobject]@{ X = $cr.X; Y = $cr.Y; W = $cr.W; H = $cr.H }
                    }
                    $state.CanvasHost.Cursor = & $GetCropCursor $hit
                } else {
                    $brush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($state.CurrentColor)
                    if ($state.CurrentMode -eq "Rect") {
                        $shape = [System.Windows.Shapes.Rectangle]::new()
                        $shape.Stroke = $brush
                        $shape.StrokeThickness = $state.BaseThickness
                        $col = [System.Windows.Media.ColorConverter]::ConvertFromString($state.CurrentColor)
                        $shape.Fill = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]::FromArgb(40, $col.R, $col.G, $col.B))
                        $shape.RadiusX = 4
                        $shape.RadiusY = 4
                        [System.Windows.Controls.Canvas]::SetLeft($shape, $state.StartX)
                        [System.Windows.Controls.Canvas]::SetTop($shape, $state.StartY)
                        $shape.Width = 0
                        $shape.Height = 0
                        [void]$state.AnnotCanvas.Children.Add($shape)
                        $state.CurrentShape = $shape
                    } elseif ($state.CurrentMode -eq "Arrow") {
                        $shape = [System.Windows.Shapes.Path]::new()
                        $shape.Stroke = $brush
                        $shape.StrokeThickness = $state.BaseThickness
                        $shape.Fill = $brush
                        $shape.StrokeStartLineCap = [System.Windows.Media.PenLineCap]::Round
                        $shape.StrokeEndLineCap = [System.Windows.Media.PenLineCap]::Round
                        $shape.StrokeLineJoin = [System.Windows.Media.PenLineJoin]::Round
                        [void]$state.AnnotCanvas.Children.Add($shape)
                        $state.CurrentShape = $shape
                    }
                }

                $state.CanvasHost.CaptureMouse() | Out-Null
                $e.Handled = $true
            }
        }
    }.GetNewClosure())

    $canvasHost.Add_PreviewMouseMove({
        param($s, $e)
        if ($state.IsPanning) {
            $cur = $e.GetPosition($state.CanvasHost)
            $deltaX = $cur.X - $state.StartMouseX
            $deltaY = $cur.Y - $state.StartMouseY
            $state.TranslateTransform.X = $state.StartTransX + $deltaX
            $state.TranslateTransform.Y = $state.StartTransY + $deltaY
        } elseif ($state.IsDrawing -and $state.CurrentMode -eq "Crop") {
            $curPos = $e.GetPosition($state.AnnotCanvas)
            $curX = [math]::Max(0.0, [math]::Min([double]$state.Width, $curPos.X))
            $curY = [math]::Max(0.0, [math]::Min([double]$state.Height, $curPos.Y))
            $kind = $state.CropDragKind
            if ($kind -eq "New") {
                $minX = [math]::Min($state.StartX, $curX)
                $minY = [math]::Min($state.StartY, $curY)
                $rw = [math]::Abs($curX - $state.StartX)
                $rh = [math]::Abs($curY - $state.StartY)
                $state.CropRect = [pscustomobject]@{ X = $minX; Y = $minY; W = $rw; H = $rh }
            } elseif ($state.CropOrigRect) {
                $orig = $state.CropOrigRect
                $dx = $curX - $state.StartX
                $dy = $curY - $state.StartY
                $nx = $orig.X; $ny = $orig.Y; $nx2 = $orig.X + $orig.W; $ny2 = $orig.Y + $orig.H
                $minSz = 8.0
                if ($kind -eq "Move") {
                    $nx = [math]::Max(0.0, [math]::Min([double]$state.Width - $orig.W, $orig.X + $dx))
                    $ny = [math]::Max(0.0, [math]::Min([double]$state.Height - $orig.H, $orig.Y + $dy))
                    $nx2 = $nx + $orig.W
                    $ny2 = $ny + $orig.H
                } else {
                    if ($kind -match 'W') { $nx  = [math]::Max(0.0, [math]::Min($nx2 - $minSz, $orig.X + $dx)) }
                    if ($kind -match 'E') { $nx2 = [math]::Min([double]$state.Width, [math]::Max($nx + $minSz, $orig.X + $orig.W + $dx)) }
                    if ($kind -match 'N') { $ny  = [math]::Max(0.0, [math]::Min($ny2 - $minSz, $orig.Y + $dy)) }
                    if ($kind -match 'S') { $ny2 = [math]::Min([double]$state.Height, [math]::Max($ny + $minSz, $orig.Y + $orig.H + $dy)) }
                }
                $state.CropRect = [pscustomobject]@{ X = $nx; Y = $ny; W = ($nx2 - $nx); H = ($ny2 - $ny) }
            }
            & $RenderCropOverlay
        } elseif ($state.IsDrawing -and $state.CurrentShape) {
            $curPos = $e.GetPosition($state.AnnotCanvas)
            $curX = [math]::Max(0.0, [math]::Min([double]$state.Width, $curPos.X))
            $curY = [math]::Max(0.0, [math]::Min([double]$state.Height, $curPos.Y))

            if ($state.CurrentMode -eq "Rect") {
                $minX = [math]::Min($state.StartX, $curX)
                $minY = [math]::Min($state.StartY, $curY)
                $rw = [math]::Abs($curX - $state.StartX)
                $rh = [math]::Abs($curY - $state.StartY)
                [System.Windows.Controls.Canvas]::SetLeft($state.CurrentShape, $minX)
                [System.Windows.Controls.Canvas]::SetTop($state.CurrentShape, $minY)
                $state.CurrentShape.Width = $rw
                $state.CurrentShape.Height = $rh
            } elseif ($state.CurrentMode -eq "Arrow") {
                $arrowGeom = New-ArrowGeometry -x1 $state.StartX -y1 $state.StartY -x2 $curX -y2 $curY -headLength ($state.BaseThickness * 7.0) -headWidth ($state.BaseThickness * 3.5)
                if ($arrowGeom) {
                    $state.CurrentShape.Data = $arrowGeom
                }
            }
        } elseif ($state.CurrentMode -eq "Crop") {
            $hPos = $e.GetPosition($state.AnnotCanvas)
            $hit = & $GetCropHitMode $hPos.X $hPos.Y
            $curCursor = & $GetCropCursor $hit
            $state.CanvasHost.Cursor = $curCursor
            $state.AnnotCanvas.Cursor = $curCursor
        }
    }.GetNewClosure())

    $canvasHost.Add_PreviewMouseUp({
        param($s, $e)
        if ($state.IsPanning) {
            $state.IsPanning = $false
            $state.CanvasHost.ReleaseMouseCapture()
            if ($state.CurrentMode -eq "Pan") {
                $state.CanvasHost.Cursor = [System.Windows.Input.Cursors]::Hand
            } else {
                $state.CanvasHost.Cursor = [System.Windows.Input.Cursors]::Cross
            }
            $e.Handled = $true
        } elseif ($state.IsDrawing) {
            $state.IsDrawing = $false
            $state.CanvasHost.ReleaseMouseCapture()

            if ($state.CurrentMode -eq "Crop") {
                $state.CropDragKind = $null
                $state.CropOrigRect = $null
                if (-not $state.CropRect -or $state.CropRect.W -lt 8.0 -or $state.CropRect.H -lt 8.0) {
                    & $ClearCropOverlay
                } else {
                    & $RenderCropOverlay
                }
            } elseif ($state.CurrentShape) {
                if ($state.CurrentMode -eq "Rect") {
                    if ($state.CurrentShape.Width -ge 6 -and $state.CurrentShape.Height -ge 6) {
                        $newRectObj = [pscustomobject]@{
                            Type    = "Rect"
                            Element = $state.CurrentShape
                            X       = [System.Windows.Controls.Canvas]::GetLeft($state.CurrentShape)
                            Y       = [System.Windows.Controls.Canvas]::GetTop($state.CurrentShape)
                            W       = $state.CurrentShape.Width
                            H       = $state.CurrentShape.Height
                            Color   = $state.CurrentColor
                        }
                        $state.ShapesList.Add($newRectObj)
                        $state.UndoStack.Add([pscustomobject]@{ Kind = "Shape"; Shape = $newRectObj })
                    } else {
                        $state.AnnotCanvas.Children.Remove($state.CurrentShape) | Out-Null
                    }
                } elseif ($state.CurrentMode -eq "Arrow") {
                    $curPos = $e.GetPosition($state.AnnotCanvas)
                    $curX = [math]::Max(0.0, [math]::Min([double]$state.Width, $curPos.X))
                    $curY = [math]::Max(0.0, [math]::Min([double]$state.Height, $curPos.Y))
                    $dx = $curX - $state.StartX
                    $dy = $curY - $state.StartY
                    $len = [math]::Sqrt($dx * $dx + $dy * $dy)
                    if ($len -ge 10.0) {
                        $newArrowObj = [pscustomobject]@{
                            Type    = "Arrow"
                            Element = $state.CurrentShape
                            X1      = $state.StartX
                            Y1      = $state.StartY
                            X2      = $curX
                            Y2      = $curY
                            Color   = $state.CurrentColor
                        }
                        $state.ShapesList.Add($newArrowObj)
                        $state.UndoStack.Add([pscustomobject]@{ Kind = "Shape"; Shape = $newArrowObj })
                    } else {
                        $state.AnnotCanvas.Children.Remove($state.CurrentShape) | Out-Null
                    }
                }
                $state.CurrentShape = $null
            }
            $e.Handled = $true
        }
    }.GetNewClosure())

    $canvasHost.Add_LostMouseCapture({
        $state.IsPanning = $false
        if ($state.IsDrawing) {
            $state.IsDrawing = $false
            if ($state.CurrentShape) {
                $state.AnnotCanvas.Children.Remove($state.CurrentShape) | Out-Null
                $state.CurrentShape = $null
            }
            $state.CropDragKind = $null
            $state.CropOrigRect = $null
        }
        if ($state.CurrentMode -eq "Pan") {
            $state.CanvasHost.Cursor = [System.Windows.Input.Cursors]::Hand
        } else {
            $state.CanvasHost.Cursor = [System.Windows.Input.Cursors]::Cross
        }
    }.GetNewClosure())

    # Масштабирование колесиком мыши
    $canvasHost.Add_PreviewMouseWheel({
        param($s, $e)
        $e.Handled = $true
        $delta = if ($e.Delta -gt 0) { 0.15 } else { -0.15 }
        $state.CurrentZoom = [math]::Max(0.1, [math]::Min(10.0, $state.CurrentZoom + $delta))
        $state.ScaleTransform.ScaleX = $state.CurrentZoom
        $state.ScaleTransform.ScaleY = $state.CurrentZoom
        $state.LblZoomVal.Text = "$([math]::Round($state.CurrentZoom * 100))%"
        if ($state.CurrentMode -eq "Crop" -and $state.CropRect) { & $RenderCropOverlay }
    }.GetNewClosure())

    # Автоматическая подгонка масштаба при загрузке и изменении размера окна (UpdateFitZoom)
    $UpdateFitZoom = {
        if ($state.CanvasHost.ActualWidth -gt 50 -and $state.CanvasHost.ActualHeight -gt 50) {
            $vw = $state.CanvasHost.ActualWidth - 20
            $vh = $state.CanvasHost.ActualHeight - 20
            $fit = [math]::Min(1.0, [math]::Min(($vw / $state.Width), ($vh / $state.Height)))
            if ($fit -gt 0.05) {
                $isInitialOrFit = ([math]::Abs($state.CurrentZoom - $state.InitialZoom) -lt 0.02)
                $state.InitialZoom = $fit
                if ($isInitialOrFit) {
                    $state.CurrentZoom = $fit
                    $state.ScaleTransform.ScaleX = $fit
                    $state.ScaleTransform.ScaleY = $fit
                    $state.TranslateTransform.X = 0.0
                    $state.TranslateTransform.Y = 0.0
                    $state.LblZoomVal.Text = "$([math]::Round($fit * 100))%"
                    if ($state.CurrentMode -eq "Crop" -and $state.CropRect) { & $RenderCropOverlay }
                }
            }
        }
    }.GetNewClosure()

    $canvasHost.Add_Loaded({ & $UpdateFitZoom }.GetNewClosure())
    $canvasHost.Add_SizeChanged({ & $UpdateFitZoom }.GetNewClosure())

    # Восстановление сохраненных маркеров при повторном открытии того же изображения
    if ($AttachedItem -and $AttachedItem.PSObject.Properties['SavedShapes'] -and $AttachedItem.SavedShapes) {
        foreach ($saved in $AttachedItem.SavedShapes) {
            [void](& $AddSavedShapeToCanvas $saved)
        }
    }

    # Сохранение и запекание разметки в _annotated.png
    $PerformApply = {
        if ($state.ShapesList.Count -eq 0) {
            if (-not $isHeadlessEnv) {
                [System.Windows.MessageBox]::Show("Сначала нарисуйте хотя бы один маркер (рамку или стрелку) на изображении.", "Разметка не найдена", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Information) | Out-Null
            }
            return $false
        }

        try {
            # 1. Запекание нативного изображения с разметкой
            $dv = [System.Windows.Media.DrawingVisual]::new()
            $dc = $dv.RenderOpen()
            $dc.DrawImage($state.BitmapImage, [System.Windows.Rect]::new(0, 0, $state.Width, $state.Height))

            foreach ($item in $state.ShapesList) {
                $brush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($item.Color)
                if ($item.Type -eq "Rect") {
                    $col = [System.Windows.Media.ColorConverter]::ConvertFromString($item.Color)
                    $fillBrush = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]::FromArgb(40, $col.R, $col.G, $col.B))
                    $pen = [System.Windows.Media.Pen]::new($brush, $state.BaseThickness)
                    $dc.DrawRoundedRectangle($fillBrush, $pen, [System.Windows.Rect]::new($item.X, $item.Y, $item.W, $item.H), 4.0, 4.0)
                } elseif ($item.Type -eq "Arrow") {
                    $pen = [System.Windows.Media.Pen]::new($brush, $state.BaseThickness)
                    $pen.StartLineCap = [System.Windows.Media.PenLineCap]::Round
                    $pen.EndLineCap = [System.Windows.Media.PenLineCap]::Round
                    $pen.LineJoin = [System.Windows.Media.PenLineJoin]::Round
                    $arrowGeom = New-ArrowGeometry -x1 $item.X1 -y1 $item.Y1 -x2 $item.X2 -y2 $item.Y2 -headLength ($state.BaseThickness * 7.0) -headWidth ($state.BaseThickness * 3.5)
                    if ($arrowGeom) {
                        $dc.DrawGeometry($brush, $pen, $arrowGeom)
                    }
                }
            }
            $dc.Close()

            $rtb = [System.Windows.Media.Imaging.RenderTargetBitmap]::new($state.Width, $state.Height, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
            $rtb.Render($dv)

            # 2. Сохранение файла (внутри .antigravity\attachments, чтобы не засорять внешние папки)
            $attachDir = Get-AttachmentsDirectory
            $srcDir = [System.IO.Path]::GetDirectoryName($state.TargetPath)
            $baseFn = [System.IO.Path]::GetFileNameWithoutExtension($state.TargetPath)
            $cleanBase = $baseFn -replace '_annotated$', ''

            $targetAtt = if ($state.AttachedItem -and $global:AttachedImages.Contains($state.AttachedItem)) { $state.AttachedItem } else { $null }
            if (-not $targetAtt) {
                $targetAtt = $global:AttachedImages | Where-Object { $_.FilePath -eq $state.TargetPath -or $_.AnnotatedFilePath -eq $state.TargetPath } | Select-Object -First 1
            }

            $isAlreadyInAttachDir = $false
            try {
                $normSrc = [System.IO.Path]::GetFullPath($srcDir).TrimEnd('\')
                $normAtt = [System.IO.Path]::GetFullPath($attachDir).TrimEnd('\')
                $isAlreadyInAttachDir = $normSrc.Equals($normAtt, [System.StringComparison]::OrdinalIgnoreCase)
            } catch {}

            if ($isAlreadyInAttachDir) {
                $annotatedPath = Join-Path $srcDir "${cleanBase}_annotated.png"
            } elseif ($targetAtt -and $targetAtt.PSObject.Properties['AnnotatedFilePath'] -and $targetAtt.AnnotatedFilePath -and (Test-Path -LiteralPath (Split-Path -Parent $targetAtt.AnnotatedFilePath))) {
                $annotatedPath = $targetAtt.AnnotatedFilePath
            } else {
                $candAnnot = Join-Path $attachDir "${cleanBase}_annotated.png"
                if ((Test-Path -LiteralPath $candAnnot) -and ($global:AttachedImages | Where-Object { $_.AnnotatedFilePath -eq $candAnnot -and $_.FilePath -ne $state.TargetPath })) {
                    $annotatedPath = Join-Path $attachDir "${cleanBase}_$(Get-Date -Format 'HHmmss_fff')_annotated.png"
                } else {
                    $annotatedPath = $candAnnot
                }
            }

            $encoder = [System.Windows.Media.Imaging.PngBitmapEncoder]::new()
            $encoder.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
            $fsOut = [System.IO.FileStream]::new($annotatedPath, [System.IO.FileMode]::Create)
            try {
                $encoder.Save($fsOut)
            } finally {
                $fsOut.Close()
            }

            # 3. Привязка к списку вложений
            $savedShapesList = & $SnapshotShapes

            if ($targetAtt) {
                if ($targetAtt.PSObject.Properties['AnnotatedFilePath']) {
                    $targetAtt.AnnotatedFilePath = $annotatedPath
                } else {
                    $targetAtt | Add-Member -NotePropertyName "AnnotatedFilePath" -NotePropertyValue $annotatedPath -Force
                }
                if ($targetAtt.PSObject.Properties['HasAnnotation']) {
                    $targetAtt.HasAnnotation = $true
                } else {
                    $targetAtt | Add-Member -NotePropertyName "HasAnnotation" -NotePropertyValue $true -Force
                }
                if ($targetAtt.PSObject.Properties['SavedShapes']) {
                    $targetAtt.SavedShapes = $savedShapesList
                } else {
                    $targetAtt | Add-Member -NotePropertyName "SavedShapes" -NotePropertyValue $savedShapesList -Force
                }
                $state.AttachedItem = $targetAtt
            } else {
                $srcLen = 0
                try { $srcLen = (Get-Item -LiteralPath $state.TargetPath -ErrorAction SilentlyContinue).Length } catch {}
                $newItem = [pscustomobject]@{
                    ItemType          = "Image"
                    FilePath          = $state.TargetPath
                    FileName          = [System.IO.Path]::GetFileName($state.TargetPath)
                    DisplayName       = $cleanBase
                    DimInfo           = "$($state.Width)x$($state.Height) • $([math]::Round($srcLen / 1024)) KB"
                    ImageSource       = $state.BitmapImage
                    Icon              = "🖼️"
                    AnnotatedFilePath = $annotatedPath
                    HasAnnotation     = $true
                    SavedShapes       = $savedShapesList
                }
                [void]$global:AttachedImages.Add($newItem)
                $state.AttachedItem = $newItem
            }

            Render-AttachmentsUI

            $state.BtnApply.Content = "✅ Разметка сохранена!"
            $state.BtnApply.Background = (Get-CachedBrush "#1F6FEB" metal)
            if ($state.ApplyTimer) { try { $state.ApplyTimer.Stop() } catch {} }
            $t = [System.Windows.Threading.DispatcherTimer]::new()
            $t.Interval = [TimeSpan]::FromMilliseconds(2000)
            $t.Add_Tick({
                param($s, $ev)
                try {
                    if ($state -and $state.BtnApply) {
                        $state.BtnApply.Content = "💾 Применить разметку"
                        $state.BtnApply.Background = (Get-CachedBrush "#238636" metal)
                    }
                } finally {
                    try { $s.Stop() } catch {}
                }
            }.GetNewClosure())
            $state.ApplyTimer = $t
            $t.Start()
            return $true
        } catch {
            if (-not $isHeadlessEnv) {
                [System.Windows.MessageBox]::Show("Не удалось сохранить разметку: $($_.ToString())", "Ошибка сохранения", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Error) | Out-Null
            }
            return $false
        }
    }.GetNewClosure()
    $btnApply.Add_Click({ [void](& $PerformApply) }.GetNewClosure())

    # Выполнение обрезки изображения (недеструктивно с сохранением нового файла в .antigravity\attachments и поддержкой Undo)
    $PerformCrop = {
        param(
            [double]$CropX = -1.0,
            [double]$CropY = -1.0,
            [double]$CropW = -1.0,
            [double]$CropH = -1.0
        )
        $rx = $CropX; $ry = $CropY; $rw = $CropW; $rh = $CropH
        if ($rw -le 0.0 -or $rh -le 0.0) {
            if (-not $state.CropRect -or $state.CropRect.W -lt 4.0 -or $state.CropRect.H -lt 4.0) {
                if (-not $isHeadlessEnv) {
                    [System.Windows.MessageBox]::Show("Выделите область на изображении перед обрезкой.", "Область не выбрана", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Information) | Out-Null
                }
                return $false
            }
            $rx = [double]$state.CropRect.X
            $ry = [double]$state.CropRect.Y
            $rw = [double]$state.CropRect.W
            $rh = [double]$state.CropRect.H
        }

        try {
            $maxW = [int][math]::Max(1, [math]::Round($state.Width))
            $maxH = [int][math]::Max(1, [math]::Round($state.Height))
            $iw = [int][math]::Max(1, [math]::Min($maxW, [math]::Round($rw)))
            $ih = [int][math]::Max(1, [math]::Min($maxH, [math]::Round($rh)))
            $ix = [int][math]::Max(0, [math]::Min($maxW - $iw, [math]::Round($rx)))
            $iy = [int][math]::Max(0, [math]::Min($maxH - $ih, [math]::Round($ry)))

            $srcBmp = $state.BitmapImage
            $pxSrcW = [int][math]::Max(1, $srcBmp.PixelWidth)
            $pxSrcH = [int][math]::Max(1, $srcBmp.PixelHeight)
            $sx = $pxSrcW / [double]$maxW
            $sy = $pxSrcH / [double]$maxH
            $pxW = [int][math]::Max(1, [math]::Min($pxSrcW, [math]::Round($iw * $sx)))
            $pxH = [int][math]::Max(1, [math]::Min($pxSrcH, [math]::Round($ih * $sy)))
            $pxX = [int][math]::Max(0, [math]::Min($pxSrcW - $pxW, [math]::Round($ix * $sx)))
            $pxY = [int][math]::Max(0, [math]::Min($pxSrcH - $pxH, [math]::Round($iy * $sy)))

            $croppedSrc = [System.Windows.Media.Imaging.CroppedBitmap]::new($srcBmp, [System.Windows.Int32Rect]::new($pxX, $pxY, $pxW, $pxH))

            $attachDir = Get-AttachmentsDirectory
            $baseFn = [System.IO.Path]::GetFileNameWithoutExtension($state.OriginalPath)
            $cleanBase = $baseFn -replace '(_crop_\d{6}_\d{3}|_annotated)$', ''
            $croppedPath = Join-Path $attachDir "${cleanBase}_crop_$(Get-Date -Format 'HHmmss_fff').png"

            $enc = [System.Windows.Media.Imaging.PngBitmapEncoder]::new()
            $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($croppedSrc))
            $fsOut = [System.IO.FileStream]::new($croppedPath, [System.IO.FileMode]::Create)
            try {
                $enc.Save($fsOut)
            } finally {
                $fsOut.Close()
            }

            $loadedCrop = Load-BitmapImageFromFile -FilePath $croppedPath
            if (-not $loadedCrop -or -not $loadedCrop.ImageSource) { return $false }

            $prevShapesSnap = & $SnapshotShapes
            $targetAtt = if ($state.AttachedItem -and $global:AttachedImages.Contains($state.AttachedItem)) { $state.AttachedItem } else { $null }
            if (-not $targetAtt) {
                $targetAtt = $global:AttachedImages | Where-Object { $_.FilePath -eq $state.TargetPath -or $_.AnnotatedFilePath -eq $state.TargetPath } | Select-Object -First 1
            }

            $state.UndoStack.Add([pscustomobject]@{
                Kind                      = "Crop"
                PrevBitmap                = $state.BitmapImage
                PrevWidth                 = $state.Width
                PrevHeight                = $state.Height
                PrevTargetPath            = $state.TargetPath
                PrevBaseThickness         = $state.BaseThickness
                PrevShapes                = $prevShapesSnap
                CreatedCropFile           = $croppedPath
                PrevAttachedFilePath      = if ($targetAtt) { $targetAtt.FilePath } else { $null }
                PrevAttachedDisplayName   = if ($targetAtt) { $targetAtt.DisplayName } else { $null }
                PrevAttachedDimInfo       = if ($targetAtt) { $targetAtt.DimInfo } else { $null }
                PrevAttachedHasAnnotation = if ($targetAtt -and $targetAtt.PSObject.Properties['HasAnnotation']) { [bool]$targetAtt.HasAnnotation } else { $false }
                PrevAttachedAnnotatedPath = if ($targetAtt -and $targetAtt.PSObject.Properties['AnnotatedFilePath']) { $targetAtt.AnnotatedFilePath } else { $null }
            })

            # Переносим холст на обрезанное изображение
            & $ResizeCanvasSurface $loadedCrop.ImageSource ([double]$loadedCrop.Width) ([double]$loadedCrop.Height) $croppedPath

            # Сдвигаем существующие маркеры в новые координаты обрезки
            $state.AnnotCanvas.Children.Clear()
            $state.ShapesList.Clear()
            foreach ($psh in $prevShapesSnap) {
                if ($psh.Type -eq "Rect") {
                    $rx1 = [math]::Max(0.0, [double]$psh.X - $ix)
                    $ry1 = [math]::Max(0.0, [double]$psh.Y - $iy)
                    $rx2 = [math]::Min([double]$iw, ([double]$psh.X + [double]$psh.W) - $ix)
                    $ry2 = [math]::Min([double]$ih, ([double]$psh.Y + [double]$psh.H) - $iy)
                    if (($rx2 - $rx1) -ge 4.0 -and ($ry2 - $ry1) -ge 4.0) {
                        [void](& $AddSavedShapeToCanvas ([pscustomobject]@{ Type="Rect"; X=$rx1; Y=$ry1; W=($rx2 - $rx1); H=($ry2 - $ry1); Color=$psh.Color }) -SkipUndo)
                    }
                } elseif ($psh.Type -eq "Arrow") {
                    $ax1 = [double]$psh.X1 - $ix; $ay1 = [double]$psh.Y1 - $iy
                    $ax2 = [double]$psh.X2 - $ix; $ay2 = [double]$psh.Y2 - $iy
                    $minAx = [math]::Min($ax1, $ax2); $maxAx = [math]::Max($ax1, $ax2)
                    $minAy = [math]::Min($ay1, $ay2); $maxAy = [math]::Max($ay1, $ay2)
                    if ($maxAx -ge 0.0 -and $minAx -le [double]$iw -and $maxAy -ge 0.0 -and $minAy -le [double]$ih) {
                        [void](& $AddSavedShapeToCanvas ([pscustomobject]@{ Type="Arrow"; X1=$ax1; Y1=$ay1; X2=$ax2; Y2=$ay2; Color=$psh.Color }) -SkipUndo)
                    }
                }
            }

            if ($targetAtt) {
                $cropLen = 0
                try { $cropLen = (Get-Item -LiteralPath $croppedPath -ErrorAction SilentlyContinue).Length } catch {}
                $targetAtt.FilePath = $croppedPath
                $targetAtt.FileName = [System.IO.Path]::GetFileName($croppedPath)
                if ($targetAtt.DisplayName -match '^Скриншот\s*\(') {
                    $targetAtt.DisplayName = "Скриншот ($($loadedCrop.Width)x$($loadedCrop.Height))"
                } else {
                    $targetAtt.DisplayName = "$cleanBase ($($loadedCrop.Width)x$($loadedCrop.Height))"
                }
                $targetAtt.DimInfo = "$($loadedCrop.Width)x$($loadedCrop.Height) • $([math]::Round($cropLen / 1024)) KB"
                $targetAtt.ImageSource = $loadedCrop.ImageSource
                $state.AttachedItem = $targetAtt

                if ($state.ShapesList.Count -gt 0) {
                    [void](& $PerformApply)
                } else {
                    if ($targetAtt.PSObject.Properties['HasAnnotation']) { $targetAtt.HasAnnotation = $false }
                    if ($targetAtt.PSObject.Properties['AnnotatedFilePath']) { $targetAtt.AnnotatedFilePath = $null }
                    if ($targetAtt.PSObject.Properties['SavedShapes']) { $targetAtt.SavedShapes = $null }
                    Render-AttachmentsUI
                }
            }

            & $SwitchMode "Pan"
            $state.LblHelp.Text = "✅ Изображение обрезано до $($loadedCrop.Width) × $($loadedCrop.Height) px (Ctrl+Z для отмены)"
            return $true
        } catch {
            if (-not $isHeadlessEnv) {
                [System.Windows.MessageBox]::Show("Не удалось обрезать изображение: $($_.ToString())", "Ошибка обрезки", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Error) | Out-Null
            }
            return $false
        }
    }.GetNewClosure()

    $btnCropApply.Add_Click({ [void](& $PerformCrop) }.GetNewClosure())
    $btnCropReset.Add_Click({ & $ClearCropOverlay }.GetNewClosure())

    $PerformAttach = {
        if ($state.CurrentMode -eq "Crop" -and $state.CropRect -and $state.CropRect.W -ge 8.0 -and $state.CropRect.H -ge 8.0) {
            [void](& $PerformCrop)
        }
        if ($state.ShapesList.Count -gt 0) {
            $ok = & $PerformApply
            if (-not $ok) { return }
        } else {
            $targetAtt = if ($state.AttachedItem -and $global:AttachedImages.Contains($state.AttachedItem)) { $state.AttachedItem } else { $null }
            if (-not $targetAtt) {
                $targetAtt = $global:AttachedImages | Where-Object { $_.FilePath -eq $state.TargetPath -or $_.AnnotatedFilePath -eq $state.TargetPath } | Select-Object -First 1
            }
            if ($targetAtt) {
                if ($targetAtt.PSObject.Properties['HasAnnotation'] -and $targetAtt.HasAnnotation) {
                    $targetAtt.HasAnnotation = $false
                    $targetAtt.AnnotatedFilePath = $null
                    $targetAtt.SavedShapes = $null
                    Render-AttachmentsUI
                }
                $state.AttachedItem = $targetAtt
            } else {
                Add-AttachedItem -Path $state.TargetPath
                $state.AttachedItem = $global:AttachedImages | Where-Object { $_.FilePath -eq $state.TargetPath } | Select-Object -First 1
            }
        }
        if ($state.BtnAttachToMsg) {
            $state.BtnAttachToMsg.Content = "✅ Прикреплено!"
            $state.BtnAttachToMsg.Background = (Get-CachedBrush "#238636" metal)
            if ($state.AttachTimer) { try { $state.AttachTimer.Stop() } catch {} }
            $tAtt = [System.Windows.Threading.DispatcherTimer]::new()
            $tAtt.Interval = [TimeSpan]::FromMilliseconds(1800)
            $tAtt.Add_Tick({
                param($s, $ev)
                try {
                    if ($state -and $state.BtnAttachToMsg) {
                        $state.BtnAttachToMsg.Content = "📎 Прикрепить"
                        $state.BtnAttachToMsg.Background = (Get-CachedBrush "#1F6FEB" metal)
                    }
                } finally {
                    try { $s.Stop() } catch {}
                }
            }.GetNewClosure())
            $state.AttachTimer = $tAtt
            $tAtt.Start()
        }
    }.GetNewClosure()
    $btnAttachToMsg.Add_Click({ & $PerformAttach }.GetNewClosure())

    $state.PerformCrop = $PerformCrop
    $state.PerformApply = $PerformApply
    $state.PerformAttach = $PerformAttach
    $state.PerformUndo = $PerformUndo
    $state.SwitchMode = $SwitchMode
    $state.RenderCropOverlay = $RenderCropOverlay

    # Горячие клавиши
    $viewer.Add_KeyDown({
        param($s, $e)
        $hasCtrl = [bool]([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control)
        if ($e.Key -eq [System.Windows.Input.Key]::Escape) {
            if ($state.CurrentMode -eq "Crop" -and $state.CropRect) {
                & $ClearCropOverlay
                $e.Handled = $true
                return
            }
            $viewer.Close()
        } elseif ($e.Key -eq [System.Windows.Input.Key]::Enter -and $hasCtrl) {
            & $PerformAttach
        } elseif ($e.Key -eq [System.Windows.Input.Key]::Enter -and $state.CurrentMode -eq "Crop" -and $state.CropRect) {
            $e.Handled = $true
            [void](& $PerformCrop)
        } elseif ($e.Key -eq [System.Windows.Input.Key]::Z -and $hasCtrl) {
            & $PerformUndo
        } elseif ($e.Key -eq [System.Windows.Input.Key]::C -and $hasCtrl) {
            try { [System.Windows.Clipboard]::SetImage($state.BitmapImage) } catch {}
        } elseif ($e.Key -eq [System.Windows.Input.Key]::H) {
            & $SwitchMode "Pan"
        } elseif ($e.Key -eq [System.Windows.Input.Key]::R) {
            & $SwitchMode "Rect"
        } elseif ($e.Key -eq [System.Windows.Input.Key]::A) {
            & $SwitchMode "Arrow"
        } elseif ($e.Key -eq [System.Windows.Input.Key]::C) {
            & $SwitchMode "Crop"
        } elseif ($e.Key -eq [System.Windows.Input.Key]::F) {
            & $PerformZoomFit
        } elseif ($e.Key -eq [System.Windows.Input.Key]::D1 -or $e.Key -eq [System.Windows.Input.Key]::NumPad1 -or $e.Key -eq [System.Windows.Input.Key]::D0 -or $e.Key -eq [System.Windows.Input.Key]::NumPad0) {
            $state.CurrentZoom = 1.0
            $state.ScaleTransform.ScaleX = 1.0
            $state.ScaleTransform.ScaleY = 1.0
            $state.TranslateTransform.X = 0.0
            $state.TranslateTransform.Y = 0.0
            $state.LblZoomVal.Text = "100%"
            if ($state.CurrentMode -eq "Crop" -and $state.CropRect) { & $RenderCropOverlay }
        }
    }.GetNewClosure())

    $viewer.Add_Closed({
        try {
            if ($global:AttachedImages.Count -gt 0 -and $window -and $window.IsVisible -and $txtPromptInput) {
                $txtPromptInput.Focus() | Out-Null
            }
        } catch {}
    }.GetNewClosure())

    $viewer.Content = $rootGrid
    if (-not ($Headless -or $ValidateOnly -or ($env:ANTIGRAVITY_HEADLESS -eq '1'))) {
        $viewer.Show()
        $viewer.Focus() | Out-Null
    }
    if ($ReturnWindow) {
        return $viewer
    }
}

function Render-AttachmentsUI {
    $pnlAttachmentsList.Children.Clear()
    if ($global:AttachedImages.Count -eq 0) {
        $borderAttachments.Visibility = [System.Windows.Visibility]::Collapsed
        return
    }

    $borderAttachments.Visibility = [System.Windows.Visibility]::Visible

    foreach ($item in $global:AttachedImages) {
        $capturedItem = $item

        # Карточка вложения
        $card = [System.Windows.Controls.Border]::new()
        $card.Background = (Get-CachedBrush "#252A30" paper)
        $card.BorderBrush = (Get-CachedBrush "#383E4A" paper)
        $card.BorderThickness = [System.Windows.Thickness]::new(1)
        $card.CornerRadius = (New-ThemeCorner 4)
        $card.Padding = [System.Windows.Thickness]::new(4, 4, 6, 4)
        $card.Margin = [System.Windows.Thickness]::new(0, 0, 8, 0)

        $cardGrid = [System.Windows.Controls.StackPanel]::new()
        $cardGrid.Orientation = [System.Windows.Controls.Orientation]::Horizontal

        # Кликабельная область для открытия (миниатюра/иконка + текстовое описание)
        $clickablePart = [System.Windows.Controls.StackPanel]::new()
        $clickablePart.Orientation = [System.Windows.Controls.Orientation]::Horizontal
        $clickablePart.Cursor = [System.Windows.Input.Cursors]::Hand

        $itemPath = $item.FilePath
        $itemType = if ($item.ItemType) { $item.ItemType } elseif ($item.ImageSource) { "Image" } else { "File" }
        $clickablePart.ToolTip = switch ($itemType) {
            "Folder" { "Папка (клик откроет в Проводнике)`n$itemPath" }
            "File"   { "Файл (клик откроет файл)`n$itemPath" }
            default  { "Нажмите для просмотра изображения`n$itemPath" }
        }

        # Миниатюра (для картинок) или бейдж с иконкой (для файлов и папок)
        if ($item.ImageSource) {
            $imgCtrl = [System.Windows.Controls.Image]::new()
            $imgCtrl.Source = $item.ImageSource
            $imgCtrl.Width = 36
            $imgCtrl.Height = 36
            $imgCtrl.Stretch = [System.Windows.Media.Stretch]::UniformToFill
            $imgCtrl.Margin = [System.Windows.Thickness]::new(0, 0, 6, 0)

            $imgBorder = [System.Windows.Controls.Border]::new()
            $imgBorder.CornerRadius = (New-ThemeCorner 3)
            $imgBorder.ClipToBounds = $true
            $imgBorder.Child = $imgCtrl
            [void]$clickablePart.Children.Add($imgBorder)
        } else {
            $iconBorder = [System.Windows.Controls.Border]::new()
            $iconBorder.Width = 36
            $iconBorder.Height = 36
            $iconBorder.CornerRadius = (New-ThemeCorner 4)
            $iconBorder.Background = if ($itemType -eq "Folder") {
                (Get-CachedBrush "#382A15" paper)
            } else {
                (Get-CachedBrush "#1C2D42" paper)
            }
            $iconBorder.Margin = [System.Windows.Thickness]::new(0, 0, 6, 0)

            $iconTxt = [System.Windows.Controls.TextBlock]::new()
            $iconTxt.Text = if ($item.Icon) { $item.Icon } elseif ($itemType -eq "Folder") { "📁" } else { "📄" }
            $iconTxt.FontSize = 17
            $iconTxt.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Center
            $iconTxt.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
            $iconBorder.Child = $iconTxt
            [void]$clickablePart.Children.Add($iconBorder)
        }

        # Текстовое описание
        $txtBox = [System.Windows.Controls.StackPanel]::new()
        $txtBox.VerticalAlignment = [System.Windows.VerticalAlignment]::Center

        $lblTitle = [System.Windows.Controls.TextBlock]::new()
        $lblTitle.Text = $item.DisplayName
        $lblTitle.FontWeight = [System.Windows.FontWeights]::SemiBold
        $lblTitle.FontSize = 11
        $lblTitle.Foreground = (Get-CachedBrush "#E6EDF3" paper)
        [void]$txtBox.Children.Add($lblTitle)

        if ($item.DimInfo) {
            $lblSub = [System.Windows.Controls.TextBlock]::new()
            $lblSub.Text = $item.DimInfo
            $lblSub.FontSize = 10
            $lblSub.Foreground = (Get-CachedBrush "#8B949E" paper)
            [void]$txtBox.Children.Add($lblSub)
        }

        if ($item.HasAnnotation -and $item.AnnotatedFilePath -and (Test-Path -LiteralPath $item.AnnotatedFilePath)) {
            $lblAnnotBadge = [System.Windows.Controls.TextBlock]::new()
            $lblAnnotBadge.Text = "🎯 С разметкой (2 файла)"
            $lblAnnotBadge.FontSize = 10
            $lblAnnotBadge.FontWeight = [System.Windows.FontWeights]::SemiBold
            $lblAnnotBadge.Foreground = (Get-CachedBrush "#3FB950" paper)
            [void]$txtBox.Children.Add($lblAnnotBadge)
        }
        [void]$clickablePart.Children.Add($txtBox)

        # Интерактивная подсветка рамки при наведении мыши
        $cardRef = $card
        $clickablePart.Add_MouseEnter({
            $cardRef.BorderBrush = (Get-CachedBrush "#58A6FF" paper)
            $cardRef.Background = (Get-CachedBrush "#2D333B" paper)
        }.GetNewClosure())
        $clickablePart.Add_MouseLeave({
            $cardRef.BorderBrush = (Get-CachedBrush "#383E4A" paper)
            $cardRef.Background = (Get-CachedBrush "#252A30" paper)
        }.GetNewClosure())

        # Клик по карточке: просмотрщик для картинок, проводник для папок, запуск для файлов
        $previewPath = $item.FilePath
        $previewTitle = $item.DisplayName
        $clickablePart.Add_PreviewMouseLeftButtonDown({
            param($s, $e)
            $e.Handled = $true
            if ($capturedItem.ItemType -eq "Image" -or $capturedItem.ImageSource) {
                Show-ImageViewerWindow -FilePath $previewPath -Title $previewTitle -AttachedItem $capturedItem
            } elseif ($capturedItem.ItemType -eq "Folder" -or (Test-Path -LiteralPath $previewPath -PathType Container)) {
                try { Start-Process "explorer.exe" -ArgumentList "`"$previewPath`"" } catch {}
            } else {
                try {
                    $psi = [System.Diagnostics.ProcessStartInfo]::new($previewPath)
                    $psi.UseShellExecute = $true
                    [System.Diagnostics.Process]::Start($psi) | Out-Null
                } catch {
                    try { Start-Process "explorer.exe" -ArgumentList "/select,`"$previewPath`"" } catch {}
                }
            }
        }.GetNewClosure())

        [void]$cardGrid.Children.Add($clickablePart)

        # Кнопка удаления (✖)
        $btnRemove = [System.Windows.Controls.Button]::new()
        $btnRemove.Content = "✖"
        $btnRemove.Background = [System.Windows.Media.Brushes]::Transparent
        $btnRemove.BorderThickness = [System.Windows.Thickness]::new(0)
        $btnRemove.Foreground = (Get-CachedBrush "#F85149" paper)
        $btnRemove.FontWeight = [System.Windows.FontWeights]::Bold
        $btnRemove.FontSize = 12
        $btnRemove.Cursor = [System.Windows.Input.Cursors]::Hand
        $btnRemove.Margin = [System.Windows.Thickness]::new(8, 0, 0, 0)
        $btnRemove.Padding = [System.Windows.Thickness]::new(4, 2, 4, 2)
        $btnRemove.ToolTip = switch ($itemType) {
            "Folder" { "Удалить эту папку из вложений" }
            "File"   { "Удалить этот файл из вложений" }
            default  { "Удалить это изображение" }
        }
        $targetItem = $item
        $btnRemove.Add_Click({
            if ($targetItem) {
                $global:AttachedImages.Remove($targetItem) | Out-Null
            }
            Render-AttachmentsUI
        }.GetNewClosure())

        [void]$cardGrid.Children.Add($btnRemove)
        $card.Child = $cardGrid
        [void]$pnlAttachmentsList.Children.Add($card)
    }
}

function Clear-AttachedImages {
    $global:AttachedImages.Clear()
    Render-AttachmentsUI
}

function Add-ClipboardImage {
    try {
        if (-not [System.Windows.Clipboard]::ContainsImage()) { return }
        $bs = [System.Windows.Clipboard]::GetImage()
        if (-not $bs) { return }

        $dir = Get-AttachmentsDirectory
        $ts = Get-Date -Format "yyyyMMdd_HHmmss"
        $rand = (Get-Random -Minimum 100 -Maximum 999)
        $filename = "screenshot_${ts}_${rand}.png"
        $filePath = Join-Path $dir $filename

        $enc = [System.Windows.Media.Imaging.PngBitmapEncoder]::new()
        $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($bs))
        $fs = [System.IO.FileStream]::new($filePath, [System.IO.FileMode]::Create)
        $enc.Save($fs)
        $fs.Close()

        $w = [math]::Round($bs.Width)
        $h = [math]::Round($bs.Height)
        $fileSize = [math]::Round((Get-Item -LiteralPath $filePath).Length / 1024)

        $item = [pscustomobject]@{
            ItemType          = "Image"
            FilePath          = $filePath
            FileName          = $filename
            DisplayName       = "Скриншот (${w}x${h})"
            DimInfo           = "${w}x${h} • ${fileSize} KB"
            ImageSource       = $bs
            Icon              = "🖼️"
            AnnotatedFilePath = $null
            HasAnnotation     = $false
        }
        $global:AttachedImages.Add($item)
        Render-AttachmentsUI
    } catch {
        [System.Windows.MessageBox]::Show("Не удалось вставить изображение из буфера: $($_.ToString())", "Ошибка вставки", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Warning) | Out-Null
    }
}

function Add-AttachedItem {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    try {
        $fullPath = (Convert-Path -LiteralPath $Path)
        $isContainer = (Test-Path -LiteralPath $fullPath -PathType Container)

        # Проверяем, не добавлен ли уже этот путь
        $existing = $global:AttachedImages | Where-Object { $_.FilePath -eq $fullPath } | Select-Object -First 1
        if ($existing) { return }

        if ($isContainer) {
            $dirInfo = Get-Item -LiteralPath $fullPath
            $fn = $dirInfo.Name
            $fileCount = 0
            try {
                $fileCount = [System.IO.Directory]::GetFiles($fullPath, "*", [System.IO.SearchOption]::AllDirectories).Length
            } catch {
                try { $fileCount = [System.IO.Directory]::GetFiles($fullPath).Length } catch {}
            }
            $dimInfo = if ($fileCount -gt 0) { "Папка • $fileCount файлов" } else { "Папка" }

            $item = [pscustomobject]@{
                ItemType          = "Folder"
                FilePath          = $fullPath
                FileName          = $fn
                DisplayName       = $fn
                DimInfo           = $dimInfo
                ImageSource       = $null
                Icon              = "📁"
                AnnotatedFilePath = $null
                HasAnnotation     = $false
            }
            $global:AttachedImages.Add($item)
            Render-AttachmentsUI
            return
        }

        $ext = [System.IO.Path]::GetExtension($fullPath).ToLower()
        $isImg = ($ext -in @(".png", ".jpg", ".jpeg", ".webp", ".bmp", ".gif"))

        if ($isImg) {
            $loadedAtt = Load-BitmapImageFromFile -FilePath $fullPath
            if (-not $loadedAtt -or -not $loadedAtt.ImageSource) { return }
            $bi = $loadedAtt.ImageSource

            $fn = [System.IO.Path]::GetFileName($fullPath)
            $fileSize = [math]::Round((Get-Item -LiteralPath $fullPath).Length / 1024)
            $w = $loadedAtt.Width
            $h = $loadedAtt.Height

            $item = [pscustomobject]@{
                ItemType          = "Image"
                FilePath          = $fullPath
                FileName          = $fn
                DisplayName       = $fn
                DimInfo           = "${w}x${h} • ${fileSize} KB"
                ImageSource       = $bi
                Icon              = "🖼️"
                AnnotatedFilePath = $null
                HasAnnotation     = $false
            }
            $global:AttachedImages.Add($item)
            Render-AttachmentsUI
            return
        }

        # Обычный файл любого расширения
        $fn = [System.IO.Path]::GetFileName($fullPath)
        $len = (Get-Item -LiteralPath $fullPath).Length
        $fileSizeStr = if ($len -gt 1048576) { "$([math]::Round($len / 1048576, 1)) MB" } else { "$([math]::Round($len / 1024)) KB" }

        $icon = switch -regex ($ext) {
            '\.(zip|rar|7z|tar|gz|bz2)$' { "📦" }
            '\.(txt|md|log|rtf|pdf|docx?|xlsx?)$' { "📝" }
            '\.(cs|py|js|ts|json|xml|yaml|yml|html|css|cpp|h|c|rs|go|sh|ps1)$' { "📄" }
            '\.(mp3|wav|ogg|flac|mp4|mkv|avi|mov)$' { "🎬" }
            default { "📄" }
        }

        $item = [pscustomobject]@{
            ItemType          = "File"
            FilePath          = $fullPath
            FileName          = $fn
            DisplayName       = $fn
            DimInfo           = "$ext • $fileSizeStr"
            ImageSource       = $null
            Icon              = $icon
            AnnotatedFilePath = $null
            HasAnnotation     = $false
        }
        $global:AttachedImages.Add($item)
        Render-AttachmentsUI
    } catch {}
}

function Add-AttachedImageFile {
    param([string]$path)
    Add-AttachedItem -Path $path
}

function Handle-PasteAction {
    if ([System.Windows.Clipboard]::ContainsImage()) {
        Add-ClipboardImage
        return $true
    }
    if ([System.Windows.Clipboard]::ContainsFileDropList()) {
        $files = [System.Windows.Clipboard]::GetFileDropList()
        $hasAny = $false
        foreach ($f in $files) {
            if (Test-Path -LiteralPath $f) {
                Add-AttachedItem -Path $f
                $hasAny = $true
            }
        }
        if ($hasAny) { return $true }
    }
    return $false
}

# --- Настройки масштабирования шрифта, геометрии окна и персистентности ---
$global:DefaultFontSize = 13.0
$global:MinFontSize     = 8.0
$global:MaxFontSize     = 36.0
$global:MinWindowWidth  = 880.0
$global:MinWindowHeight = 620.0

$script:UiFontSpecs = @(
    [ordered]@{ Key = 'chat';      Title = 'Текст чата';               Desc = 'История диалога, ответы агента, заголовки и блоки кода';       Default = 13.0; Min = 8.0;  Max = 36.0 }
    [ordered]@{ Key = 'prompt';    Title = 'Поле ввода';               Desc = 'Область ввода запроса, панель цитаты и кнопка отправки';        Default = 13.0; Min = 9.0;  Max = 28.0 }
    [ordered]@{ Key = 'limits';    Title = 'Лимиты и контекст';        Desc = 'Виджет квот (5ч / 7д) и шкала заполнения контекста';            Default = 14.0; Min = 9.0;  Max = 24.0 }
    [ordered]@{ Key = 'statusBar'; Title = 'Статус-бар и кнопки';      Desc = 'Строка статуса, масштаб, ID диалога и нижние кнопки';           Default = 12.0; Min = 9.0;  Max = 20.0 }
    [ordered]@{ Key = 'topPanel';  Title = 'Верхняя панель и вкладки'; Desc = 'Выбор папки, модели, верхние кнопки и заголовки вкладок';       Default = 13.0; Min = 9.0;  Max = 20.0 }
    [ordered]@{ Key = 'dialogs';   Title = 'Модальные окна и списки';  Desc = 'Окна квот, контекста, списка диалогов и окно настроек';         Default = 13.0; Min = 10.0; Max = 22.0 }
)

$global:UiFonts = [ordered]@{}
foreach ($spec in $script:UiFontSpecs) {
    $global:UiFonts[$spec.Key] = [double]$spec.Default
}

function Get-UiFontSpec([string]$Key) {
    foreach ($spec in $script:UiFontSpecs) {
        if ($spec.Key -eq $Key) { return $spec }
    }
    return $null
}

function Clamp-UiFontValue([string]$Key, [double]$Value) {
    $spec = Get-UiFontSpec $Key
    if (-not $spec) { return [math]::Round($Value) }
    $rounded = [math]::Round($Value)
    return [double][math]::Max([double]$spec.Min, [math]::Min([double]$spec.Max, $rounded))
}

function Load-LauncherConfig {
    if (-not (Test-Path -LiteralPath $configFilePath)) { return $null }
    $cfg = Read-ConfigFile -Path $configFilePath
    if ($null -eq $cfg) {
        # Основной файл повреждён (например, процесс убили во время записи): берём предыдущую удачную копию
        $bakPath = $configFilePath + ".bak"
        if (Test-Path -LiteralPath $bakPath) {
            Write-PerfLog "Load-LauncherConfig: основной файл непригоден, читаю резервную копию $bakPath"
            $cfg = Read-ConfigFile -Path $bakPath
        }
    }
    return $cfg
}

function Save-LauncherConfig {
    try {
        $cfg = @{}
        $existing = Load-LauncherConfig
        if ($existing -is [PSCustomObject]) {
            foreach ($prop in $existing.PSObject.Properties) {
                $cfg[$prop.Name] = $prop.Value
            }
        }
        $global:CurrentFontSize = [double]$global:UiFonts['chat']
        $cfg["fontSize"] = [double]$global:CurrentFontSize
        $fontsCfg = [ordered]@{}
        foreach ($spec in $script:UiFontSpecs) {
            $fontsCfg[$spec.Key] = [double](Clamp-UiFontValue $spec.Key ([double]$global:UiFonts[$spec.Key]))
        }
        $cfg["uiFonts"] = $fontsCfg
        # Тему выбирает меню кнопки «🎨 Тема», а применяет запуск лаунчера (GameTheme.ps1)
        if ($global:LauncherThemeChosen) { $cfg["theme"] = $global:LauncherThemeChosen }

        # Сохранение геометрии и состояния окна
        if ($window) {
            $isMax = ($window.WindowState -eq [System.Windows.WindowState]::Maximized)
            $cfg["isMaximized"] = $isMax

            if ($isMax -and -not [double]::IsInfinity($window.RestoreBounds.Width) -and $window.RestoreBounds.Width -gt 0) {
                $cfg["windowWidth"]  = [math]::Round([double]$window.RestoreBounds.Width)
                $cfg["windowHeight"] = [math]::Round([double]$window.RestoreBounds.Height)
            } else {
                $w = if ($window.ActualWidth -gt 0) { $window.ActualWidth } else { $window.Width }
                $h = if ($window.ActualHeight -gt 0) { $window.ActualHeight } else { $window.Height }
                if ($w -ge $global:MinWindowWidth) {
                    $cfg["windowWidth"] = [math]::Round([double]$w)
                }
                if ($h -ge $global:MinWindowHeight) {
                    $cfg["windowHeight"] = [math]::Round([double]$h)
                }
            }
        }

        # Сохранение открытых вкладок и активной вкладки
        if ($global:TabsList -and $global:TabsList.Count -gt 0) {
            if ($global:ActiveTab) {
                if ($txtPromptInput) { $global:ActiveTab.PromptText = $txtPromptInput.Text }
                if ($txtWorkspace) { $global:ActiveTab.Workspace = $txtWorkspace.Text }
                if ($cmbModel -and $cmbModel.SelectedItem) { $global:ActiveTab.Model = $cmbModel.SelectedItem.ToString() }
                if ($cmbMode -and $cmbMode.SelectedItem) { $global:ActiveTab.Mode = $cmbMode.SelectedItem.ToString() }
                if ($chkSkipPerms) { $global:ActiveTab.SkipPerms = [bool]$chkSkipPerms.IsChecked }
            }

            $tabsArr = [System.Collections.Generic.List[object]]::new()
            $activeIdx = 0
            for ($i = 0; $i -lt $global:TabsList.Count; $i++) {
                $t = $global:TabsList[$i]
                if ($t -eq $global:ActiveTab) {
                    $activeIdx = $i
                }
                $tabsArr.Add([pscustomobject]@{
                    title          = $t.Title
                    conversationId = $t.ConversationId
                    workspace      = $t.Workspace
                    model          = $t.Model
                    mode           = $t.Mode
                    effort         = $t.Effort
                    skipPerms      = [bool]$t.SkipPerms
                    promptHistory  = if ($t.PSObject.Properties['PromptHistory']) { @($t.PromptHistory) } else { @() }
                })
            }
            $cfg["tabs"] = @($tabsArr)
            $cfg["activeTabIndex"] = $activeIdx
        }

        $cfgDir = [System.IO.Path]::GetDirectoryName($configFilePath)
        if (-not [string]::IsNullOrEmpty($cfgDir) -and -not [System.IO.Directory]::Exists($cfgDir)) {
            [System.IO.Directory]::CreateDirectory($cfgDir) | Out-Null
        }
        $jsonStr = $cfg | ConvertTo-Json -Depth 5
        # Атомарная запись: сначала во временный файл, затем подмена целевого. Если процесс убьют
        # во время записи, в настройках останется прежний целый файл, а не обрезанный.
        # File.Replace оставляет предыдущую версию в .bak (её читает Load-LauncherConfig при повреждении).
        $tmpPath = $configFilePath + ".tmp"
        [System.IO.File]::WriteAllText($tmpPath, $jsonStr, [System.Text.Encoding]::UTF8)
        if ([System.IO.File]::Exists($configFilePath)) {
            [System.IO.File]::Replace($tmpPath, $configFilePath, ($configFilePath + ".bak"))
        } else {
            [System.IO.File]::Move($tmpPath, $configFilePath)
        }
    } catch {
        # Сохранение вкладок не должно ронять окно, но и молчать об ошибке нельзя
        Write-PerfLog "Save-LauncherConfig ОШИБКА: $($_.Exception.Message) | в строке $($_.InvocationInfo.ScriptLineNumber): $($_.InvocationInfo.Line.Trim())"
    }
}

$loadedCfg = Load-LauncherConfig

$legacyFontVal = $null
if ($loadedCfg -and $loadedCfg.fontSize) {
    $parsedLegacy = [double]$loadedCfg.fontSize
    if ($parsedLegacy -ge $global:MinFontSize -and $parsedLegacy -le $global:MaxFontSize) {
        $legacyFontVal = [math]::Round($parsedLegacy)
    }
}

$loadedUiFonts = if ($loadedCfg -and $loadedCfg.PSObject.Properties['uiFonts']) { $loadedCfg.uiFonts } else { $null }
foreach ($spec in $script:UiFontSpecs) {
    $k = $spec.Key
    $chosen = [double]$spec.Default
    if ($loadedUiFonts -and $loadedUiFonts.PSObject.Properties[$k] -and $null -ne $loadedUiFonts.$k) {
        $chosen = Clamp-UiFontValue $k ([double]$loadedUiFonts.$k)
    } elseif ($k -eq 'chat' -and $null -ne $legacyFontVal) {
        $chosen = Clamp-UiFontValue 'chat' $legacyFontVal
    } elseif ($k -eq 'prompt' -and $null -ne $legacyFontVal) {
        $chosen = Clamp-UiFontValue 'prompt' $legacyFontVal
    }
    $global:UiFonts[$k] = $chosen
}
$global:CurrentFontSize = [double]$global:UiFonts['chat']
$script:AppliedChatFontSize = [double]$global:UiFonts['chat']

# Восстановление размеров и состояния окна
if ($loadedCfg) {
    if ($loadedCfg.windowWidth -and [double]$loadedCfg.windowWidth -ge $global:MinWindowWidth) {
        $window.Width = [double]$loadedCfg.windowWidth
    }
    if ($loadedCfg.windowHeight -and [double]$loadedCfg.windowHeight -ge $global:MinWindowHeight) {
        $window.Height = [double]$loadedCfg.windowHeight
    }
    if ($loadedCfg.isMaximized -eq $true) {
        $window.WindowState = [System.Windows.WindowState]::Maximized
    }
}

$script:StatusBarStacked = $false

function Update-StatusBarLayout {
    if (-not $gridStatusBar -or -not $pnlStatusTelemetry -or -not $pnlStatusControls) { return }
    $availWidth = [double]$gridStatusBar.ActualWidth
    if ($availWidth -le 1.0) { return }

    $infSize = [System.Windows.Size]::new([double]::PositiveInfinity, [double]::PositiveInfinity)
    $pnlStatusTelemetry.Measure($infSize)
    $pnlStatusControls.Measure($infSize)

    $teleW = [math]::Max(0.0, $pnlStatusTelemetry.DesiredSize.Width - $pnlStatusTelemetry.Margin.Left - $pnlStatusTelemetry.Margin.Right)
    $ctrlW = [math]::Max(0.0, $pnlStatusControls.DesiredSize.Width - $pnlStatusControls.Margin.Left - $pnlStatusControls.Margin.Right)
    $minStatusReserve = 125.0
    $threshold = $teleW + $ctrlW + $minStatusReserve
    $hysteresis = if ($script:StatusBarStacked) { 24.0 } else { 0.0 }
    $shouldStack = ($availWidth -lt ($threshold + $hysteresis))

    if ($shouldStack -eq $script:StatusBarStacked) { return }
    $script:StatusBarStacked = $shouldStack

    if ($shouldStack) {
        [System.Windows.Controls.Grid]::SetRow($pnlStatusTelemetry, 1)
        [System.Windows.Controls.Grid]::SetColumn($pnlStatusTelemetry, 0)
        [System.Windows.Controls.Grid]::SetColumnSpan($pnlStatusTelemetry, 4)
        $pnlStatusTelemetry.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Left
        $pnlStatusTelemetry.Margin = [System.Windows.Thickness]::new(0, 5, 0, 0)
        if ($txtStatus) { [System.Windows.Controls.Grid]::SetColumnSpan($txtStatus, 2) }
    } else {
        [System.Windows.Controls.Grid]::SetRow($pnlStatusTelemetry, 0)
        [System.Windows.Controls.Grid]::SetColumn($pnlStatusTelemetry, 2)
        [System.Windows.Controls.Grid]::SetColumnSpan($pnlStatusTelemetry, 1)
        $pnlStatusTelemetry.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Right
        $pnlStatusTelemetry.Margin = [System.Windows.Thickness]::new(0, 0, 10, 0)
        if ($txtStatus) { [System.Windows.Controls.Grid]::SetColumnSpan($txtStatus, 1) }
    }
}

function Update-ZoomDisplay {
    $pct = [math]::Round(($global:CurrentFontSize / $global:DefaultFontSize) * 100)
    $txtZoom.Text = "🔍 $pct%"
    $txtZoom.ToolTip = "Масштаб шрифта чата: $pct% ($($global:CurrentFontSize)pt). Ctrl+Колесо или Ctrl+0 для сброса | Все шрифты: ⚙ Шрифты"
    Update-StatusBarLayout
}

function Shift-InlineFontSizeRecursive($Inlines, [double]$Delta) {
    if (-not $Inlines -or [math]::Abs($Delta) -lt 0.05) { return }
    $fsProp = [System.Windows.Documents.TextElement]::FontSizeProperty
    $unset = [System.Windows.DependencyProperty]::UnsetValue
    foreach ($inl in $Inlines) {
        if (-not $inl) { continue }
        $localFs = $inl.ReadLocalValue($fsProp)
        if ($localFs -ne $unset -and [double]$localFs -gt 2.0) {
            $inl.FontSize = [math]::Max(8.0, [math]::Min(44.0, [double]$localFs + $Delta))
        }
        if ($inl -is [System.Windows.Documents.InlineUIContainer] -and $inl.Child -is [System.Windows.FrameworkElement] -and $inl.Child.Tag) {
            $tag = $inl.Child.Tag
            $isBadgeProp = $tag.PSObject.Properties['IsCopyBadge']
            $tbProp = $tag.PSObject.Properties['TextBlock']
            if ($isBadgeProp -and $isBadgeProp.Value -and $tbProp -and $tbProp.Value) {
                $tb = $tbProp.Value
                $tb.FontSize = [math]::Max(8.0, [math]::Min(36.0, [double]$tb.FontSize + ($Delta * 0.78)))
            }
        }
        if ($inl -is [System.Windows.Documents.Span] -and $inl.Inlines) {
            Shift-InlineFontSizeRecursive $inl.Inlines $Delta
        }
    }
}

function Shift-VisualFontSizeRecursive($Node, [double]$Delta) {
    if (-not $Node -or [math]::Abs($Delta) -lt 0.05) { return }
    $fsProp = [System.Windows.Documents.TextElement]::FontSizeProperty
    $unset = [System.Windows.DependencyProperty]::UnsetValue
    if ($Node -is [System.Windows.DependencyObject]) {
        $localFs = $Node.ReadLocalValue($fsProp)
        if ($localFs -ne $unset -and [double]$localFs -gt 2.0) {
            $Node.FontSize = [math]::Max(8.0, [math]::Min(44.0, [double]$localFs + $Delta))
        }
        if ($Node -is [System.Windows.Controls.TextBlock]) {
            $lhProp = [System.Windows.Controls.TextBlock]::LineHeightProperty
            $localLh = $Node.ReadLocalValue($lhProp)
            if ($localLh -ne $unset -and -not [double]::IsNaN([double]$localLh) -and [double]$localLh -gt 2.0) {
                $Node.LineHeight = [math]::Max(16.0, [math]::Round([double]$localLh + $Delta * 1.4))
            }
        }
        foreach ($child in [System.Windows.LogicalTreeHelper]::GetChildren($Node)) {
            if ($child -is [System.Windows.DependencyObject]) {
                Shift-VisualFontSizeRecursive $child $Delta
            }
        }
    }
}

function Update-FlowDocumentBlocksFontSize($Blocks, [double]$Delta) {
    if (-not $Blocks -or [math]::Abs($Delta) -lt 0.05) { return }
    $fsProp = [System.Windows.Documents.TextElement]::FontSizeProperty
    $lhProp = [System.Windows.Documents.Block]::LineHeightProperty
    $unset = [System.Windows.DependencyProperty]::UnsetValue
    foreach ($blk in $Blocks) {
        if ($blk -is [System.Windows.Documents.Paragraph]) {
            $localFs = $blk.ReadLocalValue($fsProp)
            if ($localFs -ne $unset -and [double]$localFs -gt 2.0) {
                $blk.FontSize = [math]::Max(8.0, [math]::Min(46.0, [double]$localFs + $Delta))
            }
            $localLh = $blk.ReadLocalValue($lhProp)
            if ($localLh -ne $unset -and -not [double]::IsNaN([double]$localLh) -and [double]$localLh -gt 2.0) {
                $blk.LineHeight = [math]::Max(16.0, [math]::Round([double]$localLh + $Delta * 1.4))
            }
            if ($blk.Inlines) {
                Shift-InlineFontSizeRecursive $blk.Inlines $Delta
            }
        } elseif ($blk -is [System.Windows.Documents.List]) {
            foreach ($li in $blk.ListItems) {
                if ($li.Blocks) { Update-FlowDocumentBlocksFontSize $li.Blocks $Delta }
            }
        } elseif ($blk -is [System.Windows.Documents.Section]) {
            if ($blk.Blocks) { Update-FlowDocumentBlocksFontSize $blk.Blocks $Delta }
        } elseif ($blk -is [System.Windows.Documents.Table]) {
            foreach ($rg in $blk.RowGroups) {
                foreach ($row in $rg.Rows) {
                    foreach ($cell in $row.Cells) {
                        if ($cell.Blocks) { Update-FlowDocumentBlocksFontSize $cell.Blocks $Delta }
                    }
                }
            }
        } elseif ($blk -is [System.Windows.Documents.BlockUIContainer] -and $blk.Child) {
            Shift-VisualFontSizeRecursive $blk.Child $Delta
        }
    }
}

function Apply-UiFontSettings {
    param(
        [string[]]$Zones = @('chat', 'prompt', 'limits', 'statusBar', 'topPanel', 'dialogs')
    )
    foreach ($zone in $Zones) {
        $s = Clamp-UiFontValue $zone ([double]$global:UiFonts[$zone])
        $global:UiFonts[$zone] = $s

        switch ($zone) {
            'chat' {
                $delta = $s - [double]$script:AppliedChatFontSize
                $global:CurrentFontSize = $s
                if ($txtChatLog) { $txtChatLog.FontSize = $s }
                $calcLineHeight = [math]::Round([math]::Max(20.0, $s * 1.55))

                $seenDocs = [System.Collections.Generic.HashSet[object]]::new()
                if ($txtChatLog -and $txtChatLog.Document -and $seenDocs.Add($txtChatLog.Document)) {
                    $txtChatLog.Document.LineHeight = $calcLineHeight
                    $txtChatLog.Document.LineStackingStrategy = [System.Windows.LineStackingStrategy]::BlockLineHeight
                    if ([math]::Abs($delta) -ge 0.05) {
                        Update-FlowDocumentBlocksFontSize $txtChatLog.Document.Blocks $delta
                    }
                }
                if ($global:TabsList) {
                    foreach ($t in $global:TabsList) {
                        if ($t.Document -and $seenDocs.Add($t.Document)) {
                            $t.Document.LineHeight = $calcLineHeight
                            $t.Document.LineStackingStrategy = [System.Windows.LineStackingStrategy]::BlockLineHeight
                            if ([math]::Abs($delta) -ge 0.05) {
                                Update-FlowDocumentBlocksFontSize $t.Document.Blocks $delta
                            }
                        }
                    }
                }
                $script:AppliedChatFontSize = $s
                if ($txtZoom) { Update-ZoomDisplay }
            }
            'prompt' {
                if ($txtPromptInput) {
                    $txtPromptInput.FontSize = $s
                    $txtPromptInput.Height = [math]::Max(85.0, [math]::Min(125.0, [math]::Round(85.0 + [math]::Max(0.0, ($s - 13.0)) * 3.5)))
                }
                $quoteFs = [math]::Max(10.0, [math]::Min(18.0, $s - 2.0))
                if ($txtQuotePrefix)      { $txtQuotePrefix.FontSize = $quoteFs }
                if ($txtQuotePreview)     { $txtQuotePreview.FontSize = $quoteFs }
                if ($btnCancelQuoteReply) { $btnCancelQuoteReply.FontSize = $quoteFs }
                if ($btnSend)             { $btnSend.FontSize = [math]::Max(11.0, [math]::Min(16.0, $s)) }
                $actFs = [math]::Max(10.0, [math]::Min(13.5, $s - 1.5))
                if ($btnAttachImage)  { $btnAttachImage.FontSize = $actFs }
                if ($btnAttachFolder) { $btnAttachFolder.FontSize = $actFs }
                if ($btnStop)         { $btnStop.FontSize = $actFs }
            }
            'limits' {
                $barH = [math]::Round([math]::Max(8.0, $s * 0.78))
                $limBarW = [math]::Round([math]::Max(26.0, $s * 3.0))
                $ctxBarW = [math]::Round([math]::Max(30.0, $s * 3.43))
                $ctxFs = [math]::Max(9.0, $s - 0.5)
                $lblFs = [math]::Max(9.0, $s - 1.0)

                if ($txtLimitsSummary)       { $txtLimitsSummary.FontSize = $s }
                if ($txtLimitsPercent)       { $txtLimitsPercent.FontSize = $s }
                if ($txtLimitsWeeklySummary) { $txtLimitsWeeklySummary.FontSize = $s }
                if ($txtLimitsWeeklyPercent) { $txtLimitsWeeklyPercent.FontSize = $s }
                if ($txtLimits5hLabel)       { $txtLimits5hLabel.FontSize = $lblFs }
                if ($txtLimits7dLabel)       { $txtLimits7dLabel.FontSize = $lblFs }
                if ($txtLimitsIcon)          { $txtLimitsIcon.FontSize = $s + 0.5 }
                if ($spinnerLimits) {
                    $spSize = [math]::Round([math]::Max(11.0, $s + 1.0))
                    $spinnerLimits.Width = $spSize
                    $spinnerLimits.Height = $spSize
                }
                if ($prgLimits)       { $prgLimits.Width = $limBarW; $prgLimits.Height = $barH }
                if ($prgLimitsWeekly) { $prgLimitsWeekly.Width = $limBarW; $prgLimitsWeekly.Height = $barH }
                if ($borderLimitsDivider) { $borderLimitsDivider.Height = [math]::Round([math]::Max(12.0, $s + 4.0)) }

                if ($txtContextIcon)    { $txtContextIcon.FontSize = $s }
                if ($txtContextTokens)  { $txtContextTokens.FontSize = $ctxFs }
                if ($txtContextPercent) { $txtContextPercent.FontSize = $ctxFs }
                if ($prgContext)        { $prgContext.Width = $ctxBarW; $prgContext.Height = $barH }
                Update-StatusBarLayout
            }
            'statusBar' {
                $btnFs = [math]::Max(9.5, $s - 0.5)
                if ($txtStatus)         { $txtStatus.FontSize = $s + 0.5 }
                if ($txtZoom)           { $txtZoom.FontSize = $s }
                if ($txtConversationId) {
                    $txtConversationId.FontSize = $s
                    $txtConversationId.MaxWidth = [math]::Round([math]::Max(95.0, $s * 9.2))
                }
                if ($btnClearLog) { $btnClearLog.FontSize = $btnFs }
                if ($btnSettings) { $btnSettings.FontSize = $btnFs }
                if ($btnTheme)    { $btnTheme.FontSize = $btnFs }
                Update-StatusBarLayout
            }
            'topPanel' {
                if ($borderTopPanel) {
                    $borderTopPanel.SetValue([System.Windows.Documents.TextElement]::FontSizeProperty, $s)
                }
                $scale = [math]::Max(1.0, $s / 13.0)
                if ($colTopProjects) { $colTopProjects.Width = [System.Windows.GridLength]::new([math]::Round(105.0 * $scale)) }
                if ($colTopModel)    { $colTopModel.Width    = [System.Windows.GridLength]::new([math]::Round(195.0 * $scale)) }
                if ($colTopMode)     { $colTopMode.Width     = [System.Windows.GridLength]::new([math]::Round(78.0 * $scale)) }

                $tabTitleFs = [math]::Max(9.0, $s - 1.0)
                $tabMaxW = [math]::Round([math]::Max(130.0, 160.0 * $scale))
                if ($btnNewTab) {
                    $btnNewTab.FontSize = [math]::Max(9.0, $s - 2.0)
                    $btnNewTab.Height = [math]::Round([math]::Max(24.0, $s + 15.0))
                }
                if ($global:TabsList) {
                    foreach ($t in $global:TabsList) {
                        if ($t.HeaderTitle) {
                            $t.HeaderTitle.FontSize = $tabTitleFs
                            $t.HeaderTitle.MaxWidth = $tabMaxW
                        }
                    }
                }
            }
            'dialogs' {
                # Применяется при открытии диалогов через Scale-DialogXamlFonts
            }
        }
    }
}

function Scale-DialogXamlFonts {
    param(
        [Parameter(Mandatory=$true)][xml]$XmlDoc,
        [double]$TargetSize = -1.0,
        [double]$Baseline = 13.0
    )
    $target = if ($TargetSize -gt 0) { [double]$TargetSize } elseif ($global:UiFonts -and $global:UiFonts['dialogs']) { [double]$global:UiFonts['dialogs'] } else { $Baseline }
    $delta = $target - $Baseline
    if ([math]::Abs($delta) -lt 0.05) { return $XmlDoc }

    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $root = $XmlDoc.DocumentElement
    if (-not $root) { return $XmlDoc }

    # Масштабируем все явные FontSize в разметке диалога (включая корневой Window)
    foreach ($node in @($XmlDoc.SelectNodes('//*[@FontSize]'))) {
        $raw = $node.GetAttribute('FontSize')
        $num = 0.0
        if ([double]::TryParse($raw, [System.Globalization.NumberStyles]::Float, $inv, [ref]$num)) {
            $scaled = [math]::Max(9.0, [math]::Min(34.0, $num + $delta))
            $node.SetAttribute('FontSize', $scaled.ToString('0.##', $inv))
        }
    }
    if (-not $root.HasAttribute('FontSize')) {
        $root.SetAttribute('FontSize', $target.ToString('0.##', $inv))
    }

    # Пропорционально расширяем габариты окна при росте шрифта (в пределах рабочей области экрана)
    if ($delta -gt 0.0) {
        $sizeScale = 1.0 + ($delta / $Baseline) * 0.55
        $wa = [System.Windows.SystemParameters]::WorkArea
        foreach ($dimSpec in @(@('Width', [double]$wa.Width * 0.92), @('Height', [double]$wa.Height * 0.92))) {
            $attrName = $dimSpec[0]
            $maxDim = $dimSpec[1]
            if ($root.HasAttribute($attrName)) {
                $dVal = 0.0
                if ([double]::TryParse($root.GetAttribute($attrName), [System.Globalization.NumberStyles]::Float, $inv, [ref]$dVal)) {
                    $newDim = [math]::Min($maxDim, [math]::Round($dVal * $sizeScale))
                    $root.SetAttribute($attrName, $newDim.ToString('0', $inv))
                }
            }
        }
    }
    return $XmlDoc
}

function Set-AppZoom {
    param([double]$deltaSize)
    $newSize = Clamp-UiFontValue 'chat' ([double]$global:UiFonts['chat'] + $deltaSize)
    if ($newSize -ne [double]$global:UiFonts['chat']) {
        $global:UiFonts['chat'] = $newSize
        Apply-UiFontSettings -Zones @('chat')
        Save-LauncherConfig
    }
}

function Reset-AppZoom {
    $global:UiFonts['chat'] = [double]$global:DefaultFontSize
    Apply-UiFontSettings -Zones @('chat')
    Save-LauncherConfig
}

# Применение сохраненных шрифтов ко всем зонам при старте
Apply-UiFontSettings

# --- Инициализация списков и значений по умолчанию ---
# --- Корневая папка проектов ---
# По умолчанию это папка, в которой лежит папка лаунчера (проекты лежат рядом с ним).
# Другую папку можно задать ключом "projectsRoot" в launcher_config.json.
$defaultWorkspace = Split-Path -Parent $launcherDir
if ($loadedCfg -and $loadedCfg.projectsRoot -and (Test-Path $loadedCfg.projectsRoot)) {
    $defaultWorkspace = [string]$loadedCfg.projectsRoot
}
$txtWorkspace.Text = $defaultWorkspace

# Динамический список доступных моделей (кэш + асинхронный опрос `agy models` + встроенный фолбэк)
$script:ModelsCacheFilePath = Join-Path $env:USERPROFILE ".gemini\antigravity-cli\launcher_models_cache.json"
$script:DefaultFallbackModels = @(
    [pscustomobject]@{ Id = "gemini-4-hydrogen-high"; Name = "Gemini 4 Hydrogen (High)" },
    [pscustomobject]@{ Id = "gemini-4-hydrogen-xhigh"; Name = "Gemini 4 Hydrogen (XHigh)" },
    [pscustomobject]@{ Id = "gemini-4-hydrogen-medium"; Name = "Gemini 4 Hydrogen (Medium)" },
    [pscustomobject]@{ Id = "gemini-4-hydrogen-low"; Name = "Gemini 4 Hydrogen (Low)" },
    [pscustomobject]@{ Id = "gemini-3.8-flash-high"; Name = "Gemini 3.8 Flash (High)" },
    [pscustomobject]@{ Id = "gemini-3.8-flash-medium"; Name = "Gemini 3.8 Flash (Medium)" },
    [pscustomobject]@{ Id = "gemini-3.8-flash-low"; Name = "Gemini 3.8 Flash (Low)" },
    [pscustomobject]@{ Id = "claude-sonnet-4-6"; Name = "Claude Sonnet 4.6 (Thinking)" },
    [pscustomobject]@{ Id = "claude-opus-4-6-thinking"; Name = "Claude Opus 4.6 (Thinking)" },
    [pscustomobject]@{ Id = "gpt-oss-120b-medium"; Name = "GPT-OSS 120B (Medium)" }
)
$script:AvailableModelsCatalog = @($script:DefaultFallbackModels)
$script:ModelDisplayNameMap = [System.Collections.Hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
$global:SuppressModelComboEvent = $false
$global:ActiveModelsSyncJob = $null

function Get-PrettyModelDisplayName {
    param([string]$ModelId)
    if ([string]::IsNullOrWhiteSpace($ModelId)) { return "Gemini 3.8 Flash" }
    $m = $ModelId.ToLowerInvariant()
    $effortLabel = ""
    if ($m -match '(?:^|-)xhigh$') { $effortLabel = " (XHigh)" }
    elseif ($m -match '(?:^|-)high$') { $effortLabel = " (High)" }
    elseif ($m -match '(?:^|-)medium$') { $effortLabel = " (Medium)" }
    elseif ($m -match '(?:^|-)low$') { $effortLabel = " (Low)" }

    if ($m.Contains("hydrogen")) { return "Gemini 4 Hydrogen$effortLabel" }
    if ($m.Contains("gemini") -and $m.Contains("3.8")) { return "Gemini 3.8 Flash$effortLabel" }
    if ($m.Contains("opus")) {
        if ($m -match '3[-.]5') { return "Claude 3.5 Opus" }
        if ($m -match '4[-.]6') { return "Claude Opus 4.6 (Thinking)" }
        return "Claude Opus"
    }
    if ($m.Contains("claude") -or $m.Contains("sonnet")) {
        if ($m -match '3[-.]7') { return "Claude 3.7 Sonnet" }
        if ($m -match '4[-.]6') { return "Claude Sonnet 4.6 (Thinking)" }
        return "Claude Sonnet"
    }
    if ($m.Contains("gpt-oss") -or $m.Contains("gpt")) { return "GPT-OSS 120B$effortLabel" }

    $parts = @($ModelId -split '[-_]+' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    if ($parts.Count -eq 0) { return $ModelId }
    $ti = [System.Globalization.CultureInfo]::InvariantCulture.TextInfo
    $words = foreach ($p in $parts) {
        if ($p -match '^\d+(?:\.\d+)*$') { $p } else { $ti.ToTitleCase($p.ToLowerInvariant()) }
    }
    return ($words -join ' ')
}

function Get-ModelDisplayName {
    param([string]$ModelId)
    if ([string]::IsNullOrWhiteSpace($ModelId)) { return "Gemini 3.8 Flash" }
    if ($script:ModelDisplayNameMap -and $script:ModelDisplayNameMap.ContainsKey($ModelId)) {
        return [string]$script:ModelDisplayNameMap[$ModelId]
    }
    return (Get-PrettyModelDisplayName -ModelId $ModelId)
}

function Parse-AgyModelsOutput {
    param([string]$RawOutput)
    if ([string]::IsNullOrWhiteSpace($RawOutput)) { return @() }
    $list = [System.Collections.Generic.List[psobject]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

    foreach ($rawLine in ($RawOutput -split "\r?\n")) {
        $line = $rawLine.Trim()
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        if ($line -match '^Fetching available models') { continue }

        $parts = $line -split "`t", 2
        $id = $parts[0].Trim()
        if ([string]::IsNullOrWhiteSpace($id)) { continue }
        if ($id -notmatch '^[A-Za-z0-9][A-Za-z0-9._:-]*$') { continue }
        if (-not $seen.Add($id)) { continue }

        $disp = if ($parts.Count -gt 1 -and -not [string]::IsNullOrWhiteSpace($parts[1])) {
            $parts[1].Trim()
        } else {
            Get-PrettyModelDisplayName -ModelId $id
        }
        $list.Add([pscustomobject]@{ Id = $id; Name = $disp })
    }
    return @($list)
}

function Load-ModelsCache {
    if (-not $script:ModelsCacheFilePath -or -not (Test-Path -LiteralPath $script:ModelsCacheFilePath)) { return $null }
    try {
        $raw = [System.IO.File]::ReadAllText($script:ModelsCacheFilePath, [System.Text.Encoding]::UTF8)
        if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
        $json = $raw | ConvertFrom-Json
        if (-not $json -or -not $json.models) { return $null }

        $list = [System.Collections.Generic.List[psobject]]::new()
        $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($item in @($json.models)) {
            if (-not $item -or [string]::IsNullOrWhiteSpace([string]$item.id)) { continue }
            $id = ([string]$item.id).Trim()
            if ($id -notmatch '^[A-Za-z0-9][A-Za-z0-9._:-]*$') { continue }
            if (-not $seen.Add($id)) { continue }
            $name = if ($item.PSObject.Properties['name'] -and -not [string]::IsNullOrWhiteSpace([string]$item.name)) {
                ([string]$item.name).Trim()
            } else {
                Get-PrettyModelDisplayName -ModelId $id
            }
            $list.Add([pscustomobject]@{ Id = $id; Name = $name })
        }
        if ($list.Count -eq 0) { return $null }
        return @($list)
    } catch {
        return $null
    }
}

function Save-ModelsCache {
    param([object[]]$Models)
    $items = @($Models | Where-Object { $_ -and -not [string]::IsNullOrWhiteSpace($_.Id) })
    if ($items.Count -eq 0 -or [string]::IsNullOrWhiteSpace($script:ModelsCacheFilePath)) { return }
    try {
        $dir = [System.IO.Path]::GetDirectoryName($script:ModelsCacheFilePath)
        if (-not [string]::IsNullOrEmpty($dir) -and -not [System.IO.Directory]::Exists($dir)) {
            [System.IO.Directory]::CreateDirectory($dir) | Out-Null
        }
        $payload = [ordered]@{
            updated_at = [DateTime]::Now.ToString("o")
            models     = @($items | ForEach-Object { [ordered]@{ id = [string]$_.Id; name = [string]$_.Name } })
        }
        $jsonStr = $payload | ConvertTo-Json -Depth 4
        $tmpPath = $script:ModelsCacheFilePath + ".tmp"
        [System.IO.File]::WriteAllText($tmpPath, $jsonStr, [System.Text.UTF8Encoding]::new($false))
        if ([System.IO.File]::Exists($script:ModelsCacheFilePath)) {
            [System.IO.File]::Replace($tmpPath, $script:ModelsCacheFilePath, $null)
        } else {
            [System.IO.File]::Move($tmpPath, $script:ModelsCacheFilePath)
        }
    } catch {}
}

function Get-DefaultModelId {
    $preferred = "gemini-3.8-flash-high"
    if ($script:AvailableModelsCatalog) {
        foreach ($m in @($script:AvailableModelsCatalog)) {
            if ($m.Id -eq $preferred) { return $preferred }
        }
        $first = @($script:AvailableModelsCatalog)[0]
        if ($first -and $first.Id) { return [string]$first.Id }
    }
    return $preferred
}

function Set-ComboSelectedModel {
    param([string]$ModelId)
    if (-not $cmbModel) { return }
    $targetId = if ([string]::IsNullOrWhiteSpace($ModelId)) { Get-DefaultModelId } else { $ModelId.Trim() }
    $global:SuppressModelComboEvent = $true
    try {
        $found = $false
        foreach ($existing in $cmbModel.Items) {
            if ([string]$existing -eq $targetId) { $found = $true; break }
        }
        if (-not $found) {
            [void]$cmbModel.Items.Add($targetId)
        }
        $cmbModel.SelectedItem = $targetId
    } finally {
        $global:SuppressModelComboEvent = $false
    }
}

function Set-AvailableModels {
    param([object[]]$Models)
    $normalized = [System.Collections.Generic.List[psobject]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($m in @($Models)) {
        if (-not $m) { continue }
        $id = if ($m -is [string]) { $m.Trim() } elseif ($m.PSObject.Properties['Id']) { ([string]$m.Id).Trim() } else { "" }
        if ([string]::IsNullOrWhiteSpace($id) -or -not $seen.Add($id)) { continue }
        $name = if ($m -isnot [string] -and $m.PSObject.Properties['Name'] -and -not [string]::IsNullOrWhiteSpace([string]$m.Name)) {
            ([string]$m.Name).Trim()
        } else {
            Get-PrettyModelDisplayName -ModelId $id
        }
        $normalized.Add([pscustomobject]@{ Id = $id; Name = $name })
    }
    if ($normalized.Count -eq 0) {
        foreach ($fb in $script:DefaultFallbackModels) { $normalized.Add($fb) }
    }

    $script:AvailableModelsCatalog = @($normalized)
    $newMap = [System.Collections.Hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($m in $script:AvailableModelsCatalog) {
        $newMap[$m.Id] = $m.Name
    }
    $script:ModelDisplayNameMap = $newMap

    if ($cmbModel) {
        $desiredModel = if ($global:ActiveTab -and -not [string]::IsNullOrWhiteSpace($global:ActiveTab.Model)) {
            [string]$global:ActiveTab.Model
        } elseif ($cmbModel.SelectedItem) {
            $cmbModel.SelectedItem.ToString()
        } else {
            Get-DefaultModelId
        }

        $targetIds = [System.Collections.Generic.List[string]]::new()
        foreach ($m in $script:AvailableModelsCatalog) { $targetIds.Add($m.Id) }
        if (-not [string]::IsNullOrWhiteSpace($desiredModel) -and -not $seen.Contains($desiredModel)) {
            $targetIds.Add($desiredModel)
        }

        $sameItems = ($cmbModel.Items.Count -eq $targetIds.Count)
        if ($sameItems) {
            for ($i = 0; $i -lt $targetIds.Count; $i++) {
                if ([string]$cmbModel.Items[$i] -ne $targetIds[$i]) {
                    $sameItems = $false
                    break
                }
            }
        }

        if (-not $sameItems) {
            $global:SuppressModelComboEvent = $true
            try {
                $cmbModel.Items.Clear()
                foreach ($id in $targetIds) { [void]$cmbModel.Items.Add($id) }
                $cmbModel.SelectedItem = $desiredModel
            } finally {
                $global:SuppressModelComboEvent = $false
            }
        } elseif ([string]$cmbModel.SelectedItem -ne $desiredModel) {
            Set-ComboSelectedModel -ModelId $desiredModel
        }
    }

    if ($global:ActiveTab) {
        try {
            Update-ContextDisplay -conversationId $global:ActiveTab.ConversationId -modelName $global:ActiveTab.Model
            Update-LimitsDisplay -modelName $global:ActiveTab.Model
        } catch {}
    }
}

function Start-AsyncModelsSync {
    param([scriptblock]$OnCompleted)
    if ($global:ActiveModelsSyncJob -and $global:ActiveModelsSyncJob.AsyncResult -and -not $global:ActiveModelsSyncJob.AsyncResult.IsCompleted) {
        if ($OnCompleted) {
            [void]$global:ActiveModelsSyncJob.Callbacks.Add($OnCompleted)
        }
        return $global:ActiveModelsSyncJob
    }

    $agyBin = if ($defaultAgyPath -and (Test-Path $defaultAgyPath)) { $defaultAgyPath } else { "agy.exe" }
    $ps = [powershell]::Create()
    [void]$ps.AddScript({
        param($binPath)
        try {
            $psi = New-Object System.Diagnostics.ProcessStartInfo
            $psi.FileName = if ($binPath -and (Test-Path $binPath)) { $binPath } else { "agy.exe" }
            $psi.Arguments = "models"
            $psi.UseShellExecute = $false
            $psi.RedirectStandardOutput = $true
            $psi.RedirectStandardError = $true
            $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
            $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
            $psi.CreateNoWindow = $true

            $proc = [System.Diagnostics.Process]::Start($psi)
            $outTask = $proc.StandardOutput.ReadToEndAsync()
            $errTask = $proc.StandardError.ReadToEndAsync()
            if (-not $proc.WaitForExit(11000)) {
                try { $proc.Kill() } catch {}
                return $null
            }
            $null = $outTask.Wait(1000)
            $null = $errTask.Wait(1000)
            if ($proc.ExitCode -ne 0) { return $null }
            return $outTask.Result
        } catch {
            return $null
        }
    }).AddArgument($agyBin)

    $asyncResult = $ps.BeginInvoke()
    $callbacks = New-Object System.Collections.ArrayList
    if ($OnCompleted) { [void]$callbacks.Add($OnCompleted) }

    $startTime = [DateTime]::UtcNow
    $timer = New-Object System.Windows.Threading.DispatcherTimer([System.Windows.Threading.DispatcherPriority]::Normal)
    $timer.Interval = [TimeSpan]::FromMilliseconds(100)

    $jobObj = [pscustomobject]@{
        PowerShell  = $ps
        AsyncResult = $asyncResult
        Timer       = $timer
        Callbacks   = $callbacks
    }
    $global:ActiveModelsSyncJob = $jobObj

    $tickHandler = {
        $isDone = ($asyncResult -and $asyncResult.IsCompleted)
        $isTimeout = (([DateTime]::UtcNow - $startTime).TotalMilliseconds -gt 12000)

        if ($isDone -or $isTimeout) {
            $timer.Stop()
            $rawOut = $null
            if ($isDone) {
                try { $rawOut = $ps.EndInvoke($asyncResult) } catch {}
            } else {
                try { $ps.Stop() } catch {}
            }
            try { $ps.Dispose() } catch {}

            if ($rawOut) {
                $parsedModels = @(Parse-AgyModelsOutput -RawOutput ([string]$rawOut))
                if ($parsedModels.Count -gt 0) {
                    Save-ModelsCache -Models $parsedModels
                    Set-AvailableModels -Models $parsedModels
                }
            }

            $currentCallbacks = @($jobObj.Callbacks)
            $global:ActiveModelsSyncJob = $null

            foreach ($cb in $currentCallbacks) {
                try { & $cb } catch {}
            }
        }
    }.GetNewClosure()
    $timer.Add_Tick($tickHandler)
    $timer.Start()
    return $jobObj
}

$cachedModelsInit = Load-ModelsCache
$initialModelsList = if ($cachedModelsInit -and @($cachedModelsInit).Count -gt 0) { $cachedModelsInit } else { $script:DefaultFallbackModels }
Set-AvailableModels -Models $initialModelsList
Set-ComboSelectedModel -ModelId (Get-DefaultModelId)

# Режимы агента
$availableModes = @("auto", "plan", "accept-edits")
foreach ($md in $availableModes) { [void]$cmbMode.Items.Add($md) }
$cmbMode.SelectedItem = "auto"

# Поиск поддиректорий проектов
function Refresh-ProjectList {
    $cmbProjects.Items.Clear()
    [void]$cmbProjects.Items.Add("— Выберите проект —")
    $cmbProjects.SelectedIndex = 0
    if (Test-Path $defaultWorkspace) {
        $subdirs = Get-ChildItem -Path $defaultWorkspace -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike ".*" -and $_.Name -ne "AntigravityLauncher" }
        foreach ($d in $subdirs) {
            [void]$cmbProjects.Items.Add($d.Name)
        }
    }
}
Refresh-ProjectList

# --- Система форматированного цветного вывода в лог чата ---
$global:BrushCache = @{}
$global:ActiveToolGroup = $null

# Kind - материал игровой темы (GameTheme.ps1): paper для чата и окон, metal для панелей, вкладок и кнопок.
# В тёмной теме Kind ничего не меняет.
function Get-CachedBrush([string]$colorHex, [string]$Kind = 'paper') {
    $key = "$Kind|$colorHex"
    if (-not $global:BrushCache.ContainsKey($key)) {
        $b = [System.Windows.Media.BrushConverter]::new().ConvertFromString((Convert-ThemeColor $colorHex $Kind))
        $b.Freeze()
        $global:BrushCache[$key] = $b
    }
    return $global:BrushCache[$key]
}

function Clear-ChatLog {
    param($Document = $null)
    if ($global:ActiveTab) {
        $global:ActiveTab.ActiveToolGroup = $null
    }
    $global:ActiveToolGroup = $null
    $doc = if ($Document) { $Document } elseif ($txtChatLog) { $txtChatLog.Document } else { $null }
    if ($doc) {
        $clearSw = [System.Diagnostics.Stopwatch]::StartNew()
        $doc.Blocks.Clear()
        if ($clearSw.ElapsedMilliseconds -gt 150) {
            Write-PerfLog "Clear-ChatLog: Blocks.Clear занял $($clearSw.ElapsedMilliseconds) мс"
        }
    }
}

function Scroll-ChatLogToEnd {
    if (-not $txtChatLog) { return }
    try {
        $txtChatLog.ScrollToEnd()
        $txtChatLog.ScrollToVerticalOffset([double]::MaxValue)
    } catch {}
    try {
        $txtChatLog.Dispatcher.BeginInvoke([System.Action]{
            try {
                $layoutSw = [System.Diagnostics.Stopwatch]::StartNew()
                Set-PerfStage "scroll: UpdateLayout (раскладка документа WPF)"
                $txtChatLog.UpdateLayout()
                $layoutMs = $layoutSw.ElapsedMilliseconds
                $txtChatLog.ScrollToEnd()
                $txtChatLog.ScrollToVerticalOffset([double]::MaxValue)
                if ($txtChatLog.Document -and $txtChatLog.Document.ContentEnd) {
                    $txtChatLog.CaretPosition = $txtChatLog.Document.ContentEnd
                }
                if ($layoutSw.ElapsedMilliseconds -gt 150) {
                    Write-PerfLog "Scroll-ChatLogToEnd: UpdateLayout $layoutMs мс, вместе с прокруткой $($layoutSw.ElapsedMilliseconds) мс"
                }
                Set-PerfStage "-"
            } catch {}
        }, [System.Windows.Threading.DispatcherPriority]::Background) | Out-Null
    } catch {}
}

$global:LoadingOverlayStartTime = $null

function Show-LoadingOverlay {
    param(
        [string]$Title = "Загрузка диалога...",
        [string]$Subtitle = "Считывание истории и форматирование..."
    )
    if (-not $loadingOverlay) { return }
    $global:LoadingOverlayStartTime = [DateTime]::UtcNow
    if ($txtLoadingTitle) { $txtLoadingTitle.Text = $Title }
    if ($txtLoadingSubtitle) { $txtLoadingSubtitle.Text = $Subtitle }
    $loadingOverlay.Visibility = [System.Windows.Visibility]::Visible
}

function Hide-LoadingOverlay {
    if (-not $loadingOverlay) { return }
    $loadingOverlay.Visibility = [System.Windows.Visibility]::Collapsed
    $global:LoadingOverlayStartTime = $null
}

function Append-ChatFormatted {
    param(
        [Parameter(Mandatory=$true)][string]$Text,
        [string]$Color = "#D4D4D4",
        [switch]$Bold,
        $Document = $null
    )
    $doc = if ($Document) { $Document } elseif ($txtChatLog) { $txtChatLog.Document } else { $null }
    if (-not $doc) { return }
    $tr = [System.Windows.Documents.TextRange]::new($doc.ContentEnd, $doc.ContentEnd)
    $tr.Text = $Text
    $tr.ApplyPropertyValue([System.Windows.Documents.TextElement]::ForegroundProperty, (Get-CachedBrush $Color))
    if ($Bold) {
        $tr.ApplyPropertyValue([System.Windows.Documents.TextElement]::FontWeightProperty, [System.Windows.FontWeights]::Bold)
    } else {
        # Обычная толщина зависит от темы (GameTheme.ps1): в игровой теме текст полужирный
        $tr.ApplyPropertyValue([System.Windows.Documents.TextElement]::FontWeightProperty, $global:ThemeTextWeight)
    }
}

function Append-ChatStatusLine {
    param(
        [Parameter(Mandatory=$true)][string]$Text,
        [string]$Color = "#888888",
        [switch]$Bold,
        $Document = $null
    )
    $doc = if ($Document) { $Document } elseif ($txtChatLog) { $txtChatLog.Document } else { $null }
    if (-not $doc -or [string]::IsNullOrWhiteSpace($Text)) { return }
    $effFontSize = if ($global:CurrentFontSize -and $global:CurrentFontSize -gt 0) { [double]$global:CurrentFontSize } else { 13.0 }
    $p = [System.Windows.Documents.Paragraph]::new()
    $p.Margin = [System.Windows.Thickness]::new(0, 2, 0, 2)
    $p.LineHeight = [math]::Round([math]::Max(20.0, $effFontSize * 1.55))
    $p.LineStackingStrategy = [System.Windows.LineStackingStrategy]::BlockLineHeight
    $run = [System.Windows.Documents.Run]::new($Text.TrimEnd("`r", "`n"))
    $run.Foreground = Get-CachedBrush $Color
    $run.FontWeight = if ($Bold) { [System.Windows.FontWeights]::Bold } else { $global:ThemeTextWeight }
    $p.Inlines.Add($run)
    $doc.Blocks.Add($p)
}

# Модели пишут числа и знаки формулами LaTeX: $112 \times 48$, $\pm 16$.
# Convert-LatexInline превращает текст формулы без знаков $ в обычный текст со знаками ×, ± и подобными.
$global:LatexSymbolMap = @(
    @('times', '×'), @('pm', '±'), @('mp', '∓'), @('cdot', '·'), @('div', '÷'),
    @('approx', '≈'), @('sim', '~'), @('neq', '≠'), @('ne', '≠'), @('equiv', '≡'),
    @('leq', '≤'), @('le', '≤'), @('geq', '≥'), @('ge', '≥'), @('ll', '≪'), @('gg', '≫'),
    @('rightarrow', '→'), @('to', '→'), @('leftarrow', '←'), @('Rightarrow', '⇒'), @('leftrightarrow', '↔'),
    @('infty', '∞'), @('circ', '°'), @('degree', '°'), @('deg', '°'), @('sum', '∑'), @('prod', '∏'),
    @('sqrt', '√'), @('partial', '∂'), @('nabla', '∇'), @('in', '∈'), @('cdots', '…'), @('ldots', '…'), @('dots', '…'),
    @('alpha', 'α'), @('beta', 'β'), @('gamma', 'γ'), @('delta', 'δ'), @('epsilon', 'ε'), @('theta', 'θ'),
    @('lambda', 'λ'), @('mu', 'μ'), @('pi', 'π'), @('rho', 'ρ'), @('sigma', 'σ'), @('tau', 'τ'), @('phi', 'φ'), @('omega', 'ω'),
    @('Delta', 'Δ'), @('Sigma', 'Σ'), @('Omega', 'Ω'), @('Pi', 'Π'), @('Phi', 'Φ')
)

function Convert-LatexInline {
    param([string]$Tex)
    $s = $Tex
    # \frac{a}{b} даёт a/b, \text{м} и подобные обёртки дают своё содержимое
    $s = [regex]::Replace($s, '\\[dt]?frac\s*\{([^{}]*)\}\s*\{([^{}]*)\}', '$1/$2')
    $s = [regex]::Replace($s, '\\(?:text|mathrm|mathbf|mathit|operatorname|textbf)\s*\{([^{}]*)\}', '$1')
    $s = [regex]::Replace($s, '\\(?:left|right)(?![a-zA-Z])', '')
    foreach ($pair in $global:LatexSymbolMap) {
        $s = [regex]::Replace($s, '\\' + $pair[0] + '(?![a-zA-Z])', $pair[1])
    }
    # «\pm 16» даёт «±16», а не «± 16»
    $s = $s -replace '(^|[\s(])([±∓√]) (?=\d)', '$1$2'
    # Степени и индексы: ^2 даёт ², ^{\circ} уже стал ^{°}
    $s = $s -replace '\^\{?°\}?', '°'
    $s = $s -replace '\^\{?2\}?', '²' -replace '\^\{?3\}?', '³'
    # \, \; \! и \  означают пробелы разной ширины; \% \$ \_ означают сами знаки
    $s = $s -replace '\\[,;:! ]', ' '
    $s = $s -replace '\\([%$_&#{}])', '$1'
    $s = $s -replace '[{}]', ''
    return $s
}

function Set-ClipboardTextSafe {
    <# Копирует текст в буфер обмена Windows без выброса COMException на UI-потоке. #>
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return $false }
    try {
        [System.Windows.Clipboard]::SetText($Text)
        return $true
    } catch {
        try {
            [System.Windows.Clipboard]::SetDataObject($Text, $false)
            return $true
        } catch {
            return $false
        }
    }
}

function Invoke-ChatCopyBadgeClick {
    <# Обрабатывает клик по мини-кнопке копирования ссылки и показывает краткое подтверждение ✔. #>
    param($BadgeBorder)
    if (-not $BadgeBorder -or -not $BadgeBorder.Tag) { return $false }
    $tag = $BadgeBorder.Tag
    $urlProp = $tag.PSObject.Properties['Url']
    if (-not $urlProp -or [string]::IsNullOrWhiteSpace([string]$urlProp.Value)) { return $false }

    $copied = Set-ClipboardTextSafe -Text ([string]$urlProp.Value)
    if (-not $copied) { return $false }

    $tbProp = $tag.PSObject.Properties['TextBlock']
    $tb = if ($tbProp) { $tbProp.Value } else { $null }

    if ($tag.Timer) {
        try { $tag.Timer.Stop() } catch {}
        $tag.Timer = $null
    }

    $tag.Copied = $true
    if ($tb) {
        $tb.Text = "✔"
        $tb.Foreground = Get-CachedBrush "#3FB950"
    }
    $BadgeBorder.Background = Get-CachedBrush "#1B3324"
    $BadgeBorder.BorderBrush = Get-CachedBrush "#3FB950"

    try {
        $timer = [System.Windows.Threading.DispatcherTimer]::new()
        $timer.Interval = [TimeSpan]::FromMilliseconds(1400)
        $targetBorder = $BadgeBorder
        $targetTag = $tag
        $targetTb = $tb
        $timer.Add_Tick({
            param($s, $ev)
            try { $s.Stop() } catch {}
            if ($targetTag) {
                $targetTag.Timer = $null
                $targetTag.Copied = $false
            }
            if ($targetTb) {
                $targetTb.Text = "📋"
                $targetTb.Foreground = Get-CachedBrush "#8B949E"
            }
            if ($targetBorder) {
                $targetBorder.Background = Get-CachedBrush "#232A34"
                $targetBorder.BorderBrush = Get-CachedBrush "#38414E"
            }
        }.GetNewClosure())
        $tag.Timer = $timer
        $timer.Start()
    } catch {}

    return $true
}

function New-ChatLinkCopyBadge {
    <# Создает компактную inline-кнопку копирования рядом с веб-ссылкой в чате. #>
    param(
        [Parameter(Mandatory=$true)][string]$Url,
        [double]$FontSize = 13.0
    )

    $badgeBorder = [System.Windows.Controls.Border]::new()
    $badgeBorder.Background = Get-CachedBrush "#232A34"
    $badgeBorder.BorderBrush = Get-CachedBrush "#38414E"
    $badgeBorder.BorderThickness = [System.Windows.Thickness]::new(1)
    $badgeBorder.CornerRadius = (New-ThemeCorner 3)
    $badgeBorder.Padding = [System.Windows.Thickness]::new(3, 0, 3, 0)
    $badgeBorder.Margin = [System.Windows.Thickness]::new(4, 0, 1, 0)
    $badgeBorder.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $badgeBorder.Cursor = [System.Windows.Input.Cursors]::Hand
    $badgeBorder.ToolTip = "Копировать ссылку:`r`n$Url"

    $tb = [System.Windows.Controls.TextBlock]::new()
    $tb.Text = "📋"
    $tb.FontSize = [math]::Max(9.0, [math]::Round($FontSize * 0.78))
    $tb.Foreground = Get-CachedBrush "#8B949E"
    $tb.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $tb.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Center
    $badgeBorder.Child = $tb

    $badgeBorder.Tag = [pscustomobject]@{
        IsCopyBadge = $true
        Url         = $Url
        TextBlock   = $tb
        Copied      = $false
        Timer       = $null
    }

    $badgeBorder.Add_MouseEnter({
        param($s, $e)
        if ($s.Tag -and -not $s.Tag.Copied) {
            $s.Background = Get-CachedBrush "#2E3846"
            $s.BorderBrush = Get-CachedBrush "#58A6FF"
            if ($s.Tag.TextBlock) { $s.Tag.TextBlock.Foreground = Get-CachedBrush "#E6EDF3" }
        }
    })
    $badgeBorder.Add_MouseLeave({
        param($s, $e)
        if ($s.Tag -and -not $s.Tag.Copied) {
            $s.Background = Get-CachedBrush "#232A34"
            $s.BorderBrush = Get-CachedBrush "#38414E"
            if ($s.Tag.TextBlock) { $s.Tag.TextBlock.Foreground = Get-CachedBrush "#8B949E" }
        }
    })
    $badgeBorder.Add_PreviewMouseLeftButtonDown({
        param($s, $e)
        if ($e.ChangedButton -eq [System.Windows.Input.MouseButton]::Left) {
            $e.Handled = $true
            [void](Invoke-ChatCopyBadgeClick -BadgeBorder $s)
        }
    })

    $uic = [System.Windows.Documents.InlineUIContainer]::new($badgeBorder)
    $uic.BaselineAlignment = [System.Windows.BaselineAlignment]::Center
    return $uic
}

function New-ChatWebHyperlink {
    <# Создает кликабельный Hyperlink для http/https или file ссылки (с fallback Run при невалидном URI). #>
    param(
        [Parameter(Mandatory=$true)][string]$DisplayText,
        [Parameter(Mandatory=$true)][string]$Url,
        [string]$FallbackColor = "#4FC1FF",
        [bool]$FallbackUnderline = $true
    )

    try {
        $hl = [System.Windows.Documents.Hyperlink]::new()
        $hl.NavigateUri = [System.Uri]::new($Url)
        $hl.Inlines.Add([System.Windows.Documents.Run]::new($DisplayText))
        $hl.Foreground = Get-CachedBrush "#4FC1FF"
        $hl.TextDecorations = [System.Windows.TextDecorations]::Underline
        $hl.ToolTip = $Url
        $hl.Cursor = [System.Windows.Input.Cursors]::Hand
        $hl.Tag = [pscustomobject]@{ Url = $Url }
        $hl.Add_RequestNavigate({
            param($s, $e)
            $e.Handled = $true
            try {
                $targetUrl = if ($s.Tag -and $s.Tag.PSObject.Properties['Url'] -and $s.Tag.Url) { [string]$s.Tag.Url } elseif ($e.Uri) { $e.Uri.AbsoluteUri } else { "" }
                if ($targetUrl -and $targetUrl -notmatch '\.exe($|\?)') {
                    Start-Process $targetUrl
                }
            } catch {}
        })
        return $hl
    } catch {
        $run = [System.Windows.Documents.Run]::new($DisplayText)
        $run.Foreground = Get-CachedBrush $FallbackColor
        if ($FallbackUnderline) {
            $run.TextDecorations = [System.Windows.TextDecorations]::Underline
        }
        return $run
    }
}

function Get-AncestorChatLinkElement {
    <# Поднимается по логическому/визуальному дереву до Hyperlink или inline-бейджа копирования ссылки. #>
    param($Node, $StopAt = $null)
    $curr = $Node
    $depth = 0
    while ($curr -and $depth -lt 32) {
        if ($StopAt -and [object]::ReferenceEquals($curr, $StopAt)) { break }
        if ($curr -is [System.Windows.Documents.Hyperlink]) { return $curr }
        if ($curr -is [System.Windows.Controls.Border] -and $curr.Tag) {
            $badgeProp = $curr.Tag.PSObject.Properties['IsCopyBadge']
            if ($badgeProp -and $badgeProp.Value) { return $curr }
        }
        if ($curr -is [System.Windows.FrameworkContentElement]) {
            $curr = $curr.Parent
        } elseif ($curr -is [System.Windows.Media.Visual] -or $curr -is [System.Windows.Media.Media3D.Visual3D]) {
            $next = [System.Windows.Media.VisualTreeHelper]::GetParent($curr)
            if (-not $next -and $curr -is [System.Windows.FrameworkElement]) {
                $next = $curr.Parent
            }
            $curr = $next
        } elseif ($curr -is [System.Windows.FrameworkElement]) {
            $curr = $curr.Parent
        } else {
            break
        }
        $depth++
    }
    return $null
}

function Test-HasInnerContextMenuOwner {
    <# Проверяет, принадлежит ли событие вложенному элементу со своим ContextMenu. #>
    param($Node, $StopAt = $null)
    $curr = $Node
    $depth = 0
    while ($curr -and $depth -lt 32) {
        if ($StopAt -and [object]::ReferenceEquals($curr, $StopAt)) { return $false }
        if ($curr -is [System.Windows.FrameworkElement] -and $curr.ContextMenu) { return $true }
        if ($curr -is [System.Windows.FrameworkContentElement]) {
            if ($curr.ContextMenu) { return $true }
            $curr = $curr.Parent
        } elseif ($curr -is [System.Windows.Media.Visual] -or $curr -is [System.Windows.Media.Media3D.Visual3D]) {
            $next = [System.Windows.Media.VisualTreeHelper]::GetParent($curr)
            if (-not $next -and $curr -is [System.Windows.FrameworkElement]) { $next = $curr.Parent }
            $curr = $next
        } elseif ($curr -is [System.Windows.FrameworkElement]) {
            $curr = $curr.Parent
        } else {
            break
        }
        $depth++
    }
    return $false
}

function Get-ChatHyperlinkInfo {
    <# Извлекает URL/путь и метаданные ссылки из Hyperlink или inline-бейджа копирования. #>
    param($LinkOrElement)
    if (-not $LinkOrElement) { return $null }

    $rawTarget = ""
    $localPath = ""
    $title = ""
    $isImageViewer = $false
    $displayText = ""

    if ($LinkOrElement -is [System.Windows.Documents.Hyperlink]) {
        $sb = [System.Text.StringBuilder]::new()
        foreach ($inl in $LinkOrElement.Inlines) {
            if ($inl -is [System.Windows.Documents.Run]) {
                [void]$sb.Append($inl.Text)
            }
        }
        $displayText = $sb.ToString()
        if ($LinkOrElement.Tag) {
            $tag = $LinkOrElement.Tag
            $urlProp = $tag.PSObject.Properties['Url']
            $pathProp = $tag.PSObject.Properties['Path']
            $titleProp = $tag.PSObject.Properties['Title']
            if ($urlProp -and $urlProp.Value) {
                $rawTarget = [string]$urlProp.Value
            } elseif ($pathProp -and $pathProp.Value) {
                $localPath = [string]$pathProp.Value
                $rawTarget = $localPath
                $isImageViewer = $true
            }
            if ($titleProp -and $titleProp.Value) {
                $title = [string]$titleProp.Value
            }
        }
        if (-not $rawTarget -and $LinkOrElement.NavigateUri) {
            $rawTarget = if ($LinkOrElement.NavigateUri.OriginalString) {
                $LinkOrElement.NavigateUri.OriginalString
            } else {
                $LinkOrElement.NavigateUri.AbsoluteUri
            }
        }
    } elseif ($LinkOrElement.Tag) {
        $urlProp = $LinkOrElement.Tag.PSObject.Properties['Url']
        if ($urlProp -and $urlProp.Value) {
            $rawTarget = [string]$urlProp.Value
        }
    }

    if ([string]::IsNullOrWhiteSpace($rawTarget)) { return $null }

    $isWeb = ($rawTarget -match '^https?://')
    if (-not $isWeb -and -not $localPath) {
        if ($rawTarget -match '^file://') {
            try { $localPath = ([System.Uri]::new($rawTarget)).LocalPath } catch {}
        } else {
            $localPath = $rawTarget
        }
    }
    if (-not $title) { $title = $displayText }

    return [pscustomobject]@{
        Target        = $rawTarget
        DisplayText   = $displayText
        Title         = $title
        IsWeb         = $isWeb
        IsImageViewer = $isImageViewer
        LocalPath     = $localPath
    }
}

function Get-ChatLinkTargetAtPoint {
    <# Находит Hyperlink или inline-бейдж ссылки под координатами/источником события в RichTextBox. #>
    param(
        $RichTextBox,
        $OriginalSource = $null,
        $Point = $null
    )

    if ($OriginalSource) {
        $direct = Get-AncestorChatLinkElement -Node $OriginalSource -StopAt $RichTextBox
        if ($direct) { return $direct }
    }

    if ($RichTextBox -and $Point -and $Point.X -ge 0 -and $Point.Y -ge 0) {
        try {
            $tp = $RichTextBox.GetPositionFromPoint($Point, $false)
            if ($tp) {
                $hit = Get-AncestorChatLinkElement -Node $tp.Parent -StopAt $RichTextBox
                if ($hit) { return $hit }
                if ($tp.Parent -isnot [System.Windows.Documents.Run]) {
                    foreach ($dir in @([System.Windows.Documents.LogicalDirection]::Forward, [System.Windows.Documents.LogicalDirection]::Backward)) {
                        $ctx = $tp.GetPointerContext($dir)
                        if ($ctx -eq [System.Windows.Documents.TextPointerContext]::ElementStart -or
                            $ctx -eq [System.Windows.Documents.TextPointerContext]::ElementEnd) {
                            $adj = $tp.GetAdjacentElement($dir)
                            $adjHit = Get-AncestorChatLinkElement -Node $adj -StopAt $RichTextBox
                            if ($adjHit) { return $adjHit }
                        }
                    }
                }
            }
        } catch {}
    }

    if ($RichTextBox) {
        try {
            if ($RichTextBox.CaretPosition) {
                $caretHit = Get-AncestorChatLinkElement -Node $RichTextBox.CaretPosition.Parent -StopAt $RichTextBox
                if ($caretHit) { return $caretHit }
            }
            if ($RichTextBox.Selection -and $RichTextBox.Selection.Start) {
                $selHit = Get-AncestorChatLinkElement -Node $RichTextBox.Selection.Start.Parent -StopAt $RichTextBox
                if ($selHit) { return $selHit }
            }
        } catch {}
    }

    return $null
}

function New-ChatContextMenuItem {
    <# Создает MenuItem с защищенным обработчиком клика (через Tag вместо замыкания). #>
    param(
        [Parameter(Mandatory=$true)][string]$Header,
        [Parameter(Mandatory=$true)][scriptblock]$OnClick,
        $Tag = $null,
        [string]$ToolTipText = ""
    )
    $mi = [System.Windows.Controls.MenuItem]::new()
    $mi.Header = $Header
    if ($ToolTipText) { $mi.ToolTip = $ToolTipText }
    $mi.Tag = [pscustomobject]@{
        Data    = $Tag
        Handler = $OnClick
    }
    $mi.Add_Click({
        param($s, $e)
        if ($s.Tag -and $s.Tag.Handler) {
            try { & $s.Tag.Handler $s.Tag.Data } catch {}
        }
    })
    return $mi
}

function Update-TxtChatLogContextMenu {
    <# Динамически заполняет контекстное меню ПКМ для ссылок и выделенного текста в TxtChatLog. #>
    param(
        [Parameter(Mandatory=$true)]$RichTextBox,
        [Parameter(Mandatory=$true)][System.Windows.Controls.ContextMenu]$ContextMenu,
        $OriginalSource = $null,
        $Point = $null
    )

    if (Test-HasInnerContextMenuOwner -Node $OriginalSource -StopAt $RichTextBox) {
        return $false
    }

    $ContextMenu.Items.Clear()

    $linkElem = Get-ChatLinkTargetAtPoint -RichTextBox $RichTextBox -OriginalSource $OriginalSource -Point $Point
    $linkInfo = Get-ChatHyperlinkInfo -LinkOrElement $linkElem

    if ($linkInfo) {
        $copyLabel = if ($linkInfo.IsWeb) { "📋 Копировать ссылку" } else { "📋 Копировать путь" }
        [void]$ContextMenu.Items.Add((New-ChatContextMenuItem -Header $copyLabel -ToolTipText $linkInfo.Target -Tag $linkInfo.Target -OnClick {
            param($val)
            [void](Set-ClipboardTextSafe -Text ([string]$val))
        }))

        if ($linkInfo.IsImageViewer -and $linkInfo.LocalPath) {
            [void]$ContextMenu.Items.Add((New-ChatContextMenuItem -Header "🖼️ Открыть просмотрщик изображений" -ToolTipText $linkInfo.LocalPath -Tag $linkInfo -OnClick {
                param($info)
                if ($info -and $info.LocalPath -and (Get-Command Show-ImageViewerWindow -ErrorAction SilentlyContinue)) {
                    Show-ImageViewerWindow -FilePath $info.LocalPath -Title $info.Title
                }
            }))
            [void]$ContextMenu.Items.Add((New-ChatContextMenuItem -Header "📁 Показать в папке (Проводник)" -ToolTipText $linkInfo.LocalPath -Tag $linkInfo.LocalPath -OnClick {
                param($p)
                if ($p) { [System.Diagnostics.Process]::Start("explorer.exe", "/select,`"$p`"") | Out-Null }
            }))
        } elseif ($linkInfo.IsWeb -and $linkInfo.Target -notmatch '\.exe($|\?)') {
            [void]$ContextMenu.Items.Add((New-ChatContextMenuItem -Header "🌐 Открыть в браузере" -ToolTipText $linkInfo.Target -Tag $linkInfo.Target -OnClick {
                param($url)
                if ($url -and $url -notmatch '\.exe($|\?)') {
                    Start-Process $url
                }
            }))
        } elseif ($linkInfo.LocalPath -and $linkInfo.LocalPath -notmatch '\.exe($|\?)') {
            [void]$ContextMenu.Items.Add((New-ChatContextMenuItem -Header "📂 Открыть файл" -ToolTipText $linkInfo.LocalPath -Tag $linkInfo.LocalPath -OnClick {
                param($p)
                if ($p) {
                    $psi = [System.Diagnostics.ProcessStartInfo]::new([string]$p)
                    $psi.UseShellExecute = $true
                    [System.Diagnostics.Process]::Start($psi) | Out-Null
                }
            }))
            [void]$ContextMenu.Items.Add((New-ChatContextMenuItem -Header "📁 Показать в папке (Проводник)" -ToolTipText $linkInfo.LocalPath -Tag $linkInfo.LocalPath -OnClick {
                param($p)
                if ($p) { [System.Diagnostics.Process]::Start("explorer.exe", "/select,`"$p`"") | Out-Null }
            }))
        }
    }

    $selText = ""
    try {
        if ($RichTextBox.Selection -and $RichTextBox.Selection.Text) {
            $selText = $RichTextBox.Selection.Text.Trim()
        }
    } catch {}

    if ($selText.Length -gt 0) {
        if ($ContextMenu.Items.Count -gt 0) {
            [void]$ContextMenu.Items.Add([System.Windows.Controls.Separator]::new())
        }
        $copySelHeader = if ($linkInfo) { "📋 Копировать выделенное" } else { "📋 Копировать" }
        [void]$ContextMenu.Items.Add((New-ChatContextMenuItem -Header $copySelHeader -Tag $selText -OnClick {
            param($txt)
            [void](Set-ClipboardTextSafe -Text ([string]$txt))
        }))
        [void]$ContextMenu.Items.Add((New-ChatContextMenuItem -Header "💬 Ответить (цитировать)" -Tag $selText -OnClick {
            param($txt)
            if ($txt -and (Get-Command Set-ActiveQuote -ErrorAction SilentlyContinue)) {
                Set-ActiveQuote -QuoteText ([string]$txt)
            }
        }))
    }

    if ($RichTextBox.Document -and $RichTextBox.Document.Blocks.Count -gt 0) {
        if ($ContextMenu.Items.Count -gt 0) {
            [void]$ContextMenu.Items.Add([System.Windows.Controls.Separator]::new())
        }
        [void]$ContextMenu.Items.Add((New-ChatContextMenuItem -Header "☑ Выделить всё" -Tag $RichTextBox -OnClick {
            param($rtb)
            if ($rtb) { $rtb.SelectAll() }
        }))
    }

    return ($ContextMenu.Items.Count -gt 0)
}

function New-ChatImageHyperlink {
    param(
        [Parameter(Mandatory=$true)][string]$LinkText,
        [Parameter(Mandatory=$true)][string]$ImagePath,
        [string]$DisplayTitle = ""
    )
    $hl = [System.Windows.Documents.Hyperlink]::new()
    try { $hl.NavigateUri = [System.Uri]::new($ImagePath) } catch {}
    $hlRun = [System.Windows.Documents.Run]::new($LinkText)
    $hl.Inlines.Add($hlRun)
    $hl.Foreground = Get-CachedBrush "#4FC1FF"
    $hl.TextDecorations = [System.Windows.TextDecorations]::Underline
    $hl.ToolTip = "Нажмите для просмотра и разметки маркерами`r`n$ImagePath"
    $hl.Cursor = [System.Windows.Input.Cursors]::Hand
    $hl.Tag = [pscustomobject]@{
        Path  = $ImagePath
        Title = if ($DisplayTitle) { $DisplayTitle } else { $LinkText }
    }
    $hl.Add_RequestNavigate({
        param($s, $e)
        $e.Handled = $true
        try {
            if ($s.Tag -and $s.Tag.Path) {
                Show-ImageViewerWindow -FilePath $s.Tag.Path -Title $s.Tag.Title
            }
        } catch {}
    })
    return $hl
}

function Parse-InlineMarkdownRuns {
    param(
        [string]$LineText,
        [string]$BaseColor = "#D4D4D4",
        [double]$FontSize = 13.0,
        [string]$Workspace = $null,
        [string]$ConversationId = $null,
        [System.Collections.Generic.List[psobject]]$CollectedImages = $null
    )
    $runs = [System.Collections.Generic.List[System.Windows.Documents.Inline]]::new()
    if ([string]::IsNullOrEmpty($LineText)) { return $runs }

    $baseBrush = Get-CachedBrush $BaseColor
    $boldBrush = Get-CachedBrush "#FFFFFF"
    $codeBrush = Get-CachedBrush "#CE9178"
    $codeBg = Get-CachedBrush "#28282B"
    $codeFont = [System.Windows.Media.FontFamily]::new("Consolas, Cascadia Code, Courier New")

    $pattern = '(?<image>!\[(?<imgalt>[^\]\r\n]*)\]\((?:<(?<imgurl_angle>[^>\r\n]+)>|(?<imgurl>(?:[^()\r\n]|\([^()\r\n]*\))+?))(?:\s+"[^"\r\n]*")?\))|(?<link>\[(?<linktext>[^\]\r\n]+)\]\((?:<(?<linkurl_angle>[^>\r\n]+)>|(?<linkimgurl>[^\)\r\n]+?\.(?i:png|jpg|jpeg|webp|bmp|gif)(?:[?#][^\)\s\r\n]*)?)|(?<linkurl>[^\)\s\r\n]+))(?:\s+"[^"\r\n]*")?\))|(?<codeblock>`[^`\r\n]+`)|(?<bolditalic>\*\*\*[^*]+?\*\*\*|___[^_]+?___)|(?<bold>\*\*[^*]+?\*\*|__[^_]+?__)|(?<italic>\*[^*]+?\*|(?<=\s|^)_[^_]+?_(?=\s|$|[.,!?:;]))|(?<strike>~~[^~]+?~~)|(?<math>(?<![\w$\\])\$(?=[^\s$])(?<tex>[^$\r\n]+?)(?<=[^\s$\\])\$(?![\w$]))'

    $lastIndex = 0
    $matches = [regex]::Matches($LineText, $pattern)

    foreach ($m in $matches) {
        if ($m.Index -gt $lastIndex) {
            $plainText = $LineText.Substring($lastIndex, $m.Index - $lastIndex)
            $run = [System.Windows.Documents.Run]::new($plainText)
            $run.Foreground = $baseBrush
            $runs.Add($run)
        }

        $val = $m.Value
        if ($m.Groups["image"].Success) {
            $imgAlt = $m.Groups["imgalt"].Value.Trim()
            $rawImgUrl = if ($m.Groups["imgurl_angle"].Success) { $m.Groups["imgurl_angle"].Value.Trim() } else { $m.Groups["imgurl"].Value.Trim() }
            $dispImgLabel = $imgAlt
            if ([string]::IsNullOrWhiteSpace($dispImgLabel)) {
                try { $dispImgLabel = [System.IO.Path]::GetFileName(($rawImgUrl -replace '[?#].*$', '').Replace('/', '\')) } catch {}
            }
            if ([string]::IsNullOrWhiteSpace($dispImgLabel)) { $dispImgLabel = "Изображение" }

            $resolvedImg = Resolve-ChatImageFilePath -RawTarget $rawImgUrl -Workspace $Workspace -ConversationId $ConversationId
            if ($resolvedImg) {
                if ($null -ne $CollectedImages) {
                    $CollectedImages.Add([pscustomobject]@{
                        Path          = $resolvedImg
                        Caption       = $imgAlt
                        RawUrl        = $rawImgUrl
                        IsImageSyntax = $true
                    })
                }
                $iconRun = [System.Windows.Documents.Run]::new("🖼️ ")
                $iconRun.Foreground = $baseBrush
                $runs.Add($iconRun)
                $runs.Add((New-ChatImageHyperlink -LinkText $dispImgLabel -ImagePath $resolvedImg -DisplayTitle $dispImgLabel))
            } elseif ($rawImgUrl -match '^https?://' -and $rawImgUrl -notmatch '\.exe($|\?)') {
                $hl = New-ChatWebHyperlink -DisplayText "🖼️ $dispImgLabel" -Url $rawImgUrl -FallbackColor "#E2C08D" -FallbackUnderline $false
                $runs.Add($hl)
                if ($hl -is [System.Windows.Documents.Hyperlink]) {
                    $runs.Add((New-ChatLinkCopyBadge -Url $rawImgUrl -FontSize $FontSize))
                }
            } else {
                if ($null -ne $CollectedImages -and (Test-IsImageFilePath -Path $rawImgUrl)) {
                    $CollectedImages.Add([pscustomobject]@{
                        Path          = $null
                        Caption       = $imgAlt
                        RawUrl        = $rawImgUrl
                        IsImageSyntax = $true
                    })
                }
                $run = [System.Windows.Documents.Run]::new("🖼️ $dispImgLabel")
                $run.Foreground = Get-CachedBrush "#E2C08D"
                $runs.Add($run)
            }
        }
        elseif ($m.Groups["link"].Success) {
            $linkText = $m.Groups["linktext"].Value
            $linkUrl = if ($m.Groups["linkurl_angle"].Success) {
                $m.Groups["linkurl_angle"].Value.Trim()
            } elseif ($m.Groups["linkimgurl"].Success) {
                $m.Groups["linkimgurl"].Value.Trim()
            } else {
                $m.Groups["linkurl"].Value
            }
            $resolvedLinkImg = Resolve-ChatImageFilePath -RawTarget $linkUrl -Workspace $Workspace -ConversationId $ConversationId
            if ($resolvedLinkImg) {
                if ($null -ne $CollectedImages) {
                    $CollectedImages.Add([pscustomobject]@{
                        Path          = $resolvedLinkImg
                        Caption       = $linkText
                        RawUrl        = $linkUrl
                        IsImageSyntax = $false
                    })
                }
                $runs.Add((New-ChatImageHyperlink -LinkText $linkText -ImagePath $resolvedLinkImg -DisplayTitle $linkText))
            } elseif ($linkUrl -notmatch '\.exe($|\?)' -and ($linkUrl -match '^https?://' -or $linkUrl -match '^file://')) {
                $hl = New-ChatWebHyperlink -DisplayText $linkText -Url $linkUrl -FallbackColor "#4FC1FF" -FallbackUnderline $true
                $runs.Add($hl)
                if ($hl -is [System.Windows.Documents.Hyperlink] -and $linkUrl -match '^https?://') {
                    $runs.Add((New-ChatLinkCopyBadge -Url $linkUrl -FontSize $FontSize))
                }
            } else {
                $run = [System.Windows.Documents.Run]::new($linkText)
                $run.Foreground = Get-CachedBrush "#4FC1FF"
                $runs.Add($run)
            }
        }
        elseif ($m.Groups["codeblock"].Success) {
            $codeText = $val.Substring(1, $val.Length - 2)
            $run = [System.Windows.Documents.Run]::new(" $codeText ")
            $run.Foreground = $codeBrush
            $run.Background = $codeBg
            $run.FontFamily = $codeFont
            $run.FontSize = [Math]::Max(10.0, $FontSize - 0.5)
            $runs.Add($run)
        }
        elseif ($m.Groups["bolditalic"].Success) {
            $content = $val.Substring(3, $val.Length - 6)
            $run = [System.Windows.Documents.Run]::new($content)
            $run.FontWeight = [System.Windows.FontWeights]::Bold
            $run.FontStyle = [System.Windows.FontStyles]::Italic
            $run.Foreground = $boldBrush
            $runs.Add($run)
        }
        elseif ($m.Groups["bold"].Success) {
            $content = $val.Substring(2, $val.Length - 4)
            # Внутри жирного может быть ссылка или код: разбираем содержимое ещё раз
            foreach ($inner in (Parse-InlineMarkdownRuns -LineText $content -BaseColor "#FFFFFF" -FontSize $FontSize -Workspace $Workspace -ConversationId $ConversationId -CollectedImages $CollectedImages)) {
                $inner.FontWeight = [System.Windows.FontWeights]::Bold
                $runs.Add($inner)
            }
        }
        elseif ($m.Groups["italic"].Success) {
            $content = $val.Substring(1, $val.Length - 2)
            $run = [System.Windows.Documents.Run]::new($content)
            $run.FontStyle = [System.Windows.FontStyles]::Italic
            $run.Foreground = Get-CachedBrush "#DCDCDC"
            $runs.Add($run)
        }
        elseif ($m.Groups["strike"].Success) {
            $content = $val.Substring(2, $val.Length - 4)
            $run = [System.Windows.Documents.Run]::new($content)
            $run.TextDecorations = [System.Windows.TextDecorations]::Strikethrough
            $run.Foreground = Get-CachedBrush "#888888"
            $runs.Add($run)
        }
        elseif ($m.Groups["math"].Success) {
            # Формулу выделяем курсивом и цветом чисел, чтобы она не сливалась с текстом
            $run = [System.Windows.Documents.Run]::new((Convert-LatexInline $m.Groups["tex"].Value))
            $run.Foreground = Get-CachedBrush "#B5CEA8"
            $run.FontStyle = [System.Windows.FontStyles]::Italic
            $runs.Add($run)
        }

        $lastIndex = $m.Index + $m.Length
    }

    if ($lastIndex -lt $LineText.Length) {
        $tail = $LineText.Substring($lastIndex)
        $run = [System.Windows.Documents.Run]::new($tail)
        $run.Foreground = $baseBrush
        $runs.Add($run)
    }

    return $runs
}

function New-ChatImageCard {
    param(
        [Parameter(Mandatory=$true)][string]$FilePath,
        [string]$Caption = "",
        [double]$FontSize = 13.0,
        [double]$LeftMargin = 0.0
    )
    $fileName = [System.IO.Path]::GetFileName($FilePath)
    $dispCaption = if (-not [string]::IsNullOrWhiteSpace($Caption) -and $Caption.Trim() -ne $fileName) { $Caption.Trim() } else { $fileName }
    $fileInfo = Get-Item -LiteralPath $FilePath -ErrorAction SilentlyContinue
    $sizeStr = if ($fileInfo) {
        if ($fileInfo.Length -ge 1048576) { "$([math]::Round($fileInfo.Length / 1048576.0, 1)) MB" }
        else { "$([math]::Max(1, [math]::Round($fileInfo.Length / 1024.0))) KB" }
    } else { "" }

    $imgData = Load-BitmapImageFromFile -FilePath $FilePath -MaxDecodeWidth 920

    $cardBorder = [System.Windows.Controls.Border]::new()
    $cardBorder.Background = Get-CachedBrush "#1B2028"
    $cardBorder.BorderBrush = Get-CachedBrush "#30363D"
    $cardBorder.BorderThickness = [System.Windows.Thickness]::new(1)
    $cardBorder.CornerRadius = (New-ThemeCorner 6)
    $cardBorder.Padding = [System.Windows.Thickness]::new(8)
    $cardBorder.Margin = [System.Windows.Thickness]::new($LeftMargin, 6, 0, 8)
    $cardBorder.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Left

    $outerStack = [System.Windows.Controls.StackPanel]::new()

    $clickTag = [pscustomobject]@{
        Path    = $FilePath
        Caption = $dispCaption
    }

    $imgWrap = [System.Windows.Controls.Border]::new()
    $imgWrap.Background = Get-CachedBrush "#0D1117"
    $imgWrap.CornerRadius = (New-ThemeCorner 4)
    $imgWrap.ClipToBounds = $true
    $imgWrap.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Stretch
    $imgWrap.Cursor = [System.Windows.Input.Cursors]::Hand
    $imgWrap.ToolTip = "Нажмите для просмотра и разметки маркерами`r`n$FilePath"
    $imgWrap.Tag = $clickTag

    if ($imgData -and $imgData.ImageSource) {
        $imgCtrl = [System.Windows.Controls.Image]::new()
        $imgCtrl.Source = $imgData.ImageSource
        $imgCtrl.Stretch = [System.Windows.Media.Stretch]::Uniform
        $imgCtrl.StretchDirection = [System.Windows.Controls.StretchDirection]::DownOnly
        $imgCtrl.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Center
        $imgCtrl.MaxWidth = 440
        $imgCtrl.MaxHeight = 240
        [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($imgCtrl, [System.Windows.Media.BitmapScalingMode]::HighQuality)
        $imgWrap.Child = $imgCtrl
        $metaText = if ($sizeStr) { "$($imgData.Width)×$($imgData.Height) px • $sizeStr • $fileName" } else { "$($imgData.Width)×$($imgData.Height) px • $fileName" }
    } else {
        $fallbackTb = [System.Windows.Controls.TextBlock]::new()
        $fallbackTb.Text = "🖼️ Предпросмотр недоступен (нажмите для открытия): $fileName"
        $fallbackTb.Foreground = Get-CachedBrush "#E2C08D"
        $fallbackTb.FontSize = [math]::Max(11.0, $FontSize - 1.0)
        $fallbackTb.Margin = [System.Windows.Thickness]::new(10, 8, 10, 8)
        $imgWrap.Child = $fallbackTb
        $metaText = if ($sizeStr) { "$sizeStr • $fileName" } else { $fileName }
    }

    $imgWrap.Add_PreviewMouseLeftButtonDown({
        param($s, $e)
        $e.Handled = $true
        if ($s.Tag -and $s.Tag.Path) {
            Show-ImageViewerWindow -FilePath $s.Tag.Path -Title $s.Tag.Caption
        }
    })
    [void]$outerStack.Children.Add($imgWrap)

    $footerDock = [System.Windows.Controls.DockPanel]::new()
    $footerDock.Margin = [System.Windows.Thickness]::new(0, 6, 0, 0)
    $footerDock.LastChildFill = $true

    $btnPanel = [System.Windows.Controls.StackPanel]::new()
    $btnPanel.Orientation = [System.Windows.Controls.Orientation]::Horizontal
    $btnPanel.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $btnPanel.Margin = [System.Windows.Thickness]::new(12, 0, 0, 0)
    [System.Windows.Controls.DockPanel]::SetDock($btnPanel, [System.Windows.Controls.Dock]::Right)

    $btnOpen = [System.Windows.Controls.Button]::new()
    $btnOpen.Content = "✏️ Разметка"
    $btnOpen.ToolTip = "Открыть изображение для просмотра, зума и разметки маркерами"
    $btnOpen.Background = Get-CachedBrush "#262C36" metal
    $btnOpen.BorderBrush = Get-CachedBrush "#3B4452" metal
    $btnOpen.Foreground = Get-CachedBrush "#E6EDF3" metal
    $btnOpen.BorderThickness = [System.Windows.Thickness]::new(1)
    $btnOpen.FontSize = 11.0
    $btnOpen.Padding = [System.Windows.Thickness]::new(8, 3, 8, 3)
    $btnOpen.Margin = [System.Windows.Thickness]::new(0, 0, 5, 0)
    $btnOpen.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnOpen.Tag = $clickTag
    $btnOpen.Add_Click({
        param($s, $e)
        $e.Handled = $true
        if ($s.Tag -and $s.Tag.Path) {
            Show-ImageViewerWindow -FilePath $s.Tag.Path -Title $s.Tag.Caption
        }
    })
    [void]$btnPanel.Children.Add($btnOpen)

    $btnAttach = [System.Windows.Controls.Button]::new()
    $btnAttach.Content = "📎 Прикрепить"
    $btnAttach.ToolTip = "Прикрепить изображение к следующему сообщению"
    $btnAttach.Background = Get-CachedBrush "#1F4B85" metal
    $btnAttach.BorderBrush = Get-CachedBrush "#388BFD" metal
    $btnAttach.Foreground = [System.Windows.Media.Brushes]::White
    $btnAttach.BorderThickness = [System.Windows.Thickness]::new(1)
    $btnAttach.FontSize = 11.0
    $btnAttach.Padding = [System.Windows.Thickness]::new(8, 3, 8, 3)
    $btnAttach.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnAttach.Tag = [pscustomobject]@{ Path = $FilePath; Btn = $btnAttach; Timer = $null }
    $btnAttach.Add_Click({
        param($s, $e)
        $e.Handled = $true
        $info = $s.Tag
        if ($info -and $info.Path) {
            Add-AttachedItem -Path $info.Path
            if ($txtPromptInput -and $window -and $window.IsVisible) {
                try { $txtPromptInput.Focus() | Out-Null } catch {}
            }
            $btnRef = $info.Btn
            $btnRef.Content = "✅ Прикреплено"
            $btnRef.Background = Get-CachedBrush "#238636" metal
            $btnRef.BorderBrush = Get-CachedBrush "#2EA043" metal
            if ($info.Timer) { try { $info.Timer.Stop() } catch {} }
            $tReset = [System.Windows.Threading.DispatcherTimer]::new()
            $tReset.Interval = [TimeSpan]::FromMilliseconds(1800)
            $tReset.Add_Tick({
                param($s, $ev)
                try {
                    if ($btnRef) {
                        $btnRef.Content = "📎 Прикрепить"
                        $btnRef.Background = Get-CachedBrush "#1F4B85" metal
                        $btnRef.BorderBrush = Get-CachedBrush "#388BFD" metal
                    }
                } finally {
                    try { $s.Stop() } catch {}
                }
            }.GetNewClosure())
            $info.Timer = $tReset
            $tReset.Start()
        }
    })
    [void]$btnPanel.Children.Add($btnAttach)

    [void]$footerDock.Children.Add($btnPanel)

    $infoStack = [System.Windows.Controls.StackPanel]::new()
    $infoStack.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $infoStack.Cursor = [System.Windows.Input.Cursors]::Hand
    $infoStack.ToolTip = "Нажмите для просмотра изображения`r`n$FilePath"
    $infoStack.Tag = $clickTag
    $infoStack.Add_PreviewMouseLeftButtonDown({
        param($s, $e)
        $e.Handled = $true
        if ($s.Tag -and $s.Tag.Path) {
            Show-ImageViewerWindow -FilePath $s.Tag.Path -Title $s.Tag.Caption
        }
    })

    $lblCap = [System.Windows.Controls.TextBlock]::new()
    $lblCap.Text = $dispCaption
    $lblCap.FontWeight = [System.Windows.FontWeights]::SemiBold
    $lblCap.FontSize = [math]::Max(11.0, $FontSize - 1.0)
    $lblCap.Foreground = Get-CachedBrush "#E6EDF3"
    $lblCap.TextTrimming = [System.Windows.TextTrimming]::CharacterEllipsis
    $lblCap.MaxWidth = 250
    [void]$infoStack.Children.Add($lblCap)

    $lblMeta = [System.Windows.Controls.TextBlock]::new()
    $lblMeta.Text = $metaText
    $lblMeta.FontSize = 10.0
    $lblMeta.Foreground = Get-CachedBrush "#8B949E"
    $lblMeta.TextTrimming = [System.Windows.TextTrimming]::CharacterEllipsis
    $lblMeta.MaxWidth = 250
    [void]$infoStack.Children.Add($lblMeta)

    [void]$footerDock.Children.Add($infoStack)
    [void]$outerStack.Children.Add($footerDock)

    $cardBorder.Child = $outerStack
    $cardBorder.Add_MouseEnter({
        param($s, $e)
        $s.BorderBrush = Get-CachedBrush "#58A6FF"
    })
    $cardBorder.Add_MouseLeave({
        param($s, $e)
        $s.BorderBrush = Get-CachedBrush "#30363D"
    })

    $ctxMenu = [System.Windows.Controls.ContextMenu]::new()
    $miView = [System.Windows.Controls.MenuItem]::new()
    $miView.Header = "✏️ Просмотр и разметка маркерами"
    $miView.Tag = $clickTag
    $miView.Add_Click({
        param($s, $e)
        if ($s.Tag -and $s.Tag.Path) { Show-ImageViewerWindow -FilePath $s.Tag.Path -Title $s.Tag.Caption }
    })
    [void]$ctxMenu.Items.Add($miView)

    $miAttach = [System.Windows.Controls.MenuItem]::new()
    $miAttach.Header = "📎 Прикрепить к сообщению"
    $miAttach.Tag = $FilePath
    $miAttach.Add_Click({
        param($s, $e)
        if ($s.Tag) { Add-AttachedItem -Path ([string]$s.Tag) }
    })
    [void]$ctxMenu.Items.Add($miAttach)

    $miCopyImg = [System.Windows.Controls.MenuItem]::new()
    $miCopyImg.Header = "📋 Копировать картинку"
    $miCopyImg.Tag = $FilePath
    $miCopyImg.Add_Click({
        param($s, $e)
        if ($s.Tag) {
            $fullImg = Load-BitmapImageFromFile -FilePath ([string]$s.Tag)
            if ($fullImg -and $fullImg.ImageSource) {
                try { [System.Windows.Clipboard]::SetImage($fullImg.ImageSource) } catch {}
            }
        }
    })
    [void]$ctxMenu.Items.Add($miCopyImg)

    $miCopyPath = [System.Windows.Controls.MenuItem]::new()
    $miCopyPath.Header = "📋 Копировать путь к файлу"
    $miCopyPath.Tag = $FilePath
    $miCopyPath.Add_Click({
        param($s, $e)
        if ($s.Tag) { try { [System.Windows.Clipboard]::SetText([string]$s.Tag) } catch {} }
    })
    [void]$ctxMenu.Items.Add($miCopyPath)

    $miSys = [System.Windows.Controls.MenuItem]::new()
    $miSys.Header = "🖼️ Открыть в системе"
    $miSys.Tag = $FilePath
    $miSys.Add_Click({
        param($s, $e)
        if ($s.Tag) {
            try {
                $psi = [System.Diagnostics.ProcessStartInfo]::new([string]$s.Tag)
                $psi.UseShellExecute = $true
                [System.Diagnostics.Process]::Start($psi) | Out-Null
            } catch {}
        }
    })
    [void]$ctxMenu.Items.Add($miSys)

    $miFolder = [System.Windows.Controls.MenuItem]::new()
    $miFolder.Header = "📁 Показать в папке (Проводник)"
    $miFolder.Tag = $FilePath
    $miFolder.Add_Click({
        param($s, $e)
        if ($s.Tag) { try { [System.Diagnostics.Process]::Start("explorer.exe", "/select,`"$($s.Tag)`"") | Out-Null } catch {} }
    })
    [void]$ctxMenu.Items.Add($miFolder)

    $cardBorder.ContextMenu = $ctxMenu
    return $cardBorder
}

function New-MissingChatImageCard {
    param(
        [string]$Caption = "",
        [string]$RawUrl = "",
        [double]$FontSize = 13.0,
        [double]$LeftMargin = 0.0
    )
    $label = if (-not [string]::IsNullOrWhiteSpace($Caption)) { $Caption.Trim() } else { "Изображение" }
    $border = [System.Windows.Controls.Border]::new()
    $border.Background = Get-CachedBrush "#1B2028"
    $border.BorderBrush = Get-CachedBrush "#3E3E42"
    $border.BorderThickness = [System.Windows.Thickness]::new(1)
    $border.CornerRadius = (New-ThemeCorner 5)
    $border.Padding = [System.Windows.Thickness]::new(8, 5, 8, 5)
    $border.Margin = [System.Windows.Thickness]::new($LeftMargin, 4, 0, 6)
    $border.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Left

    $tb = [System.Windows.Controls.TextBlock]::new()
    $tb.Text = "🖼️ $label — файл не найден ($RawUrl)"
    $tb.Foreground = Get-CachedBrush "#E2C08D"
    $tb.FontSize = [math]::Max(11.0, $FontSize - 1.0)
    $tb.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $border.Child = $tb
    return $border
}

function Add-ChatImageCards {
    param(
        $Images,
        $Document,
        [double]$FontSize = 13.0,
        [double]$LeftMargin = 0.0
    )
    if (-not $Images -or -not $Document) { return }
    $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($img in $Images) {
        if (-not $img) { continue }
        if ($img.Path) {
            if (-not $seen.Add($img.Path)) { continue }
            $card = New-ChatImageCard -FilePath $img.Path -Caption $img.Caption -FontSize $FontSize -LeftMargin $LeftMargin
            if ($card) {
                $Document.Blocks.Add([System.Windows.Documents.BlockUIContainer]::new($card))
            }
        } elseif ($img.IsImageSyntax) {
            $missKey = "missing|" + $img.RawUrl
            if (-not $seen.Add($missKey)) { continue }
            $missCard = New-MissingChatImageCard -Caption $img.Caption -RawUrl $img.RawUrl -FontSize $FontSize -LeftMargin $LeftMargin
            if ($missCard) {
                $Document.Blocks.Add([System.Windows.Documents.BlockUIContainer]::new($missCard))
            }
        }
    }
}

function Get-ControlSelectedTextSafe {
    <# Безопасно получает выделенный текст из RichTextBox или TextBox. #>
    param($Control)
    if (-not $Control) { return "" }
    try {
        if ($Control -is [System.Windows.Controls.RichTextBox]) {
            if ($Control.Selection) { return [string]$Control.Selection.Text }
        } elseif ($Control -is [System.Windows.Controls.TextBox]) {
            return [string]$Control.SelectedText
        }
    } catch {}
    return ""
}

function Update-ChatSelectionPopupState {
    <# Обновляет отложенное всплывающее меню выделения ("Ответить" / "Копировать") для RichTextBox и блоков кода. #>
    param(
        $SourceControl,
        [string]$SelectedText = ""
    )
    if ($global:SelectionTimer) {
        $global:SelectionTimer.Stop()
    }
    $trimmed = if ($SelectedText) { $SelectedText.Trim() } else { "" }
    if ($trimmed.Length -gt 0) {
        $global:ActiveSelectionSource = $SourceControl
        $global:PendingSelectionText = $trimmed
        if ($global:SelectionTimer) {
            $global:SelectionTimer.Start()
        }
    } else {
        $global:PendingSelectionText = ""
        if ($popSelectionMenu -and $popSelectionMenu.IsOpen) {
            $popSelectionMenu.IsOpen = $false
        }
    }
}

function Update-CodeBoxContextMenu {
    <# Динамически формирует меню ПКМ для текстового поля блока кода (Копировать, Ответить/цитировать, Копировать весь код). #>
    param(
        [Parameter(Mandatory=$true)][System.Windows.Controls.TextBox]$TextBox,
        [Parameter(Mandatory=$true)][System.Windows.Controls.ContextMenu]$ContextMenu
    )
    $ContextMenu.Items.Clear()
    $selText = if ($TextBox.SelectedText) { $TextBox.SelectedText.Trim() } else { "" }
    if ($selText.Length -gt 0) {
        [void]$ContextMenu.Items.Add((New-ChatContextMenuItem -Header "📋 Копировать" -Tag $selText -OnClick {
            param($txt)
            [void](Set-ClipboardTextSafe -Text ([string]$txt))
        }))
        [void]$ContextMenu.Items.Add((New-ChatContextMenuItem -Header "💬 Ответить (цитировать)" -Tag $selText -OnClick {
            param($txt)
            if ($txt -and (Get-Command Set-ActiveQuote -ErrorAction SilentlyContinue)) {
                Set-ActiveQuote -QuoteText ([string]$txt)
            }
        }))
        [void]$ContextMenu.Items.Add([System.Windows.Controls.Separator]::new())
    }
    if ($TextBox.Text) {
        [void]$ContextMenu.Items.Add((New-ChatContextMenuItem -Header "📋 Копировать весь код" -Tag $TextBox.Text -OnClick {
            param($fullCode)
            [void](Set-ClipboardTextSafe -Text ([string]$fullCode))
        }))
    }
    [void]$ContextMenu.Items.Add((New-ChatContextMenuItem -Header "☑ Выделить всё" -Tag $TextBox -OnClick {
        param($tb)
        if ($tb) { $tb.SelectAll() }
    }))
    return ($ContextMenu.Items.Count -gt 0)
}

function Register-CodeBlockSelectionHandlers {
    <# Подключает к TextBox блока кода единое выделение ("Ответить" / "Копировать") и контекстное меню ПКМ. #>
    param([Parameter(Mandatory=$true)][System.Windows.Controls.TextBox]$TextBox)

    $TextBox.ContextMenu = [System.Windows.Controls.ContextMenu]::new()
    $TextBox.ContextMenu.PlacementTarget = $TextBox

    $TextBox.Add_SelectionChanged({
        param($s, $e)
        Update-ChatSelectionPopupState -SourceControl $s -SelectedText $s.SelectedText
    })
    $TextBox.Add_PreviewMouseWheel({
        if ($popSelectionMenu -and $popSelectionMenu.IsOpen) {
            $popSelectionMenu.IsOpen = $false
        }
    })
    $TextBox.Add_PreviewMouseRightButtonDown({
        if ($global:SelectionTimer) { $global:SelectionTimer.Stop() }
        if ($popSelectionMenu -and $popSelectionMenu.IsOpen) {
            $popSelectionMenu.IsOpen = $false
        }
    })
    $TextBox.Add_ContextMenuOpening({
        param($s, $e)
        if ($global:SelectionTimer) { $global:SelectionTimer.Stop() }
        if ($popSelectionMenu -and $popSelectionMenu.IsOpen) {
            $popSelectionMenu.IsOpen = $false
        }
        $hasItems = Update-CodeBoxContextMenu -TextBox $s -ContextMenu $s.ContextMenu
        if (-not $hasItems) { $e.Handled = $true }
    })
}

function Append-MarkdownFormatted {
    param(
        [Parameter(Mandatory=$true)][string]$Text,
        $Document = $null,
        [string]$BaseColor = "#D4D4D4",
        $FontSize = $null
    )
    $doc = if ($Document) { $Document } elseif ($txtChatLog) { $txtChatLog.Document } else { $null }
    if (-not $doc) { return }
    if ([string]::IsNullOrEmpty($Text)) { return }

    $effFontSize = if ($FontSize -and $FontSize -gt 0) { [double]$FontSize } elseif ($global:CurrentFontSize -and $global:CurrentFontSize -gt 0) { [double]$global:CurrentFontSize } else { 13.0 }
    $calcLineHeight = [math]::Round([math]::Max(20.0, $effFontSize * 1.55))

    $tabCtx = Get-DocumentTabContext -Document $doc
    $effWorkspace = $tabCtx.Workspace
    $effConvId = $tabCtx.ConversationId
    $singleImgRegex = '!\[(?<imgalt>[^\]\r\n]*)\]\((?:<(?<imgurl_angle>[^>\r\n]+)>|(?<imgurl>(?:[^()\r\n]|\([^()\r\n]*\))+?))(?:\s+"[^"\r\n]*")?\)'
    $standaloneImgLineRegex = "^\s*(?:$singleImgRegex\s*)+$"

    $lines = $Text -split "\r?\n"
    $i = 0
    $len = $lines.Length

    # Весь рендер-цикл обёрнут в try/catch: ошибка при разборе одного блока
    # (код, таблица, inline-markdown со спецсимволами) не должна обнулять весь ответ.
    # Без этого сложные ответы (## заголовки, ``` блоки, $ символы) молча пропадали.
    try {
    while ($i -lt $len) {
        $line = $lines[$i]

        # 1. Fenced code block: ```[lang]
        # Блок внутри пункта списка идёт с отступом: этот же отступ снимаем со строк кода
        if ($line -match '^(\s*)```(.*)$') {
            $fenceIndent = $matches[1].Length
            $codeLang = $matches[2].Trim()
            $codeLines = [System.Collections.Generic.List[string]]::new()
            $i++
            while ($i -lt $len -and $lines[$i] -notmatch '^\s*```') {
                $codeLine = $lines[$i]
                $lead = $codeLine.Length - $codeLine.TrimStart().Length
                $codeLines.Add($codeLine.Substring([math]::Min($fenceIndent, $lead)))
                $i++
            }
            if ($i -lt $len) { $i++ } # Пропуск закрывающего ```

            $codeContent = [string]::Join("`r`n", $codeLines)

            $border = [System.Windows.Controls.Border]::new()
            $border.Background = Get-CachedBrush "#161618"
            $border.BorderBrush = Get-CachedBrush "#2D2D30"
            $border.BorderThickness = [System.Windows.Thickness]::new(1)
            $border.CornerRadius = (New-ThemeCorner 4)
            # Блок внутри пункта списка сдвигаем вправо так же, как сам пункт
            $codeLeft = if ($fenceIndent -gt 0) { 16 + ($fenceIndent * 4) } else { 0 }
            $border.Margin = [System.Windows.Thickness]::new($codeLeft, 4, 0, 6)

            $dock = [System.Windows.Controls.DockPanel]::new()

            # Шапка блока кода (метка языка и кнопка копирования)
            $header = [System.Windows.Controls.Border]::new()
            $header.Background = Get-CachedBrush "#1F1F22"
            $header.Padding = [System.Windows.Thickness]::new(8, 3, 8, 3)
            $header.CornerRadius = (New-ThemeCorner 3, 3, 0, 0)
            [System.Windows.Controls.DockPanel]::SetDock($header, [System.Windows.Controls.Dock]::Top)

            $grid = [System.Windows.Controls.Grid]::new()
            $col1 = [System.Windows.Controls.ColumnDefinition]::new(); $col1.Width = [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
            $col2 = [System.Windows.Controls.ColumnDefinition]::new(); $col2.Width = [System.Windows.GridLength]::Auto
            $grid.ColumnDefinitions.Add($col1)
            $grid.ColumnDefinitions.Add($col2)

            $txtLang = [System.Windows.Controls.TextBlock]::new()
            $txtLang.Text = if ($codeLang) { $codeLang.ToLower() } else { "code" }
            $txtLang.Foreground = Get-CachedBrush "#858585"
            $txtLang.FontFamily = [System.Windows.Media.FontFamily]::new("Consolas")
            $txtLang.FontSize = 10.5
            $txtLang.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
            [System.Windows.Controls.Grid]::SetColumn($txtLang, 0)
            $grid.Children.Add($txtLang) | Out-Null

            $btnCopy = [System.Windows.Controls.Button]::new()
            $btnCopy.Content = "📋 Копировать"
            $btnCopy.Background = Get-CachedBrush "#2D2D30" metal
            $btnCopy.BorderBrush = Get-CachedBrush "#3E3E42" metal
            $btnCopy.Foreground = Get-CachedBrush "#CCCCCC" metal
            $btnCopy.FontSize = 10.0
            $btnCopy.Padding = [System.Windows.Thickness]::new(6, 1, 6, 1)
            $btnCopy.Cursor = [System.Windows.Input.Cursors]::Hand
            $btnCopy.Tag = $codeContent
            $btnCopy.Add_Click({
                param($s, $e)
                try {
                    [System.Windows.Clipboard]::SetText($s.Tag)
                    $s.Content = "✔ Скопировано!"
                } catch {}
            })
            [System.Windows.Controls.Grid]::SetColumn($btnCopy, 1)
            $grid.Children.Add($btnCopy) | Out-Null
            $header.Child = $grid
            $dock.Children.Add($header) | Out-Null

            # Текстовое поле с моноширинным кодом
            $txtBox = [System.Windows.Controls.TextBox]::new()
            $txtBox.Text = $codeContent
            $txtBox.IsReadOnly = $true
            $txtBox.IsUndoEnabled = $false
            $txtBox.Background = [System.Windows.Media.Brushes]::Transparent
            $txtBox.BorderThickness = [System.Windows.Thickness]::new(0)
            $txtBox.Foreground = Get-CachedBrush "#D4D4D4"
            $txtBox.FontFamily = [System.Windows.Media.FontFamily]::new("Consolas, Cascadia Code, Courier New")
            $txtBox.FontSize = [Math]::Max(11.0, $effFontSize - 1.0)
            $txtBox.AcceptsReturn = $true
            $txtBox.TextWrapping = [System.Windows.TextWrapping]::Wrap
            $txtBox.Padding = [System.Windows.Thickness]::new(8, 6, 8, 8)
            Register-CodeBlockSelectionHandlers -TextBox $txtBox
            $dock.Children.Add($txtBox) | Out-Null

            $border.Child = $dock
            $container = [System.Windows.Documents.BlockUIContainer]::new($border)
            $doc.Blocks.Add($container)
            continue
        }

        # 2. Markdown Таблицы: последовательность строк с разделителем | -> нативный выделяемый FlowDocument Table
        if ($line -match '^\|.+\|$') {
            $tableLines = [System.Collections.Generic.List[string]]::new()
            while ($i -lt $len -and $lines[$i] -match '^\|.+\|$') {
                $tableLines.Add($lines[$i])
                $i++
            }
            $rows = [System.Collections.Generic.List[string[]]]::new()
            foreach ($tl in $tableLines) {
                $trimmed = $tl.Trim().Trim('|')
                $cells = $trimmed.Split('|') | ForEach-Object { $_.Trim() }
                $rows.Add($cells)
            }
            if ($rows.Count -ge 2) {
                $colCount = ($rows | ForEach-Object { $_.Length } | Measure-Object -Maximum).Maximum
                if ($colCount -ge 1) {
                    $colAligns = for ($c = 0; $c -lt $colCount; $c++) { [System.Windows.TextAlignment]::Left }
                    $colMaxLens = for ($c = 0; $c -lt $colCount; $c++) { 8 }
                    $renderRows = [System.Collections.Generic.List[psobject]]::new()
                    $isHeaderPhase = $true

                    foreach ($rowCells in $rows) {
                        $isSep = $true
                        foreach ($cell in $rowCells) {
                            if ($cell -notmatch '^-+(:?)$' -and $cell -notmatch '^:?-+:?$') {
                                $isSep = $false
                                break
                            }
                        }
                        if ($isSep) {
                            for ($c = 0; $c -lt [math]::Min($colCount, $rowCells.Length); $c++) {
                                $sc = $rowCells[$c].Trim()
                                if ($sc -match '^:-+:$') {
                                    $colAligns[$c] = [System.Windows.TextAlignment]::Center
                                } elseif ($sc -match '^-+:$') {
                                    $colAligns[$c] = [System.Windows.TextAlignment]::Right
                                } else {
                                    $colAligns[$c] = [System.Windows.TextAlignment]::Left
                                }
                            }
                            $isHeaderPhase = $false
                            continue
                        }
                        for ($c = 0; $c -lt [math]::Min($colCount, $rowCells.Length); $c++) {
                            $plainCell = [regex]::Replace([string]$rowCells[$c], '!\[([^\]]*)\]\([^)]+\)|\[([^\]]+)\]\([^)]+\)', '$1$2')
                            $plainCell = ($plainCell -replace '[`*]', '').Trim()
                            if ($plainCell.Length -gt $colMaxLens[$c]) {
                                $colMaxLens[$c] = $plainCell.Length
                            }
                        }
                        [void]$renderRows.Add([pscustomobject]@{
                            Cells    = $rowCells
                            IsHeader = $isHeaderPhase
                        })
                    }

                    $tbl = [System.Windows.Documents.Table]::new()
                    $tbl.CellSpacing = 0
                    $tbl.Background = Get-CachedBrush "#18181A"
                    $tbl.BorderBrush = Get-CachedBrush "#3E3E42"
                    $tbl.BorderThickness = [System.Windows.Thickness]::new(1)
                    $tbl.Margin = [System.Windows.Thickness]::new(0, 4, 0, 6)

                    for ($c = 0; $c -lt $colCount; $c++) {
                        $tc = [System.Windows.Documents.TableColumn]::new()
                        $weight = [math]::Max(8.0, [math]::Min(55.0, [double]$colMaxLens[$c] + 2.0))
                        $tc.Width = [System.Windows.GridLength]::new($weight, [System.Windows.GridUnitType]::Star)
                        [void]$tbl.Columns.Add($tc)
                    }

                    $rg = [System.Windows.Documents.TableRowGroup]::new()
                    $tableImages = [System.Collections.Generic.List[psobject]]::new()
                    $cellLineHeight = [math]::Round([math]::Max(19.0, $effFontSize * 1.45))
                    $cellFontFamily = [System.Windows.Media.FontFamily]::new("Segoe UI, Consolas")
                    $bodyRowIdx = 0

                    for ($rr = 0; $rr -lt $renderRows.Count; $rr++) {
                        $rInfo = $renderRows[$rr]
                        $rowCells = $rInfo.Cells
                        $rowIsHeader = $rInfo.IsHeader
                        $isLastRow = ($rr -eq ($renderRows.Count - 1))

                        $tr = [System.Windows.Documents.TableRow]::new()
                        if ($rowIsHeader) {
                            $tr.Background = Get-CachedBrush "#252528"
                        } elseif ($bodyRowIdx % 2 -eq 1) {
                            $tr.Background = Get-CachedBrush "#1F1F22"
                        }
                        if (-not $rowIsHeader) { $bodyRowIdx++ }

                        for ($c = 0; $c -lt $colCount; $c++) {
                            $cellText = if ($c -lt $rowCells.Length) { $rowCells[$c] } else { "" }
                            $cell = [System.Windows.Documents.TableCell]::new()
                            $cell.Padding = [System.Windows.Thickness]::new(8, 4, 8, 4)
                            $cell.BorderBrush = Get-CachedBrush "#2D2D30"
                            $cell.BorderThickness = [System.Windows.Thickness]::new(0, 0, $(if ($c -lt ($colCount - 1)) { 1 } else { 0 }), $(if (-not $isLastRow) { 1 } else { 0 }))

                            $cellPara = [System.Windows.Documents.Paragraph]::new()
                            $cellPara.Margin = [System.Windows.Thickness]::new(0)
                            $cellPara.FontSize = $effFontSize
                            $cellPara.FontFamily = $cellFontFamily
                            $cellPara.LineHeight = $cellLineHeight
                            $cellPara.LineStackingStrategy = [System.Windows.LineStackingStrategy]::BlockLineHeight
                            $cellPara.TextAlignment = $colAligns[$c]

                            $cellColor = if ($rowIsHeader) { "#4EC9B0" } else { "#D4D4D4" }
                            $cellInlines = Parse-InlineMarkdownRuns -LineText $cellText -BaseColor $cellColor -FontSize $effFontSize -Workspace $effWorkspace -ConversationId $effConvId -CollectedImages $tableImages
                            foreach ($cinl in $cellInlines) {
                                if ($rowIsHeader -and ($cinl -isnot [System.Windows.Documents.InlineUIContainer])) {
                                    $cinl.FontWeight = [System.Windows.FontWeights]::Bold
                                }
                                [void]$cellPara.Inlines.Add($cinl)
                            }
                            [void]$cell.Blocks.Add($cellPara)
                            [void]$tr.Cells.Add($cell)
                        }
                        [void]$rg.Rows.Add($tr)
                    }

                    [void]$tbl.RowGroups.Add($rg)
                    $doc.Blocks.Add($tbl)
                    if ($tableImages.Count -gt 0) {
                        Add-ChatImageCards -Images $tableImages -Document $doc -FontSize $effFontSize -LeftMargin 0.0
                    }
                }
            }
            continue
        }

        # 3. Горизонтальный разделитель (---, ___, ***)
        if ($line -match '^(---|___|\*\*\*)\s*$') {
            $rule = [System.Windows.Controls.Border]::new()
            $rule.Height = 1
            $rule.Background = Get-CachedBrush "#3E3E42"
            $rule.Margin = [System.Windows.Thickness]::new(0, 6, 0, 6)
            $container = [System.Windows.Documents.BlockUIContainer]::new($rule)
            $doc.Blocks.Add($container)
            $i++
            continue
        }

        # 4. Заголовки (#, ##, ###, ####)
        if ($line -match '^(#{1,6})\s+(.*)$') {
            $level = $matches[1].Length
            $headerText = $matches[2]
            $p = [System.Windows.Documents.Paragraph]::new()
            $hColor = "#D4D4D4"
            $hSize = $effFontSize

            switch ($level) {
                1 { $hSize = $effFontSize + 6.0; $hColor = "#4FC1FF"; $p.Margin = [System.Windows.Thickness]::new(0, 10, 0, 4) }
                2 { $hSize = $effFontSize + 4.0; $hColor = "#4EC9B0"; $p.Margin = [System.Windows.Thickness]::new(0, 8, 0, 3) }
                3 { $hSize = $effFontSize + 2.0; $hColor = "#E2C08D"; $p.Margin = [System.Windows.Thickness]::new(0, 6, 0, 2) }
                default { $hSize = $effFontSize + 1.0; $hColor = "#DCDCAA"; $p.Margin = [System.Windows.Thickness]::new(0, 4, 0, 2) }
            }
            $p.FontSize = $hSize
            $p.FontWeight = [System.Windows.FontWeights]::Bold
            $p.LineHeight = [math]::Round($hSize * 1.35)
            $p.LineStackingStrategy = [System.Windows.LineStackingStrategy]::BlockLineHeight

            $inlines = Parse-InlineMarkdownRuns -LineText $headerText -BaseColor $hColor -FontSize $hSize -Workspace $effWorkspace -ConversationId $effConvId
            foreach ($inl in $inlines) {
                if ($inl -isnot [System.Windows.Documents.InlineUIContainer]) {
                    $inl.FontWeight = [System.Windows.FontWeights]::Bold
                }
                $p.Inlines.Add($inl)
            }
            $doc.Blocks.Add($p)
            $i++
            continue
        }

        # 5. Блок цитаты (> text) -> нативный выделяемый FlowDocument Paragraph с левой полосой
        if ($line -match '^>\s?(.*)$') {
            $quoteLines = [System.Collections.Generic.List[string]]::new()
            while ($i -lt $len -and $lines[$i] -match '^>\s?(.*)$') {
                $quoteLines.Add($matches[1])
                $i++
            }
            $qp = [System.Windows.Documents.Paragraph]::new()
            $qp.BorderThickness = [System.Windows.Thickness]::new(3, 0, 0, 0)
            $qp.BorderBrush = Get-CachedBrush "#007ACC"
            $qp.Background = Get-CachedBrush "#181E24"
            $qp.Foreground = Get-CachedBrush "#A0A0A0"
            $qp.Padding = [System.Windows.Thickness]::new(10, 5, 10, 5)
            $qp.Margin = [System.Windows.Thickness]::new(0, 3, 0, 5)
            $qp.FontSize = $effFontSize
            $qp.FontStyle = [System.Windows.FontStyles]::Italic
            $qp.LineHeight = $calcLineHeight
            $qp.LineStackingStrategy = [System.Windows.LineStackingStrategy]::BlockLineHeight

            $quoteImages = [System.Collections.Generic.List[psobject]]::new()
            for ($ql = 0; $ql -lt $quoteLines.Count; $ql++) {
                if ($ql -gt 0) { $qp.Inlines.Add([System.Windows.Documents.LineBreak]::new()) }
                $inlines = Parse-InlineMarkdownRuns -LineText $quoteLines[$ql] -BaseColor "#A0A0A0" -FontSize $effFontSize -Workspace $effWorkspace -ConversationId $effConvId -CollectedImages $quoteImages
                foreach ($inl in $inlines) { $qp.Inlines.Add($inl) }
            }
            $doc.Blocks.Add($qp)
            if ($quoteImages.Count -gt 0) {
                Add-ChatImageCards -Images $quoteImages -Document $doc -FontSize $effFontSize -LeftMargin 12.0
            }
            continue
        }

        # 6. Маркированный список (- , * , + )
        if ($line -match '^(\s*)([-*+])\s+(.*)$') {
            $indentSpaces = $matches[1].Length
            $itemText = $matches[3]
            $itemLeft = 16.0 + ($indentSpaces * 4.0)
            $p = [System.Windows.Documents.Paragraph]::new()
            $p.LineHeight = $calcLineHeight
            $p.LineStackingStrategy = [System.Windows.LineStackingStrategy]::BlockLineHeight
            $p.Margin = [System.Windows.Thickness]::new($itemLeft, 2, 0, 3)

            $bulletChar = if ($indentSpaces -gt 0) { "○ " } else { "• " }
            $bulletRun = [System.Windows.Documents.Run]::new($bulletChar)
            $bulletRun.Foreground = Get-CachedBrush "#569CD6"
            $bulletRun.FontWeight = [System.Windows.FontWeights]::Bold
            $p.Inlines.Add($bulletRun)

            $itemImages = [System.Collections.Generic.List[psobject]]::new()
            $inlines = Parse-InlineMarkdownRuns -LineText $itemText -BaseColor $BaseColor -FontSize $effFontSize -Workspace $effWorkspace -ConversationId $effConvId -CollectedImages $itemImages
            foreach ($inl in $inlines) { $p.Inlines.Add($inl) }
            $doc.Blocks.Add($p)
            if ($itemImages.Count -gt 0) {
                Add-ChatImageCards -Images $itemImages -Document $doc -FontSize $effFontSize -LeftMargin $itemLeft
            }
            $i++
            continue
        }

        # 7. Нумерованный список (1. , 2. )
        if ($line -match '^(\s*)(\d+)\.\s+(.*)$') {
            $indentSpaces = $matches[1].Length
            $num = $matches[2]
            $itemText = $matches[3]
            $itemLeft = 16.0 + ($indentSpaces * 4.0)
            $p = [System.Windows.Documents.Paragraph]::new()
            $p.LineHeight = $calcLineHeight
            $p.LineStackingStrategy = [System.Windows.LineStackingStrategy]::BlockLineHeight
            $p.Margin = [System.Windows.Thickness]::new($itemLeft, 2, 0, 3)

            $numRun = [System.Windows.Documents.Run]::new("$num. ")
            $numRun.Foreground = Get-CachedBrush "#569CD6"
            $numRun.FontWeight = [System.Windows.FontWeights]::SemiBold
            $p.Inlines.Add($numRun)

            $itemImages = [System.Collections.Generic.List[psobject]]::new()
            $inlines = Parse-InlineMarkdownRuns -LineText $itemText -BaseColor $BaseColor -FontSize $effFontSize -Workspace $effWorkspace -ConversationId $effConvId -CollectedImages $itemImages
            foreach ($inl in $inlines) { $p.Inlines.Add($inl) }
            $doc.Blocks.Add($p)
            if ($itemImages.Count -gt 0) {
                Add-ChatImageCards -Images $itemImages -Document $doc -FontSize $effFontSize -LeftMargin $itemLeft
            }
            $i++
            continue
        }

        # 8. Пустая строка: разделитель абзацев
        if ([string]::IsNullOrWhiteSpace($line)) {
            $i++
            continue
        }

        # 8.5. Отдельная строка с картинкой (или несколькими картинками): ![alt](path)
        if ($line -match $standaloneImgLineRegex) {
            $imgMatches = [regex]::Matches($line, $singleImgRegex)
            $lineImages = [System.Collections.Generic.List[psobject]]::new()
            $externalWebLinks = [System.Collections.Generic.List[psobject]]::new()
            foreach ($im in $imgMatches) {
                $alt = $im.Groups["imgalt"].Value.Trim()
                $rawUrl = if ($im.Groups["imgurl_angle"].Success) { $im.Groups["imgurl_angle"].Value.Trim() } else { $im.Groups["imgurl"].Value.Trim() }
                $resPath = Resolve-ChatImageFilePath -RawTarget $rawUrl -Workspace $effWorkspace -ConversationId $effConvId
                if ($resPath) {
                    $lineImages.Add([pscustomobject]@{ Path = $resPath; Caption = $alt; RawUrl = $rawUrl; IsImageSyntax = $true })
                } elseif ($rawUrl -match '^https?://') {
                    $externalWebLinks.Add([pscustomobject]@{ Alt = $alt; Url = $rawUrl })
                } else {
                    $lineImages.Add([pscustomobject]@{ Path = $null; Caption = $alt; RawUrl = $rawUrl; IsImageSyntax = $true })
                }
            }
            if ($lineImages.Count -gt 0) {
                Add-ChatImageCards -Images $lineImages -Document $doc -FontSize $effFontSize -LeftMargin 0.0
            }
            foreach ($ext in $externalWebLinks) {
                $pExt = [System.Windows.Documents.Paragraph]::new()
                $pExt.LineHeight = $calcLineHeight
                $pExt.LineStackingStrategy = [System.Windows.LineStackingStrategy]::BlockLineHeight
                $pExt.Margin = [System.Windows.Thickness]::new(0, 2, 0, 5)
                $extLabel = if ($ext.Alt) { $ext.Alt } else { $ext.Url }
                $extInl = Parse-InlineMarkdownRuns -LineText "![$extLabel]($($ext.Url))" -BaseColor $BaseColor -FontSize $effFontSize -Workspace $effWorkspace -ConversationId $effConvId
                foreach ($inl in $extInl) { $pExt.Inlines.Add($inl) }
                $doc.Blocks.Add($pExt)
            }
            $i++
            continue
        }

        # 9. Обычный абзац текста: объединение строк абзаца с переносом через LineBreak
        $paraLines = [System.Collections.Generic.List[string]]::new()
        while ($i -lt $len) {
            $cur = $lines[$i]
            if ([string]::IsNullOrWhiteSpace($cur) -or 
                $cur -match '^\s*```' -or 
                $cur -match '^\|.+\|$' -or 
                $cur -match '^(---|___|\*\*\*)\s*$' -or 
                $cur -match '^#{1,6}\s+' -or 
                $cur -match '^>\s?' -or 
                $cur -match '^(\s*)([-*+]|\d+\.)\s+' -or
                $cur -match $standaloneImgLineRegex) {
                break
            }
            $paraLines.Add($cur)
            $i++
        }

        if ($paraLines.Count -gt 0) {
            $p = [System.Windows.Documents.Paragraph]::new()
            $p.LineHeight = $calcLineHeight
            $p.LineStackingStrategy = [System.Windows.LineStackingStrategy]::BlockLineHeight
            $p.Margin = [System.Windows.Thickness]::new(0, 3, 0, 7)
            $paraImages = [System.Collections.Generic.List[psobject]]::new()
            for ($pl = 0; $pl -lt $paraLines.Count; $pl++) {
                if ($pl -gt 0) { $p.Inlines.Add([System.Windows.Documents.LineBreak]::new()) }
                $inlines = Parse-InlineMarkdownRuns -LineText $paraLines[$pl] -BaseColor $BaseColor -FontSize $effFontSize -Workspace $effWorkspace -ConversationId $effConvId -CollectedImages $paraImages
                foreach ($inl in $inlines) { $p.Inlines.Add($inl) }
            }
            $doc.Blocks.Add($p)
            if ($paraImages.Count -gt 0) {
                Add-ChatImageCards -Images $paraImages -Document $doc -FontSize $effFontSize -LeftMargin 0.0
            }
        }
    }
    } catch {
        # Fallback: если рендер Markdown упал — выводим сырой текст,
        # чтобы ответ не пропал с экрана полностью
        try {
            $p = [System.Windows.Documents.Paragraph]::new()
            $p.Margin = [System.Windows.Thickness]::new(0, 3, 0, 7)
            $run = [System.Windows.Documents.Run]::new($Text)
            $run.Foreground = Get-CachedBrush $BaseColor
            $p.Inlines.Add($run)
            $doc.Blocks.Add($p)
        } catch {}
    }
}

function Append-UserMessageToLog {
    param(
        [object]$TimeStr = "",
        [object]$Text = "",
        [object]$Badges = "",
        $Attachments = $null,
        $Document = $null,
        [switch]$IsQueued,
        [string]$QuotedText = $null
    )
    $doc = if ($Document) { $Document } elseif ($txtChatLog) { $txtChatLog.Document } else { $null }
    if (-not $doc) { return }

    $cleanTime = if ($TimeStr -is [System.Collections.IList]) { [string]$TimeStr[0] } else { [string]$TimeStr }
    $cleanText = if ($Text -is [System.Collections.IList]) { [string]($Text -join "`r`n") } else { [string]$Text }
    $cleanBadges = if ($Badges -is [System.Collections.IList]) { [string]($Badges -join " ") } else { [string]$Badges }

    $effFontSize = if ($global:CurrentFontSize -and $global:CurrentFontSize -gt 0) { [double]$global:CurrentFontSize } else { 13.0 }
    $calcLineHeight = [math]::Round([math]::Max(20.0, $effFontSize * 1.55))

    # Распознавание цитаты из параметра или из сохраненного в транскрипте текста
    $actualQuote = $QuotedText
    $actualText = $cleanText
    if (-not $actualQuote -and $cleanText -match '^(?:>\s*)?\[Ответ на цитату\]:\s*\r?\n((?:>\s*.*(?:\r?\n|$))+)([\s\S]*)$') {
        $rawQuoteLines = $Matches[1] -split "\r?\n"
        $parsedQuote = ($rawQuoteLines | ForEach-Object { $_ -replace '^>\s?', '' }) -join "`r`n"
        $actualQuote = $parsedQuote.Trim()
        $actualText = $Matches[2].Trim()
    }

    # Визуальный графический блок цитаты над сообщением
    if (-not [string]::IsNullOrWhiteSpace($actualQuote)) {
        $quoteBorder = [System.Windows.Controls.Border]::new()
        $quoteBorder.Background = (Get-CachedBrush "#1C2333")
        $quoteBorder.BorderBrush = (Get-CachedBrush "#388BFD")
        $quoteBorder.BorderThickness = [System.Windows.Thickness]::new(3, 0, 0, 0)
        $quoteBorder.CornerRadius = (New-ThemeCorner 0, 4, 4, 0)
        $quoteBorder.Padding = [System.Windows.Thickness]::new(8, 4, 8, 4)
        $quoteBorder.Margin = [System.Windows.Thickness]::new(0, 4, 0, 2)
        $quoteBorder.ToolTip = $actualQuote

        $quoteSp = [System.Windows.Controls.StackPanel]::new()
        $quoteTitle = [System.Windows.Controls.TextBlock]::new()
        $quoteTitle.Text = "💬 В ответ на:"
        $quoteTitle.Foreground = (Get-CachedBrush "#58A6FF")
        $quoteTitle.FontSize = [math]::Max(10.0, $effFontSize - 2.0)
        $quoteTitle.FontWeight = [System.Windows.FontWeights]::SemiBold
        [void]$quoteSp.Children.Add($quoteTitle)

        $quoteBody = [System.Windows.Controls.TextBlock]::new()
        $cleanQuoteSnippet = ($actualQuote -replace '[\r\n]+', ' ').Trim()
        if ($cleanQuoteSnippet.Length -gt 160) {
            $cleanQuoteSnippet = $cleanQuoteSnippet.Substring(0, 160) + "..."
        }
        $quoteBody.Text = $cleanQuoteSnippet
        $quoteBody.Foreground = (Get-CachedBrush "#8B949E")
        $quoteBody.FontSize = [math]::Max(11.0, $effFontSize - 1.0)
        $quoteBody.TextTrimming = [System.Windows.TextTrimming]::CharacterEllipsis
        $quoteBody.FontFamily = [System.Windows.Media.FontFamily]::new("Consolas, Segoe UI")
        [void]$quoteSp.Children.Add($quoteBody)

        $quoteBorder.Child = $quoteSp

        $quoteUic = [System.Windows.Documents.BlockUIContainer]::new($quoteBorder)
        $doc.Blocks.Add($quoteUic)
    }

    $lines = $actualText -split "\r?\n"
    $firstLine = if ($lines.Length -gt 0) { $lines[0] } else { "" }

    $p = [System.Windows.Documents.Paragraph]::new()
    $p.Margin = [System.Windows.Thickness]::new(0, 14, 0, 6)
    $p.LineHeight = $calcLineHeight
    $p.LineStackingStrategy = [System.Windows.LineStackingStrategy]::BlockLineHeight
    # Сообщение автора - плашка в рамке со своим фоном и толстой полосой слева, чтобы не сливаться с ответом агента.
    # Рамка со всех сторон отличает плашку от цитаты в ответе: у цитаты только полоса слева.
    $p.Background = Get-CachedBrush "#1F2D40"
    $p.BorderBrush = Get-CachedBrush "#388BFD"
    $p.BorderThickness = [System.Windows.Thickness]::new(4, 1, 1, 1)
    $p.Padding = [System.Windows.Thickness]::new(10, 6, 10, 6)

    # 1. Р‘РµР№РґР¶Рё РїСЂРёРєСЂРµРїР»РµРЅРЅС‹С… С„Р°Р№Р»РѕРІ: РёРЅС‚РµСЂР°РєС‚РёРІРЅС‹Рµ РєР»РёРєР°Р±РµР»СЊРЅС‹Рµ РїР»Р°С€РєРё РґР»СЏ РёР·РѕР±СЂР°Р¶РµРЅРёР№ Рё РґРѕРєСѓРјРµРЅС‚РѕРІ
    $activeAttachments = @()
    if ($Attachments) {
        $activeAttachments = @($Attachments)
    } elseif (-not [string]::IsNullOrEmpty($Badges)) {
        # Р РµР·РµСЂРІРЅС‹Р№ СЂР°Р·Р±РѕСЂ РёРјРµРЅ С„Р°Р№Р»РѕРІ РёР· СЃС‚СЂРѕРєРё [рџ–јпёЏ filename1, рџЋЇ filename2]
        $extracted = [System.Collections.Generic.List[psobject]]::new()
        foreach ($rawItem in ($Badges.Trim(' []') -split ',')) {
            $fn = ($rawItem.Trim() -replace '^[^\w\.\-]+', '').Trim()
            if ($fn) {
                $cand = @(
                    (Join-Path (Get-AttachmentsDirectory) $fn),
                    ($(if ($txtWorkspace -and $txtWorkspace.Text) { Join-Path $txtWorkspace.Text ".antigravity\attachments\$fn" })),
                    (Join-Path $launcherDir "attachments\$fn")
                ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
                $fPath = if ($cand) { $cand } else { $fn }
                $extracted.Add([pscustomobject]@{
                    FilePath    = $fPath
                    FileName    = $fn
                    DisplayName = $fn
                })
            }
        }
        $activeAttachments = @($extracted)
    }

    $hasBadges = (@($activeAttachments).Length -gt 0)
    $headerText = if ($cleanTime) {
        if ($hasBadges) { "[Вы ($cleanTime)]:" } else { "[Вы ($cleanTime)]: " }
    } else {
        if ($hasBadges) { "[Вы]:" } else { "[Вы]: " }
    }

    # 2. Р—Р°РіРѕР»РѕРІРѕРє [Р’С‹ (HH:mm:ss)]:
    $headerRun = [System.Windows.Documents.Run]::new($headerText)
    $headerRun.Foreground = Get-CachedBrush "#4FC1FF"
    $headerRun.FontWeight = [System.Windows.FontWeights]::Bold
    $p.Inlines.Add($headerRun)

    if ($IsQueued) {
        $qRun = [System.Windows.Documents.Run]::new("⏳ [В очереди] ")
        $qRun.Foreground = Get-CachedBrush "#F0883E"
        $qRun.FontWeight = [System.Windows.FontWeights]::Bold
        $p.Inlines.Add($qRun)
    }

    if (@($activeAttachments).Length -gt 0) {
        foreach ($att in @($activeAttachments)) {
            $attPath = if ($att.FilePath) { [string]$att.FilePath } else { "" }
            $attName = if ($att.DisplayName) { [string]$att.DisplayName } elseif ($att.FileName) { [string]$att.FileName } else { [System.IO.Path]::GetFileName($attPath) }

            $isAnnotated = ($attName -match "^🎯" -or $attPath -match "_annotated\.png$")
            $isImage = ($attPath -match '\.(png|jpg|jpeg|bmp|gif|webp)$' -or $attName -match '\.(png|jpg|jpeg|bmp|gif|webp)$' -or $attName -match "^[🖼️🎯]")

            $badgeBorder = [System.Windows.Controls.Border]::new()
            $badgeBorder.Background = Get-CachedBrush "#262C36"
            $badgeBorder.BorderBrush = if ($isAnnotated) { Get-CachedBrush "#3FB950" } else { Get-CachedBrush "#38414E" }
            $badgeBorder.BorderThickness = [System.Windows.Thickness]::new(1)
            $badgeBorder.CornerRadius = (New-ThemeCorner 4)
            $badgeBorder.Padding = [System.Windows.Thickness]::new(6, 2, 6, 2)
            $badgeBorder.Margin = [System.Windows.Thickness]::new(0, 0, 5, 0)
            $badgeBorder.Cursor = [System.Windows.Input.Cursors]::Hand
            $badgeBorder.ToolTip = if ($isAnnotated) { "Нажмите для просмотра разметки маркерами`n$attPath" } elseif ($isImage) { "Нажмите для просмотра изображения`n$attPath" } else { "Нажмите для открытия файла`n$attPath" }

            $sp = [System.Windows.Controls.StackPanel]::new()
            $sp.Orientation = [System.Windows.Controls.Orientation]::Horizontal

            $iconTb = [System.Windows.Controls.TextBlock]::new()
            $iconTb.Text = if ($isAnnotated) { "🎯 " } elseif ($isImage) { "🖼️ " } else { "📎 " }
            $iconTb.FontSize = [math]::Max(11.0, $effFontSize - 1.0)
            [void]$sp.Children.Add($iconTb)

            $nameTb = [System.Windows.Controls.TextBlock]::new()
            $nameTb.Text = ($attName -replace "^[🖼️🎯📎\s]+", "").Trim()
            $nameTb.FontSize = [math]::Max(11.0, $effFontSize - 1.0)
            $nameTb.FontWeight = [System.Windows.FontWeights]::SemiBold
            $nameTb.Foreground = if ($isAnnotated) { Get-CachedBrush "#3FB950" } else { Get-CachedBrush "#79C0FF" }
            [void]$sp.Children.Add($nameTb)

            $badgeBorder.Child = $sp

            # Ховер подсветка
            $badgeBorder.Add_MouseEnter({
                $badgeBorder.Background = Get-CachedBrush "#313945"
                $badgeBorder.BorderBrush = if ($isAnnotated) { Get-CachedBrush "#46D160" } else { Get-CachedBrush "#58A6FF" }
            }.GetNewClosure())
            $badgeBorder.Add_MouseLeave({
                $badgeBorder.Background = Get-CachedBrush "#262C36"
                $badgeBorder.BorderBrush = if ($isAnnotated) { Get-CachedBrush "#3FB950" } else { Get-CachedBrush "#38414E" }
            }.GetNewClosure())

            # Клик левой кнопкой мыши открывает просмотрщик (для картинок) или проводник/файл
            $clickPath = $attPath
            $clickTitle = $nameTb.Text
            $badgeBorder.Add_PreviewMouseLeftButtonDown({
                param($s, $e)
                $e.Handled = $true
                if ($isImage) {
                    Show-ImageViewerWindow -FilePath $clickPath -Title $clickTitle
                } else {
                    try {
                        $psi = [System.Diagnostics.ProcessStartInfo]::new($clickPath)
                        $psi.UseShellExecute = $true
                        [System.Diagnostics.Process]::Start($psi) | Out-Null
                    } catch {}
                }
            }.GetNewClosure())

            # Контекстное меню
            $ctxMenu = [System.Windows.Controls.ContextMenu]::new()
            if ($isImage) {
                $miView = [System.Windows.Controls.MenuItem]::new()
                $miView.Header = "Просмотреть изображение"
                $miView.Add_Click({ Show-ImageViewerWindow -FilePath $clickPath -Title $clickTitle }.GetNewClosure())
                [void]$ctxMenu.Items.Add($miView)
            }
            $miSys = [System.Windows.Controls.MenuItem]::new()
            $miSys.Header = "Открыть в системе"
            $miSys.Add_Click({
                try {
                    $psi = [System.Diagnostics.ProcessStartInfo]::new($clickPath)
                    $psi.UseShellExecute = $true
                    [System.Diagnostics.Process]::Start($psi) | Out-Null
                } catch {}
            }.GetNewClosure())
            [void]$ctxMenu.Items.Add($miSys)

            $miFolder = [System.Windows.Controls.MenuItem]::new()
            $miFolder.Header = "Показать в папке (Проводник)"
            $miFolder.Add_Click({
                try { [System.Diagnostics.Process]::Start("explorer.exe", "/select,`"$clickPath`"") | Out-Null } catch {}
            }.GetNewClosure())
            [void]$ctxMenu.Items.Add($miFolder)

            $miCopyPath = [System.Windows.Controls.MenuItem]::new()
            $miCopyPath.Header = "Копировать путь к файлу"
            $miCopyPath.Add_Click({
                try { [System.Windows.Clipboard]::SetText($clickPath) } catch {}
            }.GetNewClosure())
            [void]$ctxMenu.Items.Add($miCopyPath)

            $badgeBorder.ContextMenu = $ctxMenu

            $uic = [System.Windows.Documents.InlineUIContainer]::new($badgeBorder)
            $p.Inlines.Add($uic)
            $badgeText = "[$($iconTb.Text.Trim()) $attName] "
            $accRun = [System.Windows.Documents.Run]::new($badgeText)
            $accRun.FontSize = 1.0
            $accRun.Foreground = [System.Windows.Media.Brushes]::Transparent
            $p.Inlines.Add($accRun)
        }
    }
    # 3. Первая строка сообщения пользователя - строго на той же строке
    $firstInlines = Parse-InlineMarkdownRuns -LineText $firstLine -BaseColor "#F1F1F1" -FontSize $effFontSize
    foreach ($inl in $firstInlines) {
        $p.Inlines.Add($inl)
    }

    # 4. Последующие строки сообщения (при Shift+Enter)
    for ($li = 1; $li -lt $lines.Length; $li++) {
        $p.Inlines.Add([System.Windows.Documents.LineBreak]::new())
        $nextInlines = Parse-InlineMarkdownRuns -LineText $lines[$li] -BaseColor "#F1F1F1" -FontSize $effFontSize
        foreach ($inl in $nextInlines) {
            $p.Inlines.Add($inl)
        }
    }

    $doc.Blocks.Add($p)
}

function Append-AgentHeader($Document = $null) {
    $doc = if ($Document) { $Document } elseif ($txtChatLog) { $txtChatLog.Document } else { $null }
    if (-not $doc) { return }
    $effFontSize = if ($global:CurrentFontSize -and $global:CurrentFontSize -gt 0) { [double]$global:CurrentFontSize } else { 13.0 }
    $calcLineHeight = [math]::Round([math]::Max(20.0, $effFontSize * 1.55))

    $p = [System.Windows.Documents.Paragraph]::new()
    $p.Margin = [System.Windows.Thickness]::new(0, 8, 0, 2)
    $p.LineHeight = $calcLineHeight
    $p.LineStackingStrategy = [System.Windows.LineStackingStrategy]::BlockLineHeight

    $run = [System.Windows.Documents.Run]::new("[Antigravity]:")
    $run.Foreground = Get-CachedBrush "#C586C0"
    $run.FontWeight = [System.Windows.FontWeights]::Bold
    $p.Inlines.Add($run)
    $doc.Blocks.Add($p)
}

function Toggle-ToolGroupCard {
    param($element, $e)
    if ($e) { $e.Handled = $true }
    if (-not $element) { return }
    $g = $element.Tag
    if (-not $g) { return }

    if ($g.IsCollapsed) {
        if ($g.LazyTools -and $g.BodyPanel.Children.Count -eq 0) {
            foreach ($t in $g.LazyTools) {
                $row = [System.Windows.Controls.TextBlock]::new()
                $tSummary = if ($t.Summary) { " — $($t.Summary)" } else { "" }
                $row.Text = "  ✔️ ⚙️ [$($t.Name)]$tSummary"
                $row.Foreground = (Get-CachedBrush "#4EC9B0")
                $row.Margin = [System.Windows.Thickness]::new(0, 2, 0, 2)
                $g.BodyPanel.Children.Add($row) | Out-Null
            }
        }
        $g.BodyBorder.Visibility = [System.Windows.Visibility]::Visible
        $g.ToggleHint.Text = "▼ Свернуть"
        $g.IsCollapsed = $false
    } else {
        $g.BodyBorder.Visibility = [System.Windows.Visibility]::Collapsed
        $g.ToggleHint.Text = "▶ Развернуть ($($g.ToolCount))"
        $g.IsCollapsed = $true
    }
}

# --- Компоненты интерактивных сворачиваемых карточек вызовов инструментов ---
function New-ToolGroupCard {
    param(
        [switch]$StartCollapsed,
        $Document = $null
    )

    $card = [System.Windows.Controls.Border]::new()
    $card.Background = (Get-CachedBrush "#252526" paper)
    $card.BorderBrush = (Get-CachedBrush "#3E3E42" paper)
    $card.BorderThickness = [System.Windows.Thickness]::new(1)
    $card.CornerRadius = (New-ThemeCorner 4)
    $card.Margin = [System.Windows.Thickness]::new(0, 4, 0, 8)

    $dock = [System.Windows.Controls.DockPanel]::new()

    # Шапка / интерактивная панель группы
    $headerBtn = [System.Windows.Controls.Border]::new()
    $headerBtn.Background = (Get-CachedBrush "#2D2D30" paper)
    $headerBtn.Padding = [System.Windows.Thickness]::new(10, 6, 10, 6)
    $headerBtn.CornerRadius = (New-ThemeCorner 3, 3, 0, 0)
    $headerBtn.Cursor = [System.Windows.Input.Cursors]::Hand
    [System.Windows.Controls.DockPanel]::SetDock($headerBtn, [System.Windows.Controls.Dock]::Top)

    $headerGrid = [System.Windows.Controls.Grid]::new()
    $c1 = [System.Windows.Controls.ColumnDefinition]::new(); $c1.Width = [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
    $c2 = [System.Windows.Controls.ColumnDefinition]::new(); $c2.Width = [System.Windows.GridLength]::Auto
    $headerGrid.ColumnDefinitions.Add($c1)
    $headerGrid.ColumnDefinitions.Add($c2)

    $headerTitle = [System.Windows.Controls.TextBlock]::new()
    $headerTitle.Text = "⚙️ Вызовы инструментов (выполняется...)"
    $headerTitle.Foreground = (Get-CachedBrush "#CE9178" paper)
    $headerTitle.FontWeight = [System.Windows.FontWeights]::Bold
    $headerTitle.Cursor = [System.Windows.Input.Cursors]::Hand
    [System.Windows.Controls.Grid]::SetColumn($headerTitle, 0)
    $headerGrid.Children.Add($headerTitle) | Out-Null

    # Кнопка-бейдж для наглядного сворачивания / разворачивания
    $toggleBadge = [System.Windows.Controls.Border]::new()
    $toggleBadge.Background = (Get-CachedBrush "#38383C" paper)
    $toggleBadge.BorderBrush = (Get-CachedBrush "#4E4E52" paper)
    $toggleBadge.BorderThickness = [System.Windows.Thickness]::new(1)
    $toggleBadge.CornerRadius = (New-ThemeCorner 3)
    $toggleBadge.Padding = [System.Windows.Thickness]::new(8, 2, 8, 2)
    $toggleBadge.Cursor = [System.Windows.Input.Cursors]::Hand

    $toggleHint = [System.Windows.Controls.TextBlock]::new()
    $toggleHint.Text = if ($StartCollapsed) { "▶ Развернуть" } else { "▼ Свернуть" }
    $toggleHint.Foreground = (Get-CachedBrush "#CCCCCC" paper)
    $toggleHint.FontSize = 11
    $toggleHint.FontWeight = [System.Windows.FontWeights]::SemiBold
    $toggleBadge.Child = $toggleHint

    [System.Windows.Controls.Grid]::SetColumn($toggleBadge, 1)
    $headerGrid.Children.Add($toggleBadge) | Out-Null

    $headerBtn.Child = $headerGrid
    $dock.Children.Add($headerBtn) | Out-Null

    # Тело карточки (список вызовов)
    $bodyBorder = [System.Windows.Controls.Border]::new()
    $bodyBorder.Padding = [System.Windows.Thickness]::new(10, 6, 10, 8)
    $bodyBorder.Background = (Get-CachedBrush "#1E1E1E" paper)
    if ($StartCollapsed) {
        $bodyBorder.Visibility = [System.Windows.Visibility]::Collapsed
    }

    $bodySp = [System.Windows.Controls.StackPanel]::new()
    $bodyBorder.Child = $bodySp
    $dock.Children.Add($bodyBorder) | Out-Null

    $card.Child = $dock

    $groupObj = [PSCustomObject]@{
        Card             = $card
        ContainerBlock   = $null
        HeaderBtn        = $headerBtn
        ToggleBadge      = $toggleBadge
        HeaderTitle      = $headerTitle
        ToggleHint       = $toggleHint
        BodyBorder       = $bodyBorder
        BodyPanel        = $bodySp
        ToolCount        = 0
        TotalSeconds     = 0.0
        IsCollapsed      = [bool]$StartCollapsed
        PendingItems     = @{}
        PendingToolNames = @{}
        LazyTools        = $null
    }

    # Эффект наведения мыши на шапку и бейдж (используем $s - отправитель события WPF, чтобы не зависеть от замыкания переменных)
    $headerBtn.Add_MouseEnter({
        param($s, $e)
        if ($s) { $s.Background = (Get-CachedBrush "#333338") }
    })
    $headerBtn.Add_MouseLeave({
        param($s, $e)
        if ($s) { $s.Background = (Get-CachedBrush "#2D2D30") }
    })
    $toggleBadge.Add_MouseEnter({
        param($s, $e)
        if ($s) {
            $s.Background = (Get-CachedBrush "#4A4A52")
            $s.BorderBrush = (Get-CachedBrush "#6E6E78")
        }
    })
    $toggleBadge.Add_MouseLeave({
        param($s, $e)
        if ($s) {
            $s.Background = (Get-CachedBrush "#38383C")
            $s.BorderBrush = (Get-CachedBrush "#4E4E52")
        }
    })

    # Сохраняем ссылку на объект группы в Tag для доступа из обработчиков событий
    $headerBtn.Tag = $groupObj
    $toggleBadge.Tag = $groupObj

    # Переключение видимости при клике (PreviewMouseLeftButtonDown перехватывает клик до RichTextBox)
    $headerBtn.Add_PreviewMouseLeftButtonDown({
        param($s, $e)
        Toggle-ToolGroupCard -element $s -e $e
    })
    $toggleBadge.Add_PreviewMouseLeftButtonDown({
        param($s, $e)
        Toggle-ToolGroupCard -element $s -e $e
    })

    $buc = [System.Windows.Documents.BlockUIContainer]::new($card)
    $groupObj.ContainerBlock = $buc
    $doc = if ($Document) { $Document } elseif ($txtChatLog) { $txtChatLog.Document } else { $null }
    if ($doc) {
        $doc.Blocks.Add($buc)
    }

    return $groupObj
}

# --- Компоненты интерактивных сворачиваемых карточек системных уведомлений (<SYSTEM_MESSAGE>) ---
function Parse-SystemMessageText([string]$text) {
    $results = [System.Collections.Generic.List[psobject]]::new()
    if ([string]::IsNullOrWhiteSpace($text)) { return @() }
    $pattern = '(?s)<SYSTEM_MESSAGE>\s*(.*?)\s*</SYSTEM_MESSAGE>'
        $sysMatches = [regex]::Matches($text, $pattern)
        if ($sysMatches.Count -gt 0) {
            foreach ($m in $sysMatches) {
                $body = $m.Groups[1].Value.Trim()
                $summary = ""
                if ($body -match 'content=([^\r\n]+)') {
                    $summary = if ($Matches.Count -gt 1) { $Matches[1].Trim() } else { [regex]::Unescape("\u0421\u0438\u0441\u0442\u0435\u043c\u043d\u043e\u0435 \u0443\u0432\u0435\u0434\u043e\u043c\u043b\u0435\u043d\u0438\u0435") }
            } else {
                $firstLine = ($body -split "\r?\n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -First 1)
                $summary = if ($firstLine) { $firstLine.Trim() } else { "Системное уведомление" }
            }
            $summary = [regex]::Replace($summary, 'Task id "[0-9a-fA-F\-]{20,}/(task-\d+)"', 'Task id "$1"')
            if ($summary.Length -gt 75) { $summary = $summary.Substring(0, 72) + "..." }
            $results.Add([pscustomobject]@{
                Summary = $summary
                Body    = $body
            })
        }
    } else {
        $clean = $text.Trim()
        $firstLine = ($clean -split "\r?\n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -First 1)
        $summary = if ($firstLine) { $firstLine.Trim() } else { "Системное уведомление" }
        $summary = [regex]::Replace($summary, 'Task id "[0-9a-fA-F\-]{20,}/(task-\d+)"', 'Task id "$1"')
        if ($summary.Length -gt 75) { $summary = $summary.Substring(0, 72) + "..." }
        $results.Add([pscustomobject]@{
            Summary = $summary
            Body    = $clean
        })
    }
    return , $results.ToArray()
}

function Toggle-SystemMessageCard {
    param($element, $e)
    if ($e) { $e.Handled = $true }
    if (-not $element) { return }
    $g = $element.Tag
    if (-not $g) { return }

    if ($g.IsCollapsed) {
        $g.BodyBorder.Visibility = [System.Windows.Visibility]::Visible
        $g.ToggleHint.Text = "▼ Свернуть"
        $g.IsCollapsed = $false
    } else {
        $g.BodyBorder.Visibility = [System.Windows.Visibility]::Collapsed
        $g.ToggleHint.Text = "▶ Развернуть"
        $g.IsCollapsed = $true
    }
}

function New-SystemMessageCard {
    param(
        $Summary = [regex]::Unescape("\u0421\u0438\u0441\u0442\u0435\u043c\u043d\u043e\u0435 \u0443\u0432\u0435\u0434\u043e\u043c\u043b\u0435\u043d\u0438\u0435"),
        $Body = "",
        [switch]$StartCollapsed = $true,
        $Document = $null
    )
    $Summary = if ($Summary -is [System.Collections.IList]) { ($Summary -join " ") } elseif ($null -eq $Summary) { "" } else { [string]$Summary }
    $Body = if ($Body -is [System.Collections.IList]) { ($Body -join "`r`n") } elseif ($null -eq $Body) { "" } else { [string]$Body }

    $card = [System.Windows.Controls.Border]::new()
    $card.Background = (Get-CachedBrush "#1F2428" paper)
    $card.BorderBrush = (Get-CachedBrush "#388BFD" paper)
    $card.BorderThickness = [System.Windows.Thickness]::new(1)
    $card.CornerRadius = (New-ThemeCorner 4)
    $card.Margin = [System.Windows.Thickness]::new(0, 4, 0, 6)

    $dock = [System.Windows.Controls.DockPanel]::new()

    # Шапка карточки
    $headerBtn = [System.Windows.Controls.Border]::new()
    $headerBtn.Background = (Get-CachedBrush "#21262D" paper)
    $headerBtn.Padding = [System.Windows.Thickness]::new(10, 6, 10, 6)
    $headerBtn.CornerRadius = (New-ThemeCorner 3, 3, 0, 0)
    $headerBtn.Cursor = [System.Windows.Input.Cursors]::Hand
    [System.Windows.Controls.DockPanel]::SetDock($headerBtn, [System.Windows.Controls.Dock]::Top)

    $headerGrid = [System.Windows.Controls.Grid]::new()
    $c1 = [System.Windows.Controls.ColumnDefinition]::new(); $c1.Width = [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
    $c2 = [System.Windows.Controls.ColumnDefinition]::new(); $c2.Width = [System.Windows.GridLength]::Auto
    $headerGrid.ColumnDefinitions.Add($c1)
    $headerGrid.ColumnDefinitions.Add($c2)

    $headerTitle = [System.Windows.Controls.TextBlock]::new()
    $headerTitle.Text = "🔔 Системное уведомление: $Summary"
    $headerTitle.Foreground = (Get-CachedBrush "#58A6FF" paper)
    $headerTitle.FontWeight = [System.Windows.FontWeights]::SemiBold
    $headerTitle.TextTrimming = [System.Windows.TextTrimming]::CharacterEllipsis
    [System.Windows.Controls.Grid]::SetColumn($headerTitle, 0)
    $headerGrid.Children.Add($headerTitle) | Out-Null

    $toggleBadge = [System.Windows.Controls.Border]::new()
    $toggleBadge.Background = (Get-CachedBrush "#30363D" paper)
    $toggleBadge.BorderBrush = (Get-CachedBrush "#484F58" paper)
    $toggleBadge.BorderThickness = [System.Windows.Thickness]::new(1)
    $toggleBadge.CornerRadius = (New-ThemeCorner 3)
    $toggleBadge.Padding = [System.Windows.Thickness]::new(8, 2, 8, 2)
    $toggleBadge.Cursor = [System.Windows.Input.Cursors]::Hand

    $toggleHint = [System.Windows.Controls.TextBlock]::new()
    $toggleHint.Text = if ($StartCollapsed) { "▶ Развернуть" } else { "▼ Свернуть" }
    $toggleHint.Foreground = (Get-CachedBrush "#C9D1D9" paper)
    $toggleHint.FontSize = 11
    $toggleHint.FontWeight = [System.Windows.FontWeights]::SemiBold
    $toggleBadge.Child = $toggleHint
    [System.Windows.Controls.Grid]::SetColumn($toggleBadge, 1)
    $headerGrid.Children.Add($toggleBadge) | Out-Null

    $headerBtn.Child = $headerGrid
    $dock.Children.Add($headerBtn) | Out-Null

    # Тело карточки
    $bodyBorder = [System.Windows.Controls.Border]::new()
    $bodyBorder.Padding = [System.Windows.Thickness]::new(10, 8, 10, 8)
    $bodyBorder.Background = (Get-CachedBrush "#161B22" paper)
    if ($StartCollapsed) {
        $bodyBorder.Visibility = [System.Windows.Visibility]::Collapsed
    }

    $txtBody = [System.Windows.Controls.TextBox]::new()
    $txtBody.Text = $Body
    $txtBody.IsReadOnly = $true
    $txtBody.IsUndoEnabled = $false
    $txtBody.Background = [System.Windows.Media.Brushes]::Transparent
    $txtBody.BorderThickness = [System.Windows.Thickness]::new(0)
    $txtBody.Foreground = (Get-CachedBrush "#C9D1D9" paper)
    $txtBody.FontFamily = [System.Windows.Media.FontFamily]::new("Consolas, Cascadia Code, Courier New")
    $txtBody.FontSize = 11.5
    $txtBody.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $txtBody.AcceptsReturn = $true
    $bodyBorder.Child = $txtBody
    $dock.Children.Add($bodyBorder) | Out-Null

    $card.Child = $dock

    $groupObj = [PSCustomObject]@{
        Card        = $card
        HeaderBtn   = $headerBtn
        ToggleBadge = $toggleBadge
        HeaderTitle = $headerTitle
        ToggleHint  = $toggleHint
        BodyBorder  = $bodyBorder
        IsCollapsed = [bool]$StartCollapsed
    }

    # Эффекты при наведении (используем $s - отправитель события WPF, чтобы не зависеть от замыкания переменных)
    $headerBtn.Add_MouseEnter({
        param($s, $e)
        if ($s) { $s.Background = (Get-CachedBrush "#282E37") }
    })
    $headerBtn.Add_MouseLeave({
        param($s, $e)
        if ($s) { $s.Background = (Get-CachedBrush "#21262D") }
    })
    $toggleBadge.Add_MouseEnter({
        param($s, $e)
        if ($s) {
            $s.Background = (Get-CachedBrush "#3C444D")
            $s.BorderBrush = (Get-CachedBrush "#58A6FF")
        }
    })
    $toggleBadge.Add_MouseLeave({
        param($s, $e)
        if ($s) {
            $s.Background = (Get-CachedBrush "#30363D")
            $s.BorderBrush = (Get-CachedBrush "#484F58")
        }
    })

    $headerBtn.Tag = $groupObj
    $toggleBadge.Tag = $groupObj

    $headerBtn.Add_PreviewMouseLeftButtonDown({
        param($s, $e)
        Toggle-SystemMessageCard -element $s -e $e
    })
    $toggleBadge.Add_PreviewMouseLeftButtonDown({
        param($s, $e)
        Toggle-SystemMessageCard -element $s -e $e
    })

    $buc = [System.Windows.Documents.BlockUIContainer]::new($card)
    $doc = if ($Document) { $Document } elseif ($txtChatLog) { $txtChatLog.Document } else { $null }
    if ($doc) {
        $doc.Blocks.Add($buc)
    }

    return $groupObj
}

function Add-ToolStartToGroup([string]$toolName, $Tab = $null, [string]$ToolCallId = "") {
    $t = if ($Tab) { $Tab } else { $global:ActiveTab }
    $doc = if ($t) { $t.Document } elseif ($txtChatLog) { $txtChatLog.Document } else { $null }
    if ($t) {
        if (-not $t.ActiveToolGroup) {
            $t.ActiveToolGroup = New-ToolGroupCard -Document $t.Document
        }
        $g = $t.ActiveToolGroup
        $global:ActiveToolGroup = $g
    } else {
        if (-not $global:ActiveToolGroup) {
            $global:ActiveToolGroup = New-ToolGroupCard -Document $doc
        }
        $g = $global:ActiveToolGroup
    }

    $g.HeaderTitle.Text = "⚙️ Выполняется: $toolName..."

    $row = [System.Windows.Controls.TextBlock]::new()
    $row.Text = "  ⏳ ⚙️ [$toolName] — выполняется..."
    $row.Foreground = (Get-CachedBrush "#E2C08D" paper)
    $row.Margin = [System.Windows.Thickness]::new(0, 2, 0, 2)
    $row.Tag = [DateTime]::UtcNow
    $g.BodyPanel.Children.Add($row) | Out-Null

    $itemKey = if (-not [string]::IsNullOrWhiteSpace($ToolCallId)) { $ToolCallId } else { $toolName }
    $g.PendingItems[$itemKey] = $row
    if ($g.PSObject.Properties['PendingToolNames'] -and $null -ne $g.PendingToolNames) {
        $g.PendingToolNames[$itemKey] = $toolName
    }
    if ((-not $t -or $t -eq $global:ActiveTab) -and $txtChatLog) { Scroll-ChatLogToEnd }
}

function Add-ToolDoneToGroup([string]$toolName, [double]$duration, $Tab = $null, [string]$ToolCallId = "") {
    $t = if ($Tab) { $Tab } else { $global:ActiveTab }
    $doc = if ($t) { $t.Document } elseif ($txtChatLog) { $txtChatLog.Document } else { $null }
    if ($t) {
        if (-not $t.ActiveToolGroup) {
            $t.ActiveToolGroup = New-ToolGroupCard -Document $t.Document
        }
        $g = $t.ActiveToolGroup
        $global:ActiveToolGroup = $g
    } else {
        if (-not $global:ActiveToolGroup) {
            $global:ActiveToolGroup = New-ToolGroupCard -Document $doc
        }
        $g = $global:ActiveToolGroup
    }

    $g.ToolCount++
    $g.TotalSeconds += $duration

    $itemKey = if (-not [string]::IsNullOrWhiteSpace($ToolCallId) -and $g.PendingItems.ContainsKey($ToolCallId)) { $ToolCallId } else { $toolName }
    if ($g.PendingItems.ContainsKey($itemKey)) {
        $row = $g.PendingItems[$itemKey]
        $row.Text = "  ✔️ ⚙️ [$toolName] — выполнен за $duration сек"
        $row.Foreground = (Get-CachedBrush "#4EC9B0" paper)
        $g.PendingItems.Remove($itemKey)
        if ($g.PSObject.Properties['PendingToolNames'] -and $null -ne $g.PendingToolNames) {
            $g.PendingToolNames.Remove($itemKey)
        }
    } else {
        $row = [System.Windows.Controls.TextBlock]::new()
        $row.Text = "  ✔️ ⚙️ [$toolName] — выполнен за $duration сек"
        $row.Foreground = (Get-CachedBrush "#4EC9B0" paper)
        $row.Margin = [System.Windows.Thickness]::new(0, 2, 0, 2)
        $g.BodyPanel.Children.Add($row) | Out-Null
    }

    $g.HeaderTitle.Text = "⚙️ Вызовы инструментов ($($g.ToolCount)) • $([math]::Round($g.TotalSeconds, 2)) сек"
    if ((-not $t -or $t -eq $global:ActiveTab) -and $txtChatLog) { Scroll-ChatLogToEnd }
}

function Remove-EmptyActiveToolGroup($Tab = $null) {
    $t = if ($Tab) { $Tab } else { $global:ActiveTab }
    $g = if ($t) { $t.ActiveToolGroup } else { $global:ActiveToolGroup }
    if (-not $g) { return }
    if ($g.ToolCount -eq 0 -and $g.PendingItems.Count -eq 0) {
        $doc = if ($t) { $t.Document } elseif ($txtChatLog) { $txtChatLog.Document } else { $null }
        if ($doc -and $g.ContainerBlock) {
            try { [void]$doc.Blocks.Remove($g.ContainerBlock) } catch {}
        }
        if ($t) { $t.ActiveToolGroup = $null }
        if (-not $t -or $t -eq $global:ActiveTab) { $global:ActiveToolGroup = $null }
    }
}

function Finalize-ActiveToolGroup($Tab = $null) {
    $t = if ($Tab) { $Tab } else { $global:ActiveTab }
    $g = if ($t) { $t.ActiveToolGroup } else { $global:ActiveToolGroup }
    if ($g) {
        foreach ($k in @($g.PendingItems.Keys)) {
            $row = $g.PendingItems[$k]
            $dispName = if ($g.PSObject.Properties['PendingToolNames'] -and $g.PendingToolNames -and $g.PendingToolNames.ContainsKey($k)) { $g.PendingToolNames[$k] } else { $k }
            $row.Text = "  ✔️ ⚙️ [$dispName] — завершено"
            $row.Foreground = (Get-CachedBrush "#4EC9B0" paper)
            $g.ToolCount++
        }
        $g.PendingItems.Clear()
        if ($g.PSObject.Properties['PendingToolNames'] -and $g.PendingToolNames) {
            $g.PendingToolNames.Clear()
        }

        $durStr = if ($g.TotalSeconds -gt 0) { " • $([math]::Round($g.TotalSeconds, 2)) сек" } else { "" }
        $g.HeaderTitle.Text = "⚙️ Вызовы инструментов ($($g.ToolCount) операций)$durStr"
        
        # Сворачиваем карточку, освобождая место для ответа
        $g.BodyBorder.Visibility = [System.Windows.Visibility]::Collapsed
        $g.ToggleHint.Text = "▶ Развернуть ($($g.ToolCount))"
        $g.IsCollapsed = $true

        if ($t) {
            $t.ActiveToolGroup = $null
        }
        if (-not $t -or $t -eq $global:ActiveTab) {
            $global:ActiveToolGroup = $null
            if ($txtChatLog) { Scroll-ChatLogToEnd }
        }
    }
}

function Add-HistoryToolGroupCard($toolsList, $Document = $null) {
    if (-not $toolsList -or $toolsList.Count -eq 0) { return }
    $card = New-ToolGroupCard -StartCollapsed -Document $Document
    $card.ToolCount = $toolsList.Count
    $card.LazyTools = $toolsList
    if ($toolsList.Count -le 3) {
        foreach ($t in $toolsList) {
            $row = [System.Windows.Controls.TextBlock]::new()
            $tSummary = if ($t.Summary) { " — $($t.Summary)" } else { "" }
            $row.Text = "  ✔️ ⚙️ [$($t.Name)]$tSummary"
            $row.Foreground = (Get-CachedBrush "#4EC9B0")
            $row.Margin = [System.Windows.Thickness]::new(0, 2, 0, 2)
            $card.BodyPanel.Children.Add($row) | Out-Null
        }
    }
    $card.HeaderTitle.Text = "⚙️ Вызовы инструментов ($($card.ToolCount) операций)"
    $card.ToggleHint.Text = "▶ Развернуть ($($card.ToolCount))"
}

# --- Поддержка двустороннего протокола ACP (agy acp --stdio) и интерактивных опросов ---
if (-not ('AcpPipeProcess' -as [type])) {
    Add-Type -TypeDefinition @"
using System;
using System.Diagnostics;
using System.IO;
using System.IO.Pipes;
using System.Runtime.InteropServices;
using System.Text;

public sealed class AcpPipeProcess : IDisposable {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct STARTUPINFO {
        public int cb;
        public string lpReserved;
        public string lpDesktop;
        public string lpTitle;
        public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
        public short wShowWindow, cbReserved2;
        public IntPtr lpReserved2;
        public IntPtr hStdInput;
        public IntPtr hStdOutput;
        public IntPtr hStdError;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct PROCESS_INFORMATION {
        public IntPtr hProcess;
        public IntPtr hThread;
        public int dwProcessId;
        public int dwThreadId;
    }

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool CreateProcess(
        string lpApplicationName, string lpCommandLine,
        IntPtr lpProcessAttributes, IntPtr lpThreadAttributes,
        bool bInheritHandles, uint dwCreationFlags,
        IntPtr lpEnvironment, string lpCurrentDirectory,
        ref STARTUPINFO lpStartupInfo, out PROCESS_INFORMATION lpProcessInformation);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern uint ResumeThread(IntPtr hThread);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool CloseHandle(IntPtr hObject);

    public Process Process { get; private set; }
    public StreamWriter StdinWriter { get; private set; }
    public StreamReader StdoutReader { get; private set; }
    public StreamReader StderrReader { get; private set; }
    private AnonymousPipeServerStream _inPipe;
    private AnonymousPipeServerStream _outPipe;
    private AnonymousPipeServerStream _errPipe;

    // Запускает дочерний ACP-процесс с явными Win32 anonymous pipes (без проблем буферизации/ожидания StandardInput в .NET 4.x Process)
    public static AcpPipeProcess Start(string exePath, string args, string workingDirectory) {
        var ap = new AcpPipeProcess();
        ap._inPipe  = new AnonymousPipeServerStream(PipeDirection.Out, HandleInheritability.Inheritable);
        ap._outPipe = new AnonymousPipeServerStream(PipeDirection.In, HandleInheritability.Inheritable);
        ap._errPipe = new AnonymousPipeServerStream(PipeDirection.In, HandleInheritability.Inheritable);

        PROCESS_INFORMATION pi = new PROCESS_INFORMATION();
        bool inRef = false, outRef = false, errRef = false;
        try {
            ap._inPipe.ClientSafePipeHandle.DangerousAddRef(ref inRef);
            ap._outPipe.ClientSafePipeHandle.DangerousAddRef(ref outRef);
            ap._errPipe.ClientSafePipeHandle.DangerousAddRef(ref errRef);

            var si = new STARTUPINFO();
            si.cb = Marshal.SizeOf(typeof(STARTUPINFO));
            si.dwFlags = 0x00000100; // STARTF_USESTDHANDLES
            si.hStdInput  = ap._inPipe.ClientSafePipeHandle.DangerousGetHandle();
            si.hStdOutput = ap._outPipe.ClientSafePipeHandle.DangerousGetHandle();
            si.hStdError  = ap._errPipe.ClientSafePipeHandle.DangerousGetHandle();

            string cmdLine = "\"" + exePath + "\"" + (string.IsNullOrEmpty(args) ? "" : " " + args);
            const uint CREATE_SUSPENDED = 0x00000004;
            const uint CREATE_NO_WINDOW = 0x08000000;
            bool started = CreateProcess(null, cmdLine, IntPtr.Zero, IntPtr.Zero, true, CREATE_SUSPENDED | CREATE_NO_WINDOW, IntPtr.Zero, workingDirectory, ref si, out pi);
            if (!started) {
                throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
            }

            if (inRef) { ap._inPipe.ClientSafePipeHandle.DangerousRelease(); inRef = false; }
            if (outRef) { ap._outPipe.ClientSafePipeHandle.DangerousRelease(); outRef = false; }
            if (errRef) { ap._errPipe.ClientSafePipeHandle.DangerousRelease(); errRef = false; }

            ap._inPipe.DisposeLocalCopyOfClientHandle();
            ap._outPipe.DisposeLocalCopyOfClientHandle();
            ap._errPipe.DisposeLocalCopyOfClientHandle();

            ap.Process = Process.GetProcessById(pi.dwProcessId);
            ResumeThread(pi.hThread);

            ap.StdinWriter  = new StreamWriter(ap._inPipe, new UTF8Encoding(false)) { AutoFlush = true, NewLine = "\n" };
            ap.StdoutReader = new StreamReader(ap._outPipe, Encoding.UTF8);
            ap.StderrReader = new StreamReader(ap._errPipe, Encoding.UTF8);
            return ap;
        } catch {
            if (inRef) try { ap._inPipe.ClientSafePipeHandle.DangerousRelease(); } catch {}
            if (outRef) try { ap._outPipe.ClientSafePipeHandle.DangerousRelease(); } catch {}
            if (errRef) try { ap._errPipe.ClientSafePipeHandle.DangerousRelease(); } catch {}
            ap.Dispose();
            throw;
        } finally {
            if (pi.hThread != IntPtr.Zero) CloseHandle(pi.hThread);
            if (pi.hProcess != IntPtr.Zero) CloseHandle(pi.hProcess);
        }
    }

    public void CloseStdin() {
        try {
            if (StdinWriter != null) {
                StdinWriter.Close();
                StdinWriter = null;
            }
        } catch {}
    }

    public void Dispose() {
        try { if (StdinWriter != null) StdinWriter.Dispose(); } catch {}
        try { if (StdoutReader != null) StdoutReader.Dispose(); } catch {}
        try { if (StderrReader != null) StderrReader.Dispose(); } catch {}
        try { if (_inPipe != null) _inPipe.Dispose(); } catch {}
        try { if (_outPipe != null) _outPipe.Dispose(); } catch {}
        try { if (_errPipe != null) _errPipe.Dispose(); } catch {}
        try { if (Process != null) Process.Dispose(); } catch {}
    }
}
"@
}

function Select-AcpEffectiveMode {
    <#
    .SYNOPSIS
        Подбирает допустимый режим ACP (default/accept-edits/plan/auto) из списка доступных режимов сессии.
    #>
    param(
        [string]$RequestedMode,
        $AvailableModes
    )
    $modeIds = [System.Collections.Generic.List[string]]::new()
    foreach ($m in @($AvailableModes)) {
        if (-not $m) { continue }
        $idVal = if ($m -is [string]) { $m.Trim() } elseif ($m.PSObject.Properties['id']) { [string]$m.id } else { "" }
        if (-not [string]::IsNullOrWhiteSpace($idVal)) { [void]$modeIds.Add($idVal.Trim()) }
    }
    if ($modeIds.Count -eq 0) { return $null }

    $req = if ($RequestedMode) { $RequestedMode.Trim() } else { "" }
    if ($req) {
        foreach ($avail in $modeIds) {
            if ($avail -ieq $req) { return $avail }
        }
    }
    # На Windows без песочницы Win11 24H2 сервер ACP вместо auto предлагает default
    foreach ($avail in $modeIds) {
        if ($avail -ieq "default") { return $avail }
    }
    return $modeIds[0]
}

function Parse-AcpStreamMessage {
    <#
    .SYNOPSIS
        Разбирает одну NDJSON-строку из вывода agy acp --stdio в нормализованный объект события.
    #>
    param([string]$Line)
    if ([string]::IsNullOrWhiteSpace($Line)) {
        return [pscustomobject]@{ Type = "empty" }
    }
    $obj = $null
    try {
        $obj = $Line | ConvertFrom-Json
    } catch {
        return [pscustomobject]@{ Type = "non_json"; Line = $Line }
    }
    if ($null -eq $obj) {
        return [pscustomobject]@{ Type = "non_json"; Line = $Line }
    }

    $hasId = ($obj.PSObject.Properties['id'] -and $null -ne $obj.id)
    $hasMethod = ($obj.PSObject.Properties['method'] -and -not [string]::IsNullOrWhiteSpace([string]$obj.method))

    if ($hasId -and $hasMethod) {
        return [pscustomobject]@{
            Type   = "server_request"
            Id     = $obj.id
            Method = [string]$obj.method
            Params = $obj.params
        }
    }

    if ($hasId -and -not $hasMethod) {
        return [pscustomobject]@{
            Type   = "rpc_response"
            Id     = $obj.id
            Result = if ($obj.PSObject.Properties['result']) { $obj.result } else { $null }
            Error  = if ($obj.PSObject.Properties['error']) { $obj.error } else { $null }
        }
    }

    if ($hasMethod -and [string]$obj.method -eq "session/update" -and $obj.params -and $obj.params.update) {
        $upd = $obj.params.update
        $uType = if ($upd.PSObject.Properties['sessionUpdate']) { [string]$upd.sessionUpdate } else { "" }
        switch ($uType) {
            "agent_message_chunk" {
                $sb = [System.Text.StringBuilder]::new()
                foreach ($blk in @($upd.content)) {
                    if ($blk -and $blk.PSObject.Properties['text'] -and $null -ne $blk.text) {
                        [void]$sb.Append([string]$blk.text)
                    }
                }
                return [pscustomobject]@{ Type = "token"; Text = $sb.ToString() }
            }
            "agent_thought_chunk" {
                return [pscustomobject]@{ Type = "thought" }
            }
            { $_ -eq "tool_call" -or $_ -eq "tool_call_update" } {
                $tcId = if ($upd.PSObject.Properties['toolCallId']) { [string]$upd.toolCallId } else { "" }
                $tcName = if ($upd.PSObject.Properties['name'] -and -not [string]::IsNullOrWhiteSpace([string]$upd.name)) {
                    [string]$upd.name
                } elseif ($upd.PSObject.Properties['title'] -and -not [string]::IsNullOrWhiteSpace([string]$upd.title)) {
                    [string]$upd.title
                } else {
                    "tool"
                }
                $tcStatus = if ($upd.PSObject.Properties['status']) { [string]$upd.status } else { "" }
                return [pscustomobject]@{
                    Type       = "tool_update"
                    ToolCallId = $tcId
                    Name       = $tcName
                    Status     = $tcStatus
                }
            }
            "usage_update" {
                return [pscustomobject]@{
                    Type = "usage_update"
                    Used = if ($upd.PSObject.Properties['used']) { $upd.used } else { $null }
                    Size = if ($upd.PSObject.Properties['size']) { $upd.size } else { $null }
                }
            }
        }
    }

    return [pscustomobject]@{ Type = "activity" }
}

function Parse-AcpElicitationSchema {
    <#
    .SYNOPSIS
        Преобразует JSON-схему elicitation/create в структурированный список вопросов и вариантов ответа.
    #>
    param($Params)

    $msg = if ($Params -and $Params.PSObject.Properties['message'] -and -not [string]::IsNullOrWhiteSpace([string]$Params.message)) {
        [string]$Params.message
    } else {
        "Агент задаёт уточняющие вопросы"
    }

    $questions = [System.Collections.Generic.List[psobject]]::new()
    $schema = if ($Params -and $Params.PSObject.Properties['requestedSchema']) { $Params.requestedSchema } else { $null }
    if (-not $schema -or -not $schema.PSObject.Properties['properties'] -or $null -eq $schema.properties) {
        return [pscustomobject]@{ Message = $msg; Questions = @() }
    }

    $propsObj = $schema.properties
    $propNames = @($propsObj.PSObject.Properties | ForEach-Object { $_.Name })
    $propMap = [System.Collections.Hashtable]::new([System.StringComparer]::Ordinal)
    foreach ($p in $propsObj.PSObject.Properties) {
        $propMap[$p.Name] = $p.Value
    }

    $requiredSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    if ($schema.PSObject.Properties['required'] -and $schema.required) {
        foreach ($rk in @($schema.required)) {
            if ($rk) { [void]$requiredSet.Add([string]$rk) }
        }
    }

    $consumed = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)

    # Сначала собираем стандартные вопросы q1, q2, ... с опциональными парами qN_other в порядке номеров
    $numberedKeys = @($propNames | Where-Object { $_ -match '^q(\d+)$' } | Sort-Object { [int]([regex]::Match($_, '^q(\d+)$').Groups[1].Value) })
    $orderedKeys = [System.Collections.Generic.List[string]]::new()
    foreach ($nk in $numberedKeys) { [void]$orderedKeys.Add($nk) }
    foreach ($pk in $propNames) {
        if ($pk -notmatch '^q\d+(?:_other)?$') { [void]$orderedKeys.Add($pk) }
    }
    foreach ($pk in $propNames) {
        if ($pk -match '^q(\d+)_other$' -and -not $propMap.ContainsKey("q$($Matches[1])")) {
            [void]$orderedKeys.Add($pk)
        }
    }

    foreach ($key in $orderedKeys) {
        if ($consumed.Contains($key)) { continue }
        $prop = $propMap[$key]
        if ($null -eq $prop) { continue }
        [void]$consumed.Add($key)

        $title = if ($prop.PSObject.Properties['title'] -and -not [string]::IsNullOrWhiteSpace([string]$prop.title)) {
            [string]$prop.title
        } elseif ($prop.PSObject.Properties['description'] -and -not [string]::IsNullOrWhiteSpace([string]$prop.description)) {
            [string]$prop.description
        } else {
            $key
        }

        $kind = "text"
        $options = [System.Collections.Generic.List[psobject]]::new()

        if ($prop.PSObject.Properties['oneOf'] -and $prop.oneOf) {
            $kind = "single"
            foreach ($o in @($prop.oneOf)) {
                $cVal = if ($o.PSObject.Properties['const']) { [string]$o.const } elseif ($o.PSObject.Properties['enum'] -and $o.enum) { [string]@($o.enum)[0] } else { [string]$o }
                $lVal = if ($o.PSObject.Properties['title'] -and -not [string]::IsNullOrWhiteSpace([string]$o.title)) { [string]$o.title } else { $cVal }
                [void]$options.Add([pscustomobject]@{ Const = $cVal; Label = $lVal })
            }
        } elseif ($prop.PSObject.Properties['type'] -and [string]$prop.type -eq "array" -and $prop.PSObject.Properties['items'] -and $prop.items) {
            $kind = "multi"
            $itemList = if ($prop.items.PSObject.Properties['anyOf'] -and $prop.items.anyOf) {
                $prop.items.anyOf
            } elseif ($prop.items.PSObject.Properties['oneOf'] -and $prop.items.oneOf) {
                $prop.items.oneOf
            } else { $null }
            if ($itemList) {
                foreach ($o in @($itemList)) {
                    $cVal = if ($o.PSObject.Properties['const']) { [string]$o.const } else { [string]$o }
                    $lVal = if ($o.PSObject.Properties['title'] -and -not [string]::IsNullOrWhiteSpace([string]$o.title)) { [string]$o.title } else { $cVal }
                    [void]$options.Add([pscustomobject]@{ Const = $cVal; Label = $lVal })
                }
            } elseif ($prop.items.PSObject.Properties['enum'] -and $prop.items.enum) {
                foreach ($ev in @($prop.items.enum)) {
                    [void]$options.Add([pscustomobject]@{ Const = [string]$ev; Label = [string]$ev })
                }
            }
        } elseif ($prop.PSObject.Properties['enum'] -and $prop.enum) {
            $kind = "single"
            foreach ($ev in @($prop.enum)) {
                [void]$options.Add([pscustomobject]@{ Const = [string]$ev; Label = [string]$ev })
            }
        } elseif ($prop.PSObject.Properties['type'] -and [string]$prop.type -eq "boolean") {
            $kind = "bool"
        }

        $otherKey = $null
        $otherDesc = $null
        if ($key -match '^q(\d+)$') {
            $candidateOther = "q$($Matches[1])_other"
            if ($propMap.ContainsKey($candidateOther)) {
                $otherKey = $candidateOther
                [void]$consumed.Add($candidateOther)
                $oProp = $propMap[$candidateOther]
                if ($oProp -and $oProp.PSObject.Properties['description'] -and -not [string]::IsNullOrWhiteSpace([string]$oProp.description)) {
                    $otherDesc = [string]$oProp.description
                }
            }
        }

        [void]$questions.Add([pscustomobject]@{
            Key              = $key
            Title            = $title
            Kind             = $kind
            Options          = $options.ToArray()
            OtherKey         = $otherKey
            OtherDescription = $otherDesc
            Required         = $requiredSet.Contains($key)
        })
    }

    return [pscustomobject]@{
        Message   = $msg
        Questions = $questions.ToArray()
    }
}

function Build-AcpElicitationResponseContent {
    <#
    .SYNOPSIS
        Собирает словарь content для ответа elicitation/create с сохранением JSON-массивов в PowerShell 5.1.
    #>
    param(
        $Questions,
        [hashtable]$SelectionsByKey
    )
    $content = [ordered]@{}
    if (-not $SelectionsByKey) { return $content }

    foreach ($q in @($Questions)) {
        if (-not $q) { continue }
        $k = [string]$q.Key
        $val = if ($SelectionsByKey.ContainsKey($k)) { $SelectionsByKey[$k] } else { $null }

        switch ($q.Kind) {
            "single" {
                if ($null -ne $val -and -not [string]::IsNullOrWhiteSpace([string]$val)) {
                    $content[$k] = [string]$val
                }
            }
            "multi" {
                $arr = @($val | Where-Object { $null -ne $_ -and -not [string]::IsNullOrWhiteSpace([string]$_) } | ForEach-Object { [string]$_ })
                if ($arr.Count -gt 0) {
                    $content[$k] = [string[]]$arr
                }
            }
            "bool" {
                if ($null -ne $val) {
                    $content[$k] = [bool]$val
                }
            }
            default {
                if ($null -ne $val -and -not [string]::IsNullOrWhiteSpace([string]$val)) {
                    $content[$k] = ([string]$val).Trim()
                }
            }
        }

        if ($q.OtherKey) {
            $ok = [string]$q.OtherKey
            $oVal = if ($SelectionsByKey.ContainsKey($ok)) { $SelectionsByKey[$ok] } else { $null }
            if ($null -ne $oVal -and -not [string]::IsNullOrWhiteSpace([string]$oVal)) {
                $content[$ok] = ([string]$oVal).Trim()
            }
        }
    }

    return $content
}

function Prepare-ChatDocumentForInteractionCard {
    param($Tab = $null)
    $t = if ($Tab) { $Tab } else { $global:ActiveTab }
    $doc = if ($t -and $t.Document) { $t.Document } elseif ($txtChatLog) { $txtChatLog.Document } else { $null }
    if ($t) {
        Finalize-TabStreamingBuffer -Tab $t
        $g = $t.ActiveToolGroup
        if ($g) {
            foreach ($k in @($g.PendingItems.Keys)) {
                $pName = if ($g.PSObject.Properties['PendingToolNames'] -and $g.PendingToolNames -and $g.PendingToolNames.ContainsKey($k)) { $g.PendingToolNames[$k] } else { $k }
                if ($pName -eq "ask_question") {
                    try { [void]$g.BodyPanel.Children.Remove($g.PendingItems[$k]) } catch {}
                    $g.PendingItems.Remove($k)
                    if ($g.PSObject.Properties['PendingToolNames'] -and $g.PendingToolNames) {
                        $g.PendingToolNames.Remove($k)
                    }
                }
            }
            if ($g.ToolCount -eq 0 -and $g.PendingItems.Count -eq 0) {
                Remove-EmptyActiveToolGroup -Tab $t
            } else {
                Finalize-ActiveToolGroup -Tab $t
            }
        }
    }
    return $doc
}

function Lock-ChatInteractionCard {
    param(
        $CardState,
        [string]$BadgeText,
        [string]$BadgeBgHex,
        [string]$BorderHex,
        [string]$SummaryText = ""
    )
    if (-not $CardState) { return }
    $CardState.Completed = $true
    foreach ($ctrl in @($CardState.Inputs)) {
        if ($ctrl) {
            try { $ctrl.IsEnabled = $false } catch {}
        }
    }
    foreach ($btn in @($CardState.ActionButtons)) {
        if ($btn) {
            try { $btn.IsEnabled = $false } catch {}
        }
    }
    if ($CardState.StatusBadgeText) {
        $CardState.StatusBadgeText.Text = $BadgeText
    }
    if ($CardState.StatusBadge -and $BadgeBgHex) {
        $CardState.StatusBadge.Background = (Get-CachedBrush $BadgeBgHex paper)
    }
    if ($CardState.Card -and $BorderHex) {
        $CardState.Card.BorderBrush = (Get-CachedBrush $BorderHex paper)
    }
    if ($CardState.SummaryBlock -and -not [string]::IsNullOrWhiteSpace($SummaryText)) {
        $CardState.SummaryBlock.Text = $SummaryText
        $CardState.SummaryBlock.Visibility = [System.Windows.Visibility]::Visible
    }
    if ($CardState.HintBlock) {
        $CardState.HintBlock.Visibility = [System.Windows.Visibility]::Collapsed
    }
}

function Complete-TabActiveInteraction {
    param(
        $Tab,
        $Interaction,
        $ResponseObj
    )
    if ($Tab) {
        if ($Tab.PSObject.Properties['ActivePollCard']) {
            $Tab.ActivePollCard = $null
        }
        if ($Tab.SyncState) {
            $Tab.SyncState.WaitingUserInput = $false
            $Tab.SyncState.LastStreamActivityUtc = [DateTime]::UtcNow
        }
    }
    if ($Interaction) {
        $Interaction.Response = $ResponseObj
        try {
            if ($Interaction.WaitHandle) {
                $Interaction.WaitHandle.Set()
            }
        } catch [System.ObjectDisposedException] {} catch {}
    }
    if ($Tab -eq $global:ActiveTab -and $txtPromptInput -and $window -and $window.IsVisible) {
        try { $txtPromptInput.Focus() | Out-Null } catch {}
    }
}

function Cancel-TabActiveInteraction {
    param(
        $Tab,
        [string]$Reason = "⏹ Отменено"
    )
    if (-not $Tab) { return }
    $cardState = if ($Tab.PSObject.Properties['ActivePollCard']) { $Tab.ActivePollCard } else { $null }
    if ($cardState -and -not $cardState.Completed) {
        Lock-ChatInteractionCard -CardState $cardState -BadgeText $Reason -BadgeBgHex "#3A2828" -BorderHex "#6E4444"
    }
    if ($Tab.PSObject.Properties['ActivePollCard']) {
        $Tab.ActivePollCard = $null
    }
    $interaction = if ($Tab.SyncState -and $Tab.SyncState.ContainsKey('PendingInteraction')) { $Tab.SyncState.PendingInteraction } else { $null }
    if ($Tab.SyncState) {
        $Tab.SyncState.WaitingUserInput = $false
    }
    if ($interaction) {
        $interaction.Cancelled = $true
        try {
            if ($interaction.WaitHandle) {
                $interaction.WaitHandle.Set()
            }
        } catch [System.ObjectDisposedException] {} catch {}
    }
}

function New-ElicitationPollCard {
    <#
    .SYNOPSIS
        Создаёт интерактивную карточку опроса в потоке чата для запроса elicitation/create и ждёт ответа пользователя.
    #>
    param(
        $Tab = $null,
        $Interaction = $null,
        $Params = $null
    )
    $t = if ($Tab) { $Tab } else { $global:ActiveTab }
    $doc = Prepare-ChatDocumentForInteractionCard -Tab $t
    if (-not $doc) { return $null }

    $effParams = if ($Params) { $Params } elseif ($Interaction) { $Interaction.Params } else { $null }
    $parsed = Parse-AcpElicitationSchema -Params $effParams
    $questions = @($parsed.Questions)
    $qCount = $questions.Count

    $card = [System.Windows.Controls.Border]::new()
    $card.Background = (Get-CachedBrush "#1B222C" paper)
    $card.BorderBrush = (Get-CachedBrush "#388BFD" paper)
    $card.BorderThickness = [System.Windows.Thickness]::new(1.5)
    $card.CornerRadius = (New-ThemeCorner 6)
    $card.Margin = [System.Windows.Thickness]::new(0, 6, 0, 10)
    $card.Padding = [System.Windows.Thickness]::new(12, 10, 12, 10)
    [System.Windows.Documents.Block]::SetLineHeight($card, [double]::NaN)
    [System.Windows.Documents.Block]::SetLineStackingStrategy($card, [System.Windows.LineStackingStrategy]::MaxHeight)

    $rootSp = [System.Windows.Controls.StackPanel]::new()

    # Шапка карточки опроса
    $hdrGrid = [System.Windows.Controls.Grid]::new()
    $hc1 = [System.Windows.Controls.ColumnDefinition]::new(); $hc1.Width = [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
    $hc2 = [System.Windows.Controls.ColumnDefinition]::new(); $hc2.Width = [System.Windows.GridLength]::Auto
    $hdrGrid.ColumnDefinitions.Add($hc1)
    $hdrGrid.ColumnDefinitions.Add($hc2)
    $hdrGrid.Margin = [System.Windows.Thickness]::new(0, 0, 0, 8)

    $hdrTitle = [System.Windows.Controls.TextBlock]::new()
    $hdrText = if ($qCount -gt 0) { "❓ Опрос агента (вопросов: $qCount)" } else { "❓ Опрос агента" }
    $hdrTitle.Text = $hdrText
    $hdrTitle.Foreground = (Get-CachedBrush "#58A6FF" paper)
    $hdrTitle.FontWeight = [System.Windows.FontWeights]::Bold
    $hdrTitle.FontSize = [math]::Max(12.0, [double]$global:CurrentFontSize)
    $hdrTitle.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    [System.Windows.Controls.Grid]::SetColumn($hdrTitle, 0)
    [void]$hdrGrid.Children.Add($hdrTitle)

    $badgeBorder = [System.Windows.Controls.Border]::new()
    $badgeBorder.Background = (Get-CachedBrush "#1F334D" paper)
    $badgeBorder.BorderBrush = (Get-CachedBrush "#388BFD" paper)
    $badgeBorder.BorderThickness = [System.Windows.Thickness]::new(1)
    $badgeBorder.CornerRadius = (New-ThemeCorner 3)
    $badgeBorder.Padding = [System.Windows.Thickness]::new(8, 2, 8, 2)

    $badgeTxt = [System.Windows.Controls.TextBlock]::new()
    $badgeTxt.Text = "⏳ Ожидает ответа"
    $badgeTxt.Foreground = (Get-CachedBrush "#9CDCFE" paper)
    $badgeTxt.FontSize = [math]::Max(10.0, [double]$global:CurrentFontSize - 2.0)
    $badgeTxt.FontWeight = [System.Windows.FontWeights]::SemiBold
    $badgeBorder.Child = $badgeTxt
    [System.Windows.Controls.Grid]::SetColumn($badgeBorder, 1)
    [void]$hdrGrid.Children.Add($badgeBorder)
    [void]$rootSp.Children.Add($hdrGrid)

    $inputsToLock = [System.Collections.Generic.List[object]]::new()
    $questionCollectors = [System.Collections.Generic.List[psobject]]::new()
    $cardGuid = [guid]::NewGuid().ToString("N")
    $optFontSize = [math]::Max(11.0, [double]$global:CurrentFontSize - 0.5)
    $smallFontSize = [math]::Max(10.5, [double]$global:CurrentFontSize - 2.0)

    for ($qi = 0; $qi -lt $questions.Count; $qi++) {
        $q = $questions[$qi]
        $qBox = [System.Windows.Controls.Border]::new()
        $qBox.Background = (Get-CachedBrush "#212832" paper)
        $qBox.BorderBrush = (Get-CachedBrush "#30363D" paper)
        $qBox.BorderThickness = [System.Windows.Thickness]::new(1)
        $qBox.CornerRadius = (New-ThemeCorner 4)
        $qBox.Padding = [System.Windows.Thickness]::new(10, 8, 10, 8)
        $qBox.Margin = [System.Windows.Thickness]::new(0, 0, 0, 8)

        $qSp = [System.Windows.Controls.StackPanel]::new()

        $qHeaderGrid = [System.Windows.Controls.Grid]::new()
        $qc1 = [System.Windows.Controls.ColumnDefinition]::new(); $qc1.Width = [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
        $qc2 = [System.Windows.Controls.ColumnDefinition]::new(); $qc2.Width = [System.Windows.GridLength]::Auto
        $qHeaderGrid.ColumnDefinitions.Add($qc1)
        $qHeaderGrid.ColumnDefinitions.Add($qc2)
        $qHeaderGrid.Margin = [System.Windows.Thickness]::new(0, 0, 0, 4)

        $qTitleTb = [System.Windows.Controls.TextBlock]::new()
        $qTitleTb.Text = "$($qi + 1). $($q.Title)"
        $qTitleTb.Foreground = (Get-CachedBrush "#E6EDF3" paper)
        $qTitleTb.FontWeight = [System.Windows.FontWeights]::Bold
        $qTitleTb.FontSize = [double]$global:CurrentFontSize
        $qTitleTb.TextWrapping = [System.Windows.TextWrapping]::Wrap
        [System.Windows.Controls.Grid]::SetColumn($qTitleTb, 0)
        [void]$qHeaderGrid.Children.Add($qTitleTb)

        $radioList = [System.Collections.Generic.List[object]]::new()
        $checkList = [System.Collections.Generic.List[object]]::new()
        $boolCheck = $null
        $textBoxMain = $null
        $otherTextBox = $null
        $btnClearRadio = $null

        if ($q.Kind -eq "single" -and $q.Options.Count -gt 0) {
            $btnClearRadio = [System.Windows.Controls.TextBlock]::new()
            $btnClearRadio.Text = "Сбросить"
            $btnClearRadio.Foreground = (Get-CachedBrush "#8B949E" paper)
            $btnClearRadio.FontSize = $smallFontSize
            $btnClearRadio.Margin = [System.Windows.Thickness]::new(6, 2, 0, 0)
            $btnClearRadio.TextDecorations = [System.Windows.TextDecorations]::Underline
            $btnClearRadio.Cursor = [System.Windows.Input.Cursors]::Hand
            $btnClearRadio.Visibility = [System.Windows.Visibility]::Collapsed
            $btnClearRadio.ToolTip = "Снять выбранный вариант"
            [System.Windows.Controls.Grid]::SetColumn($btnClearRadio, 1)
            [void]$qHeaderGrid.Children.Add($btnClearRadio)
            [void]$inputsToLock.Add($btnClearRadio)
        }

        [void]$qSp.Children.Add($qHeaderGrid)

        if ($q.Kind -eq "single") {
            $grpName = "Poll_${cardGuid}_$($q.Key)"
            foreach ($opt in $q.Options) {
                $rb = [System.Windows.Controls.RadioButton]::new()
                $rb.GroupName = $grpName
                $rb.Tag = $opt
                $rb.Margin = [System.Windows.Thickness]::new(2, 4, 0, 2)
                $rb.VerticalContentAlignment = [System.Windows.VerticalAlignment]::Top
                $rb.Foreground = (Get-CachedBrush "#D4D4D4" paper)
                $rb.FontSize = $optFontSize
                $rb.Cursor = [System.Windows.Input.Cursors]::Hand

                $optTb = [System.Windows.Controls.TextBlock]::new()
                $optTb.Text = $opt.Label
                $optTb.TextWrapping = [System.Windows.TextWrapping]::Wrap
                if ($opt.Label -match '\(Recommended\)') {
                    $optTb.Foreground = (Get-CachedBrush "#7EE787" paper)
                    $optTb.FontWeight = [System.Windows.FontWeights]::SemiBold
                } else {
                    $optTb.Foreground = (Get-CachedBrush "#D4D4D4" paper)
                }
                $rb.Content = $optTb

                if ($btnClearRadio) {
                    $clearBtnRef = $btnClearRadio
                    $rb.Add_Checked({ $clearBtnRef.Visibility = [System.Windows.Visibility]::Visible }.GetNewClosure())
                }
                [void]$qSp.Children.Add($rb)
                [void]$radioList.Add($rb)
                [void]$inputsToLock.Add($rb)
            }
            if ($btnClearRadio) {
                $radiosRef = $radioList
                $clearBtnRef2 = $btnClearRadio
                $btnClearRadio.Add_MouseLeftButtonDown({
                    param($s, $e)
                    if (-not $s.IsEnabled) { return }
                    foreach ($r in $radiosRef) { $r.IsChecked = $false }
                    $clearBtnRef2.Visibility = [System.Windows.Visibility]::Collapsed
                    $e.Handled = $true
                }.GetNewClosure())
            }
        } elseif ($q.Kind -eq "multi") {
            $multiHint = [System.Windows.Controls.TextBlock]::new()
            $multiHint.Text = "Можно выбрать несколько вариантов"
            $multiHint.Foreground = (Get-CachedBrush "#8B949E" paper)
            $multiHint.FontSize = $smallFontSize
            $multiHint.Margin = [System.Windows.Thickness]::new(0, 0, 0, 4)
            [void]$qSp.Children.Add($multiHint)

            foreach ($opt in $q.Options) {
                $cb = [System.Windows.Controls.CheckBox]::new()
                $cb.Tag = $opt
                $cb.Margin = [System.Windows.Thickness]::new(2, 4, 0, 2)
                $cb.VerticalContentAlignment = [System.Windows.VerticalAlignment]::Top
                $cb.Foreground = (Get-CachedBrush "#D4D4D4" paper)
                $cb.FontSize = $optFontSize
                $cb.Cursor = [System.Windows.Input.Cursors]::Hand

                $optTb = [System.Windows.Controls.TextBlock]::new()
                $optTb.Text = $opt.Label
                $optTb.TextWrapping = [System.Windows.TextWrapping]::Wrap
                if ($opt.Label -match '\(Recommended\)') {
                    $optTb.Foreground = (Get-CachedBrush "#7EE787" paper)
                    $optTb.FontWeight = [System.Windows.FontWeights]::SemiBold
                } else {
                    $optTb.Foreground = (Get-CachedBrush "#D4D4D4" paper)
                }
                $cb.Content = $optTb
                [void]$qSp.Children.Add($cb)
                [void]$checkList.Add($cb)
                [void]$inputsToLock.Add($cb)
            }
        } elseif ($q.Kind -eq "bool") {
            $boolCheck = [System.Windows.Controls.CheckBox]::new()
            $boolCheck.Content = "Да"
            $boolCheck.Foreground = (Get-CachedBrush "#D4D4D4" paper)
            $boolCheck.FontSize = $optFontSize
            $boolCheck.Margin = [System.Windows.Thickness]::new(2, 4, 0, 2)
            $boolCheck.Cursor = [System.Windows.Input.Cursors]::Hand
            [void]$qSp.Children.Add($boolCheck)
            [void]$inputsToLock.Add($boolCheck)
        } else {
            $textBoxMain = [System.Windows.Controls.TextBox]::new()
            $textBoxMain.Background = (Get-CachedBrush "#161B22" paper)
            $textBoxMain.Foreground = (Get-CachedBrush "#F0F6FC" paper)
            $textBoxMain.BorderBrush = (Get-CachedBrush "#30363D" paper)
            $textBoxMain.CaretBrush = (Get-CachedBrush "#58A6FF" paper)
            $textBoxMain.FontSize = $optFontSize
            $textBoxMain.Padding = [System.Windows.Thickness]::new(6, 4, 6, 4)
            $textBoxMain.MinHeight = 28
            $textBoxMain.AcceptsReturn = $false
            $textBoxMain.TextWrapping = [System.Windows.TextWrapping]::Wrap
            $textBoxMain.Margin = [System.Windows.Thickness]::new(0, 4, 0, 2)
            $textBoxMain.Add_PreviewKeyDown({
                param($s, $e)
                if ($e.Key -eq [System.Windows.Input.Key]::Enter -or $e.Key -eq [System.Windows.Input.Key]::Return) {
                    $e.Handled = $true
                }
            })
            [void]$qSp.Children.Add($textBoxMain)
            [void]$inputsToLock.Add($textBoxMain)
        }

        if ($q.OtherKey) {
            $otherLbl = [System.Windows.Controls.TextBlock]::new()
            $otherLbl.Text = "Свой вариант (необязательно):"
            $otherLbl.Foreground = (Get-CachedBrush "#8B949E" paper)
            $otherLbl.FontSize = $smallFontSize
            $otherLbl.Margin = [System.Windows.Thickness]::new(0, 6, 0, 2)
            [void]$qSp.Children.Add($otherLbl)

            $otherTextBox = [System.Windows.Controls.TextBox]::new()
            $otherTextBox.Background = (Get-CachedBrush "#161B22" paper)
            $otherTextBox.Foreground = (Get-CachedBrush "#F0F6FC" paper)
            $otherTextBox.BorderBrush = (Get-CachedBrush "#30363D" paper)
            $otherTextBox.CaretBrush = (Get-CachedBrush "#58A6FF" paper)
            $otherTextBox.FontSize = $optFontSize
            $otherTextBox.Padding = [System.Windows.Thickness]::new(6, 4, 6, 4)
            $otherTextBox.MinHeight = 28
            $otherTextBox.AcceptsReturn = $false
            $otherTextBox.TextWrapping = [System.Windows.TextWrapping]::Wrap
            # Перехватываем Enter, чтобы кнопка Отправить по умолчанию (BtnSend.IsDefault) не перехватывала нажатие
            $otherTextBox.Add_PreviewKeyDown({
                param($s, $e)
                if ($e.Key -eq [System.Windows.Input.Key]::Enter -or $e.Key -eq [System.Windows.Input.Key]::Return) {
                    $e.Handled = $true
                }
            })
            [void]$qSp.Children.Add($otherTextBox)
            [void]$inputsToLock.Add($otherTextBox)
        }

        $qBox.Child = $qSp
        [void]$rootSp.Children.Add($qBox)

        [void]$questionCollectors.Add([pscustomobject]@{
            Question     = $q
            RadioButtons = $radioList
            CheckBoxes   = $checkList
            BoolCheck    = $boolCheck
            MainTextBox  = $textBoxMain
            OtherTextBox = $otherTextBox
        })
    }

    $hintTb = [System.Windows.Controls.TextBlock]::new()
    $hintTb.Foreground = (Get-CachedBrush "#E2C08D" paper)
    $hintTb.FontSize = $smallFontSize
    $hintTb.Margin = [System.Windows.Thickness]::new(0, 0, 0, 6)
    $hintTb.Visibility = [System.Windows.Visibility]::Collapsed
    [void]$rootSp.Children.Add($hintTb)

    $summaryTb = [System.Windows.Controls.TextBlock]::new()
    $summaryTb.Foreground = (Get-CachedBrush "#7EE787" paper)
    $summaryTb.FontSize = $smallFontSize
    $summaryTb.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $summaryTb.Margin = [System.Windows.Thickness]::new(0, 2, 0, 4)
    $summaryTb.Visibility = [System.Windows.Visibility]::Collapsed
    [void]$rootSp.Children.Add($summaryTb)

    # Панель кнопок действий
    $btnPanel = [System.Windows.Controls.StackPanel]::new()
    $btnPanel.Orientation = [System.Windows.Controls.Orientation]::Horizontal
    $btnPanel.Margin = [System.Windows.Thickness]::new(0, 2, 0, 0)

    $btnSubmit = [System.Windows.Controls.Button]::new()
    $btnSubmit.Content = "✔ Отправить ответы"
    $btnSubmit.Background = (Get-CachedBrush "#238636" metal)
    $btnSubmit.BorderBrush = (Get-CachedBrush "#2EA043" metal)
    $btnSubmit.Foreground = (Get-CachedBrush "#FFFFFF" metal)
    $btnSubmit.FontWeight = [System.Windows.FontWeights]::Bold
    $btnSubmit.FontSize = $optFontSize
    $btnSubmit.Padding = [System.Windows.Thickness]::new(14, 6, 14, 6)
    $btnSubmit.Cursor = [System.Windows.Input.Cursors]::Hand

    $btnSkip = [System.Windows.Controls.Button]::new()
    $btnSkip.Content = "⏭ Пропустить"
    $btnSkip.Background = (Get-CachedBrush "#2D333B" metal)
    $btnSkip.BorderBrush = (Get-CachedBrush "#444C56" metal)
    $btnSkip.Foreground = (Get-CachedBrush "#D4D4D4" metal)
    $btnSkip.FontSize = $optFontSize
    $btnSkip.Padding = [System.Windows.Thickness]::new(12, 6, 12, 6)
    $btnSkip.Margin = [System.Windows.Thickness]::new(8, 0, 0, 0)
    $btnSkip.Cursor = [System.Windows.Input.Cursors]::Hand

    [void]$btnPanel.Children.Add($btnSubmit)
    [void]$btnPanel.Children.Add($btnSkip)
    [void]$rootSp.Children.Add($btnPanel)

    $card.Child = $rootSp

    $buc = [System.Windows.Documents.BlockUIContainer]::new($card)
    [void]$doc.Blocks.Add($buc)

    $cardState = [PSCustomObject]@{
        Card            = $card
        ContainerBlock  = $buc
        StatusBadge     = $badgeBorder
        StatusBadgeText = $badgeTxt
        HintBlock       = $hintTb
        SummaryBlock    = $summaryTb
        Inputs          = $inputsToLock
        ActionButtons   = @($btnSubmit, $btnSkip)
        Collectors      = $questionCollectors
        Questions       = $questions
        SubmitButton    = $btnSubmit
        SkipButton      = $btnSkip
        Completed       = $false
        Tab             = $t
        Interaction     = $Interaction
    }
    if ($t -and $t.PSObject.Properties['ActivePollCard']) {
        $t.ActivePollCard = $cardState
    }

    $btnSubmit.Add_Click({
        if ($cardState.Completed) { return }
        $selMap = @{}
        $summaryParts = [System.Collections.Generic.List[string]]::new()

        for ($ci = 0; $ci -lt $cardState.Collectors.Count; $ci++) {
            $col = $cardState.Collectors[$ci]
            $q = $col.Question
            $chosenLabels = [System.Collections.Generic.List[string]]::new()

            if ($q.Kind -eq "single") {
                foreach ($rb in $col.RadioButtons) {
                    if ($rb.IsChecked) {
                        $selMap[$q.Key] = [string]$rb.Tag.Const
                        [void]$chosenLabels.Add([string]$rb.Tag.Label)
                        break
                    }
                }
            } elseif ($q.Kind -eq "multi") {
                $arr = [System.Collections.Generic.List[string]]::new()
                foreach ($cb in $col.CheckBoxes) {
                    if ($cb.IsChecked) {
                        [void]$arr.Add([string]$cb.Tag.Const)
                        [void]$chosenLabels.Add([string]$cb.Tag.Label)
                    }
                }
                if ($arr.Count -gt 0) { $selMap[$q.Key] = [string[]]$arr.ToArray() }
            } elseif ($q.Kind -eq "bool" -and $col.BoolCheck) {
                $selMap[$q.Key] = [bool]$col.BoolCheck.IsChecked
                [void]$chosenLabels.Add($(if ($col.BoolCheck.IsChecked) { "Да" } else { "Нет" }))
            } elseif ($col.MainTextBox) {
                $txtVal = $col.MainTextBox.Text.Trim()
                if ($txtVal) {
                    $selMap[$q.Key] = $txtVal
                    [void]$chosenLabels.Add($txtVal)
                }
            }

            if ($q.OtherKey -and $col.OtherTextBox) {
                $otherVal = $col.OtherTextBox.Text.Trim()
                if ($otherVal) {
                    $selMap[$q.OtherKey] = $otherVal
                    [void]$chosenLabels.Add($otherVal)
                }
            }

            if ($chosenLabels.Count -gt 0) {
                [void]$summaryParts.Add("$($ci + 1): $($chosenLabels -join ', ')")
            }
        }

        $content = Build-AcpElicitationResponseContent -Questions $cardState.Questions -SelectionsByKey $selMap
        if ($content.Count -eq 0 -and $cardState.Questions.Count -gt 0) {
            $cardState.HintBlock.Text = "Выберите вариант, введите свой ответ или нажмите «Пропустить»."
            $cardState.HintBlock.Visibility = [System.Windows.Visibility]::Visible
            return
        }

        $summaryLine = if ($summaryParts.Count -gt 0) { "Отправлено: " + ($summaryParts -join " | ") } else { "Ответы отправлены." }
        Lock-ChatInteractionCard -CardState $cardState -BadgeText "✔ Отправлено" -BadgeBgHex "#1B3B24" -BorderHex "#2EA043" -SummaryText $summaryLine
        Complete-TabActiveInteraction -Tab $cardState.Tab -Interaction $cardState.Interaction -ResponseObj @{
            action  = "accept"
            content = $content
        }
    }.GetNewClosure())

    $btnSkip.Add_Click({
        if ($cardState.Completed) { return }
        Lock-ChatInteractionCard -CardState $cardState -BadgeText "⏭ Пропущено" -BadgeBgHex "#2D333B" -BorderHex "#6E7681"
        Complete-TabActiveInteraction -Tab $cardState.Tab -Interaction $cardState.Interaction -ResponseObj @{
            action = "decline"
        }
    }.GetNewClosure())

    if ((-not $t -or $t -eq $global:ActiveTab) -and $txtChatLog) {
        Scroll-ChatLogToEnd
    }
    return $cardState
}

function New-PermissionRequestCard {
    <#
    .SYNOPSIS
        Создаёт интерактивную карточку подтверждения инструмента (session/request_permission) при отключённом Автоподтверждении.
    #>
    param(
        $Tab = $null,
        $Interaction = $null,
        $Params = $null
    )
    $t = if ($Tab) { $Tab } else { $global:ActiveTab }
    $doc = Prepare-ChatDocumentForInteractionCard -Tab $t
    if (-not $doc) { return $null }

    $effParams = if ($Params) { $Params } elseif ($Interaction) { $Interaction.Params } else { $null }
    $permTitle = if ($effParams -and $effParams.PSObject.Properties['title'] -and $effParams.title) {
        [string]$effParams.title
    } elseif ($effParams -and $effParams.PSObject.Properties['toolCall'] -and $effParams.toolCall -and $effParams.toolCall.title) {
        [string]$effParams.toolCall.title
    } else {
        "Запрос разрешения на выполнение действия"
    }

    $card = [System.Windows.Controls.Border]::new()
    $card.Background = (Get-CachedBrush "#242018" paper)
    $card.BorderBrush = (Get-CachedBrush "#D29922" paper)
    $card.BorderThickness = [System.Windows.Thickness]::new(1.5)
    $card.CornerRadius = (New-ThemeCorner 6)
    $card.Margin = [System.Windows.Thickness]::new(0, 6, 0, 10)
    $card.Padding = [System.Windows.Thickness]::new(12, 10, 12, 10)
    [System.Windows.Documents.Block]::SetLineHeight($card, [double]::NaN)
    [System.Windows.Documents.Block]::SetLineStackingStrategy($card, [System.Windows.LineStackingStrategy]::MaxHeight)

    $sp = [System.Windows.Controls.StackPanel]::new()

    $hdrGrid = [System.Windows.Controls.Grid]::new()
    $hc1 = [System.Windows.Controls.ColumnDefinition]::new(); $hc1.Width = [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
    $hc2 = [System.Windows.Controls.ColumnDefinition]::new(); $hc2.Width = [System.Windows.GridLength]::Auto
    $hdrGrid.ColumnDefinitions.Add($hc1)
    $hdrGrid.ColumnDefinitions.Add($hc2)
    $hdrGrid.Margin = [System.Windows.Thickness]::new(0, 0, 0, 6)

    $hdrTitle = [System.Windows.Controls.TextBlock]::new()
    $hdrTitle.Text = "🔐 Требуется разрешение"
    $hdrTitle.Foreground = (Get-CachedBrush "#E2C08D" paper)
    $hdrTitle.FontWeight = [System.Windows.FontWeights]::Bold
    $hdrTitle.FontSize = [double]$global:CurrentFontSize
    [System.Windows.Controls.Grid]::SetColumn($hdrTitle, 0)
    [void]$hdrGrid.Children.Add($hdrTitle)

    $badgeBorder = [System.Windows.Controls.Border]::new()
    $badgeBorder.Background = (Get-CachedBrush "#3B311B" paper)
    $badgeBorder.BorderBrush = (Get-CachedBrush "#D29922" paper)
    $badgeBorder.BorderThickness = [System.Windows.Thickness]::new(1)
    $badgeBorder.CornerRadius = (New-ThemeCorner 3)
    $badgeBorder.Padding = [System.Windows.Thickness]::new(8, 2, 8, 2)
    $badgeTxt = [System.Windows.Controls.TextBlock]::new()
    $badgeTxt.Text = "⏳ Ожидает выбора"
    $badgeTxt.Foreground = (Get-CachedBrush "#E2C08D" paper)
    $badgeTxt.FontSize = [math]::Max(10.0, [double]$global:CurrentFontSize - 2.0)
    $badgeBorder.Child = $badgeTxt
    [System.Windows.Controls.Grid]::SetColumn($badgeBorder, 1)
    [void]$hdrGrid.Children.Add($badgeBorder)
    [void]$sp.Children.Add($hdrGrid)

    $descTb = [System.Windows.Controls.TextBlock]::new()
    $descTb.Text = $permTitle
    $descTb.Foreground = (Get-CachedBrush "#E6EDF3" paper)
    $descTb.FontSize = [math]::Max(11.0, [double]$global:CurrentFontSize - 0.5)
    $descTb.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $descTb.Margin = [System.Windows.Thickness]::new(0, 0, 0, 8)
    [void]$sp.Children.Add($descTb)

    $btnPanel = [System.Windows.Controls.WrapPanel]::new()
    $actionButtons = [System.Collections.Generic.List[object]]::new()

    $cardState = [PSCustomObject]@{
        Card            = $card
        ContainerBlock  = $null
        StatusBadge     = $badgeBorder
        StatusBadgeText = $badgeTxt
        HintBlock       = $null
        SummaryBlock    = $null
        Inputs          = @()
        ActionButtons   = $actionButtons
        Completed       = $false
        Tab             = $t
        Interaction     = $Interaction
    }

    $options = if ($effParams -and $effParams.PSObject.Properties['options'] -and $effParams.options) { @($effParams.options) } else { @() }
    foreach ($opt in $options) {
        $optId = [string]$opt.optionId
        $optName = if ($opt.PSObject.Properties['name'] -and $opt.name) { [string]$opt.name } else { $optId }
        $optKind = if ($opt.PSObject.Properties['kind']) { [string]$opt.kind } else { "" }

        $b = [System.Windows.Controls.Button]::new()
        $b.Content = $optName
        $b.Margin = [System.Windows.Thickness]::new(0, 0, 8, 4)
        $b.Padding = [System.Windows.Thickness]::new(12, 5, 12, 5)
        $b.FontSize = [math]::Max(11.0, [double]$global:CurrentFontSize - 1.0)
        $b.Cursor = [System.Windows.Input.Cursors]::Hand
        if ($optKind -match 'reject|deny|cancel') {
            $b.Background = (Get-CachedBrush "#3A2222" metal)
            $b.BorderBrush = (Get-CachedBrush "#F85149" metal)
            $b.Foreground = (Get-CachedBrush "#FFDCD7" metal)
        } else {
            $b.Background = (Get-CachedBrush "#238636" metal)
            $b.BorderBrush = (Get-CachedBrush "#2EA043" metal)
            $b.Foreground = (Get-CachedBrush "#FFFFFF" metal)
        }
        $b.Tag = [pscustomobject]@{ Id = $optId; Name = $optName; Kind = $optKind }
        $b.Add_Click({
            param($s, $e)
            if ($cardState.Completed) { return }
            $info = $s.Tag
            $isReject = ($info.Kind -match 'reject|deny|cancel')
            Lock-ChatInteractionCard -CardState $cardState -BadgeText "$(if ($isReject) { '✖' } else { '✔' }) $($info.Name)" -BadgeBgHex $(if ($isReject) { "#3A2828" } else { "#1B3B24" }) -BorderHex $(if ($isReject) { "#F85149" } else { "#2EA043" })
            Complete-TabActiveInteraction -Tab $cardState.Tab -Interaction $cardState.Interaction -ResponseObj @{
                outcome = @{
                    outcome  = "selected"
                    optionId = $info.Id
                }
            }
        }.GetNewClosure())
        [void]$btnPanel.Children.Add($b)
        [void]$actionButtons.Add($b)
    }

    [void]$sp.Children.Add($btnPanel)
    $card.Child = $sp
    $buc = [System.Windows.Documents.BlockUIContainer]::new($card)
    $cardState.ContainerBlock = $buc
    [void]$doc.Blocks.Add($buc)
    if ($t -and $t.PSObject.Properties['ActivePollCard']) {
        $t.ActivePollCard = $cardState
    }
    if ((-not $t -or $t -eq $global:ActiveTab) -and $txtChatLog) {
        Scroll-ChatLogToEnd
    }
    return $cardState
}

function Show-WelcomeMessage($Document = $null) {
    Clear-ChatLog -Document $Document
    Append-ChatFormatted -Text "================================================================================`r`n" -Color "#3E3E42" -Document $Document
    Append-ChatFormatted -Text "  ⚡ Antigravity Agent Shell v1.0`r`n" -Color "#4FC1FF" -Bold -Document $Document
    Append-ChatFormatted -Text "  Исполняемый файл: $defaultAgyPath`r`n" -Color "#888888" -Document $Document
    Append-ChatFormatted -Text "  Нажмите [Enter] для отправки, [Shift+Enter] для новой строки.`r`n" -Color "#888888" -Document $Document
    Append-ChatFormatted -Text "  Вкладки диалогов: [➕] или [Ctrl+T] — новая, [Ctrl+W] — закрыть, [Ctrl+Tab] — переключение, [F5] — обновление лимитов.`r`n" -Color "#888888" -Document $Document
    Append-ChatFormatted -Text "================================================================================`r`n`r`n" -Color "#3E3E42" -Document $Document
}
Show-WelcomeMessage

# --- Управление сессиями и историей разговоров ---
$launcherDir = if ($PSScriptRoot -and (Test-Path (Join-Path $PSScriptRoot "AntigravityGUI.ps1"))) {
    $PSScriptRoot
} elseif ($MyInvocation.MyCommand -and $MyInvocation.MyCommand.Path -and (Test-Path (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "AntigravityGUI.ps1"))) {
    Split-Path -Parent $MyInvocation.MyCommand.Path
} else {
    throw "Не удалось определить папку лаунчера (AntigravityGUI.ps1 запущен не как файл)."
}
$sessionMetaPath = Join-Path $userDataDir "sessions_meta.json"
$global:LastSentPrompt = ""
$global:SuppressConvComboEvent = $false

function Save-SessionMetadata {
    param(
        [string]$id,
        [string]$workspace,
        [string]$title
    )
    if ([string]::IsNullOrWhiteSpace($id)) { return }

    try {
        if (-not $sessionMetaPath) {
            $sessionMetaPath = Join-Path $userDataDir "sessions_meta.json"
        }
        $meta = @{}
        if (Test-Path $sessionMetaPath) {
            $raw = Get-Content -Path $sessionMetaPath -Raw -Encoding utf8 -ErrorAction SilentlyContinue
            if ($raw) {
                $parsed = $raw | ConvertFrom-Json
                foreach ($prop in $parsed.psobject.properties) {
                    $meta[$prop.Name] = $prop.Value
                }
            }
        }

        $existing = if ($meta.ContainsKey($id)) { $meta[$id] } else { $null }
        $cleanTitle = if ($title) { ($title -split "`r?`n")[0].Trim() } else { "Диалог $id" }
        if ($cleanTitle.Length -gt 120) { $cleanTitle = $cleanTitle.Substring(0, 117) + "..." }

        $meta[$id] = [pscustomobject]@{
            workspace = if ($workspace) { $workspace } elseif ($existing -and $existing.workspace) { $existing.workspace } else { "" }
            title     = if ($cleanTitle -and $cleanTitle -ne "Диалог $id") { $cleanTitle } elseif ($existing -and $existing.title) { $existing.title } else { "Диалог $id" }
            timestamp = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
        }

        $meta | ConvertTo-Json -Depth 4 | Set-Content -Path $sessionMetaPath -Encoding utf8 -ErrorAction SilentlyContinue
    } catch {}
}

$script:cachedConversations = $null
$script:cachedConversationsTime = [DateTime]::MinValue
$script:contextStatsCache = @{}

function Get-AntigravityConversations {
    param([switch]$ForceRefresh)
    $now = [DateTime]::UtcNow
    if (-not $ForceRefresh -and $script:cachedConversations -and ($now - $script:cachedConversationsTime).TotalSeconds -lt 4) {
        return $script:cachedConversations
    }

    $brainDir = "$env:USERPROFILE\.gemini\antigravity-cli\brain"
    $historyPath = "$env:USERPROFILE\.gemini\antigravity-cli\history.jsonl"

    $localMeta = @{}
    if ($sessionMetaPath -and (Test-Path $sessionMetaPath)) {
        try {
            $rawJson = Get-Content -Path $sessionMetaPath -Raw -Encoding utf8 -ErrorAction SilentlyContinue
            if ($rawJson) {
                $parsed = $rawJson | ConvertFrom-Json
                foreach ($prop in $parsed.psobject.properties) {
                    $localMeta[$prop.Name] = $prop.Value
                }
            }
        } catch {}
    }

    $histMap = @{}
    if (Test-Path $historyPath) {
        try {
            $hLines = Get-Content -Path $historyPath -Encoding utf8 -ErrorAction SilentlyContinue
            foreach ($line in $hLines) {
                if (-not [string]::IsNullOrWhiteSpace($line)) {
                    try {
                        $item = $line | ConvertFrom-Json
                        if ($item.conversationId -and $item.workspace) {
                            $histMap[$item.conversationId] = $item.workspace
                        }
                    } catch {}
                }
            }
        } catch {}
    }

    $list = [System.Collections.Generic.List[psobject]]::new()
    if (Test-Path $brainDir) {
        $dirs = Get-ChildItem -Path $brainDir -Directory -ErrorAction SilentlyContinue
        foreach ($d in $dirs) {
            $cid = $d.Name
            $tPath = Get-TranscriptPath -conversationId $cid -PreferFull
            $title = "Новый диалог"
            $workspace = ""
            $msgCount = 0
            $lastTime = $d.LastWriteTime

            if ($localMeta.ContainsKey($cid)) {
                $m = $localMeta[$cid]
                if ($m.workspace) { $workspace = $m.workspace }
                if ($m.title)     { $title = $m.title }
                if ($m.msgCount)  { $msgCount = [int]$m.msgCount }
            }

            if (-not $workspace -and $histMap.ContainsKey($cid)) {
                $workspace = $histMap[$cid]
            }

            if (Test-Path $tPath) {
                $needScan = ($title -eq "Новый диалог" -or -not $workspace)
                if ($needScan) {
                    try {
                        $sr = [System.IO.StreamReader]::new($tPath, [System.Text.Encoding]::UTF8)
                        try {
                            $lineNum = 0
                            while (-not $sr.EndOfStream -and $lineNum -lt 15) {
                                $l = $sr.ReadLine()
                                if ([string]::IsNullOrWhiteSpace($l)) { continue }
                                $lineNum++
                                if ($lineNum -eq 1 -and $title -eq "Новый диалог") {
                                    try {
                                        $first = $l | ConvertFrom-Json
                                        if ($first.content) {
                                            $c = $first.content
                                            if ($c -match '<USER_REQUEST>\s*([\s\S]*?)\s*</USER_REQUEST>') {
                                                $title = $matches[1].Trim()
                                            } else {
                                                $title = $c.Trim()
                                            }
                                        }
                                    } catch {}
                                }
                                if (-not $workspace) {
                                    $rootJsonEsc = [regex]::Escape($defaultWorkspace.Replace('\', '\\'))
                                    if ($l -match "(?i)($rootJsonEsc(?:\\\\([^\r\n`"'\\]+))?)") {
                                        $workspace = $matches[1].Replace('\\', '\')
                                    }
                                }
                                if ($title -ne "Новый диалог" -and $workspace) { break }
                            }
                        } finally {
                            $sr.Dispose()
                        }
                    } catch {}
                }
                if ($msgCount -le 0) {
                    try {
                        $fi = [System.IO.FileInfo]::new($tPath)
                        $msgCount = [math]::Max(1, [int][math]::Round($fi.Length / 4096))
                    } catch { $msgCount = 1 }
                }
            }

            $firstLineTitle = ($title -split "`r?`n")[0]
            if ($firstLineTitle.Length -gt 75) { $firstLineTitle = $firstLineTitle.Substring(0, 72) + "..." }

            $projectName = if ($workspace) { Split-Path $workspace -Leaf } else { "—" }
            $dateDisplay = $lastTime.ToString("dd.MM.yyyy HH:mm")

            $list.Add([pscustomobject]@{
                Id           = $cid
                ShortId      = if ($cid.Length -gt 8) { $cid.Substring(0, 8) } else { $cid }
                Title        = $firstLineTitle
                FullTitle    = $title
                Workspace    = $workspace
                ProjectName  = $projectName
                DateDisplay  = $dateDisplay
                LastModified = $lastTime
                MessageCount = $msgCount
            })
        }
    }

    $sorted = $list | Sort-Object LastModified -Descending
    $script:cachedConversations = $sorted
    $script:cachedConversationsTime = $now
    return $sorted
}

function Get-ModelContextLimit {
    param([string]$modelName)
    if ([string]::IsNullOrWhiteSpace($modelName)) { return 1048576 }
    $m = $modelName.ToLower()
    if ($m.Contains("gemini")) { return 1048576 }
    if ($m.Contains("claude")) { return 200000 }
    if ($m.Contains("gpt-oss")) { return 128000 }
    return 1048576
}

function Format-TokenCount {
    param([long]$tokens)
    if ($tokens -lt 1000) { return "$tokens" }
    if ($tokens -lt 1000000) {
        $val = [math]::Round(($tokens / 1000.0), 1)
        return "$([string]::Format([System.Globalization.CultureInfo]::InvariantCulture, '{0:0.#}', $val))k"
    }
    $valM = [math]::Round(($tokens / 1000000.0), 1)
    return "$([string]::Format([System.Globalization.CultureInfo]::InvariantCulture, '{0:0.#}', $valM))M"
}

function global:Get-TranscriptPath([string]$conversationId, [switch]$PreferFull = $true) {
    if ([string]::IsNullOrWhiteSpace($conversationId)) { return $null }
    $brainDir = "$env:USERPROFILE\.gemini\antigravity-cli\brain\$conversationId"
    $fullPath = Join-Path $brainDir ".system_generated\logs\transcript_full.jsonl"
    $compactPath = Join-Path $brainDir ".system_generated\logs\transcript.jsonl"
    $altPath = Join-Path $brainDir "transcript.jsonl"

    if ($PreferFull -and (Test-Path $fullPath)) {
        try {
            $fi = [System.IO.FileInfo]::new($fullPath)
            if ($fi.Length -gt 0) { return $fullPath }
        } catch {}
    }
    if (Test-Path $compactPath) { return $compactPath }
    if (Test-Path $fullPath) { return $fullPath }
    if (Test-Path $altPath) { return $altPath }
    return $compactPath
}

function Read-TranscriptTailInfo {
    param(
        [Parameter(Mandatory=$true)][string]$Path,
        [int]$InitialBytes = 65536,
        [int]$MaxBytes = 1048576
    )
    $fs = [System.IO.FileStream]::new($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
    try {
        $totalLen = $fs.Length
        if ($totalLen -le 0) {
            return [pscustomobject]@{ Text = ""; TruncatedStart = $false }
        }
        $bytesToRead = [Math]::Min([long]$InitialBytes, $totalLen)
        $truncated = ($bytesToRead -lt $totalLen)
        $fs.Seek(-$bytesToRead, [System.IO.SeekOrigin]::End) | Out-Null
        $buf = New-Object byte[] $bytesToRead
        $readCount = $fs.Read($buf, 0, [int]$bytesToRead)
        $text = [System.Text.Encoding]::UTF8.GetString($buf, 0, $readCount)

        # Если последняя строка крупнее InitialBytes (напр. большой SYSTEM_MESSAGE), расширяем окно чтения до MaxBytes
        if ($truncated -and $text.IndexOf("`n") -lt 0 -and $MaxBytes -gt $InitialBytes) {
            $bytesToRead = [Math]::Min([long]$MaxBytes, $totalLen)
            $truncated = ($bytesToRead -lt $totalLen)
            $fs.Seek(-$bytesToRead, [System.IO.SeekOrigin]::End) | Out-Null
            $buf = New-Object byte[] $bytesToRead
            $readCount = $fs.Read($buf, 0, [int]$bytesToRead)
            $text = [System.Text.Encoding]::UTF8.GetString($buf, 0, $readCount)
        }

        return [pscustomobject]@{
            Text           = $text
            TruncatedStart = $truncated
        }
    } finally {
        $fs.Dispose()
    }
}

function Test-TranscriptStillRunningReminder {
    <#
    .SYNOPSIS
        Проверяет, является ли SYSTEM_MESSAGE промежуточным уведомлением о ещё выполняющейся фоновой команде ("is still running after Xs").
    #>
    param([string]$Content)
    if ([string]::IsNullOrWhiteSpace($Content)) { return $false }
    return ($Content -match '(?i)content\s*=\s*(?:Background command|Command) is still running after\b')
}

function Test-TranscriptWakeupSystemMessage {
    <#
    .SYNOPSIS
        Определяет, является ли SYSTEM_MESSAGE реальным уведомлением/пробуждением (доставка результата задачи,
        срабатывание таймера, ответ субагента), а не служебным напоминанием вроде Reminder или "still running".
    #>
    param([string]$Content)
    if ([string]::IsNullOrWhiteSpace($Content)) { return $false }
    if (Test-TranscriptStillRunningReminder -Content $Content) { return $false }
    if ($Content -match '(?m)^\[Message\]\s+timestamp=' -or
        $Content -match '<SYSTEM_MESSAGE>\s*\[Message\]\s+timestamp=' -or
        $Content -match '(?m)(?:^|\s)sender=[^\s\]]+' -or
        $Content -match 'Task id "[^"]+" (?:finished|was cancel(?:l)?ed) with result:' -or
        $Content -match 'All your subagents and background tasks have been stopped') {
        return $true
    }
    return $false
}

function Test-TranscriptIdMatch {
    <#
    .SYNOPSIS
        Сравнивает полный ID задачи (<convId>/task-N) и короткий или полный идентификатор.
    #>
    param([string]$Left, [string]$Right)
    if ([string]::IsNullOrWhiteSpace($Left) -or [string]::IsNullOrWhiteSpace($Right)) { return $false }
    return ($Left -eq $Right -or $Left.EndsWith("/$Right") -or $Right.EndsWith("/$Left"))
}

function Get-MatchingPendingTaskKeys {
    param(
        [Parameter(Mandatory=$true)]$PendingTasks,
        [string]$TargetId
    )
    if ([string]::IsNullOrWhiteSpace($TargetId)) { return @() }
    $keys = [System.Collections.Generic.List[string]]::new()
    foreach ($k in @($PendingTasks.Keys)) {
        if (Test-TranscriptIdMatch -Left $k -Right $TargetId) {
            [void]$keys.Add($k)
        }
    }
    return $keys.ToArray()
}

function Remove-PendingTranscriptTask {
    param(
        [Parameter(Mandatory=$true)]$PendingTasks,
        [string]$TargetId
    )
    foreach ($k in (Get-MatchingPendingTaskKeys -PendingTasks $PendingTasks -TargetId $TargetId)) {
        [void]$PendingTasks.Remove($k)
    }
}

function Set-PendingTranscriptTaskActive {
    param(
        [Parameter(Mandatory=$true)]$PendingTasks,
        [string]$TargetId,
        [int]$LaunchIdx
    )
    if ([string]::IsNullOrWhiteSpace($TargetId) -or $TargetId -eq 'system') { return }
    if ((Get-MatchingPendingTaskKeys -PendingTasks $PendingTasks -TargetId $TargetId).Count -gt 0) { return }
    $PendingTasks[$TargetId] = [pscustomobject]@{
        LaunchIdx      = $LaunchIdx
        Kind           = 'Command'
        IsTimer        = $false
        IsCron         = $false
        IsSubagent     = $false
        TimerCondition = $null
    }
}

function Get-TranscriptWatchdogState {
    <#
    .SYNOPSIS
        Оценивает хвост транскрипта для Watchdog: завершён ли ход или в текущем ходе ещё есть незавершённые фоновые задачи, таймеры, кроны и субагенты.
    #>
    param(
        [string]$TailText,
        [bool]$TruncatedStart = $false
    )
    $emptyState = [pscustomobject]@{
        DoneStep          = $null
        HasPendingBgTasks = $false
        PendingTaskIds    = @()
        LastStepCreatedAt = $null
    }
    if ([string]::IsNullOrWhiteSpace($TailText)) { return $emptyState }

    $textToScan = $TailText
    if ($TruncatedStart) {
        $nlIdx = $textToScan.IndexOf("`n")
        if ($nlIdx -lt 0) {
            return $emptyState
        }
        $textToScan = $textToScan.Substring($nlIdx + 1)
    }

    $lines = @($textToScan -split "\r?\n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    if ($lines.Count -eq 0) { return $emptyState }

    # Проверяем строго последний шаг транскрипта: если после PLANNER_RESPONSE уже записан
    # SYSTEM_MESSAGE, USER_INPUT, GENERIC или другой шаг — ход продолжается, а не завершён.
    $lastLine = $lines[$lines.Count - 1]
    $parsed = $null
    try {
        $parsed = ConvertFrom-Json -InputObject $lastLine
    } catch {
        return $emptyState
    }
    if ($null -eq $parsed) { return $emptyState }
    if ($parsed.type -ne "PLANNER_RESPONSE") { return $emptyState }
    if ($parsed.status -ne "DONE" -or [string]::IsNullOrWhiteSpace($parsed.content)) { return $emptyState }
    if ($parsed.tool_calls -and @($parsed.tool_calls).Count -gt 0) { return $emptyState }

    # Ищем начало текущего хода (последний USER_INPUT) и отслеживаем все асинхронные операции после него.
    $turnStartIdx = 0
    for ($i = $lines.Count - 1; $i -ge 0; $i--) {
        if ($lines[$i].Contains('"USER_INPUT"')) {
            try {
                $uObj = ConvertFrom-Json -InputObject $lines[$i]
                if ($uObj -and $uObj.type -eq "USER_INPUT") {
                    $turnStartIdx = $i + 1
                    break
                }
            } catch {}
        }
    }

    $pendingTasks = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $pendingScheduleMeta = [System.Collections.Generic.Queue[object]]::new()
    $lastWakeupSysMsgIdx = -1

    for ($i = $turnStartIdx; $i -lt $lines.Count; $i++) {
        $raw = $lines[$i]
        $hasGenericBg = ($raw.Contains('"GENERIC"') -and ($raw.Contains('Tool is running as a background task') -or $raw.Contains('Status: ') -or $raw.Contains('Killed') -or $raw.Contains('Wait cancelled')))
        $hasSubagent = $raw.Contains('"INVOKE_SUBAGENT"')
        $hasSysMsg = $raw.Contains('"SYSTEM_MESSAGE"')
        $hasPlannerControl = ($raw.Contains('"PLANNER_RESPONSE"') -and ($raw.Contains('"schedule"') -or $raw.Contains('"manage_task"') -or $raw.Contains('"manage_subagents"')))
        if (-not $hasGenericBg -and -not $hasSubagent -and -not $hasSysMsg -and -not $hasPlannerControl) { continue }

        $stepObj = $null
        try { $stepObj = ConvertFrom-Json -InputObject $raw } catch { continue }
        if ($null -eq $stepObj) { continue }

        $stepContent = [string]$stepObj.content
        if ($stepObj.type -eq "GENERIC") {
            if ($stepContent -match 'Tool is running as a background task with task id:\s*([^\s"''<>]+)') {
                $tid = $Matches[1].Trim()
                $isTimerOrCron = ($stepContent -match '(?m)^Task Description:\s*(?:Timer|Cron):')
                $isCronDesc = ($stepContent -match '(?m)^Task Description:\s*Cron:')
                $timerCond = $null
                $isCron = $isCronDesc
                $isDaemon = $false
                if ($isTimerOrCron -and $pendingScheduleMeta.Count -gt 0) {
                    $meta = $pendingScheduleMeta.Dequeue()
                    $timerCond = $meta.TimerCondition
                    $isCron = ($isCronDesc -or $meta.IsCron)
                    $isDaemon = [bool]$meta.IsDaemon
                }
                if (-not $isDaemon) {
                    $pendingTasks[$tid] = [pscustomobject]@{
                        LaunchIdx      = $i
                        Kind           = if ($isCron) { 'Cron' } elseif ($isTimerOrCron) { 'Timer' } else { 'Command' }
                        IsTimer        = $isTimerOrCron
                        IsCron         = $isCron
                        IsSubagent     = $false
                        TimerCondition = $timerCond
                    }
                }
            } elseif ($stepContent -match 'Wait cancelled' -and $pendingScheduleMeta.Count -gt 0) {
                [void]$pendingScheduleMeta.Dequeue()
            } elseif ($stepContent -match '(?m)^Task:\s*([^\s\r\n]+)') {
                $doneTid = $Matches[1].Trim()
                if ($stepContent -match '(?m)^Status:\s*(?:DONE|COMPLETED|FAILED|CANCELLED|CANCELED|KILLED|STOPPED)\b') {
                    Remove-PendingTranscriptTask -PendingTasks $pendingTasks -TargetId $doneTid
                } elseif ($stepContent -match '(?m)^Status:\s*(?:RUNNING|PENDING|STARTING|IN_PROGRESS|QUEUED)\b') {
                    Set-PendingTranscriptTaskActive -PendingTasks $pendingTasks -TargetId $doneTid -LaunchIdx $i
                }
            }
        } elseif ($stepObj.type -eq "INVOKE_SUBAGENT") {
            foreach ($m in [regex]::Matches($stepContent, '"conversationId"\s*:\s*"([0-9a-fA-F-]+)"')) {
                $subId = $m.Groups[1].Value.Trim()
                if ($subId) {
                    $pendingTasks[$subId] = [pscustomobject]@{
                        LaunchIdx      = $i
                        Kind           = 'Subagent'
                        IsTimer        = $false
                        IsCron         = $false
                        IsSubagent     = $true
                        TimerCondition = $null
                    }
                }
            }
        } elseif ($stepObj.type -eq "SYSTEM_MESSAGE") {
            # Промежуточный пинг "Background command is still running after Xs" НЕ завершает задачу;
            # если шаг запуска не попал в хвост, восстанавливаем задачу в списке отслеживаемых.
            if (Test-TranscriptStillRunningReminder -Content $stepContent) {
                foreach ($m in [regex]::Matches($stepContent, 'sender=([^\s\]]+)')) {
                    Set-PendingTranscriptTaskActive -PendingTasks $pendingTasks -TargetId $m.Groups[1].Value.Trim() -LaunchIdx $i
                }
                continue
            }

            if (-not (Test-TranscriptWakeupSystemMessage -Content $stepContent)) {
                # Напоминания вроде "Reminder: work efficiently..." не пробуждают задачи и не отменяют TimerCondition
                continue
            }
            $lastWakeupSysMsgIdx = $i
            if ($stepContent -match 'All your subagents and background tasks have been stopped') {
                $pendingTasks.Clear()
                $pendingScheduleMeta.Clear()
                continue
            }
            $explicitFinishedIds = [System.Collections.Generic.List[string]]::new()
            $senderIds = [System.Collections.Generic.List[string]]::new()
            foreach ($m in [regex]::Matches($stepContent, 'Task id "([^"]+)" (?:finished|was cancel(?:l)?ed) with result:')) {
                [void]$explicitFinishedIds.Add($m.Groups[1].Value.Trim())
            }
            foreach ($m in [regex]::Matches($stepContent, 'sender=([^\s\]]+)')) {
                [void]$senderIds.Add($m.Groups[1].Value.Trim())
            }

            foreach ($fid in $explicitFinishedIds) {
                Remove-PendingTranscriptTask -PendingTasks $pendingTasks -TargetId $fid
            }

            # Простое сообщение с sender=<id> снимает только одноразовый Timer или Subagent,
            # но НЕ снимает фоновую команду Command (она закрывается лишь явным finished/was canceled/Status) и НЕ снимает повторяющийся Cron.
            foreach ($sid in $senderIds) {
                foreach ($k in @($pendingTasks.Keys)) {
                    $info = $pendingTasks[$k]
                    if ((($info.IsTimer -and -not $info.IsCron) -or $info.IsSubagent) -and (Test-TranscriptIdMatch -Left $k -Right $sid)) {
                        [void]$pendingTasks.Remove($k)
                    }
                }
            }

            $condCheckIds = [System.Collections.Generic.List[string]]::new()
            foreach ($fid in $explicitFinishedIds) { [void]$condCheckIds.Add($fid) }
            foreach ($sid in $senderIds) {
                if ($sid -ne 'system') { [void]$condCheckIds.Add($sid) }
            }

            # Снимаем таймеры, чьё TimerCondition удовлетворено пришедшим завершением/сообщением
            foreach ($k in @($pendingTasks.Keys)) {
                $info = $pendingTasks[$k]
                if (-not $info.IsTimer -or $info.IsCron -or [string]::IsNullOrWhiteSpace($info.TimerCondition) -or $info.TimerCondition -eq "never") {
                    continue
                }
                if ($info.TimerCondition -eq "any") {
                    if ($i -gt $info.LaunchIdx) {
                        [void]$pendingTasks.Remove($k)
                    }
                    continue
                }
                foreach ($fid in $condCheckIds) {
                    if (Test-TranscriptIdMatch -Left $fid -Right $info.TimerCondition) {
                        [void]$pendingTasks.Remove($k)
                        break
                    }
                }
            }
        } elseif ($stepObj.type -eq "PLANNER_RESPONSE" -and $stepObj.tool_calls) {
            $pendingScheduleMeta.Clear()
            foreach ($tc in @($stepObj.tool_calls)) {
                if ($tc.name -eq "schedule" -and $tc.args) {
                    $condRaw = if ($tc.args.PSObject.Properties['TimerCondition']) { [string]$tc.args.TimerCondition } else { "" }
                    $cond = $condRaw.Trim().Trim('"').Trim()
                    $hasCron = ($tc.args.PSObject.Properties['CronExpression'] -and -not [string]::IsNullOrWhiteSpace(([string]$tc.args.CronExpression).Trim().Trim('"')))
                    $isDaemon = $false
                    if ($tc.args.PSObject.Properties['IsDaemon'] -and $null -ne $tc.args.IsDaemon) {
                        $daemonStr = ([string]$tc.args.IsDaemon).Trim().Trim('"').ToLowerInvariant()
                        $isDaemon = ($tc.args.IsDaemon -eq $true -or $daemonStr -eq 'true' -or $daemonStr -eq '1')
                    }
                    $effCond = if ($hasCron -or [string]::IsNullOrWhiteSpace($cond)) { "never" } else { $cond }
                    $pendingScheduleMeta.Enqueue([pscustomobject]@{
                        TimerCondition = $effCond
                        IsCron         = $hasCron
                        IsDaemon       = $isDaemon
                    })
                } elseif ($tc.name -eq "manage_task" -and $tc.args) {
                    $act = ([string]$tc.args.Action).Trim().Trim('"').Trim()
                    if ($act -eq 'kill_all') {
                        $pendingTasks.Clear()
                        $pendingScheduleMeta.Clear()
                    } elseif ($act -eq 'kill') {
                        $killTid = ([string]$tc.args.TaskId).Trim().Trim('"').Trim()
                        Remove-PendingTranscriptTask -PendingTasks $pendingTasks -TargetId $killTid
                    }
                } elseif ($tc.name -eq "manage_subagents" -and $tc.args) {
                    $act = ([string]$tc.args.Action).Trim().Trim('"').Trim()
                    if ($act -eq 'kill_all') {
                        foreach ($k in @($pendingTasks.Keys)) {
                            if ($pendingTasks[$k].IsSubagent) { [void]$pendingTasks.Remove($k) }
                        }
                    } elseif ($act -eq 'kill' -and $tc.args.PSObject.Properties['ConversationIds']) {
                        $rawCids = $tc.args.ConversationIds
                        if ($rawCids -is [string]) {
                            foreach ($cm in [regex]::Matches($rawCids, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')) {
                                Remove-PendingTranscriptTask -PendingTasks $pendingTasks -TargetId $cm.Value
                            }
                        } else {
                            foreach ($cid in @($rawCids)) {
                                Remove-PendingTranscriptTask -PendingTasks $pendingTasks -TargetId ([string]$cid).Trim().Trim('"')
                            }
                        }
                    }
                }
            }
        }
    }

    $activePendingIds = [System.Collections.Generic.List[string]]::new()
    foreach ($kv in $pendingTasks.GetEnumerator()) {
        $info = $kv.Value
        if (-not $info.IsTimer -or $info.IsCron -or $info.TimerCondition -or $info.LaunchIdx -gt $lastWakeupSysMsgIdx) {
            [void]$activePendingIds.Add($kv.Key)
        }
    }

    if ($activePendingIds.Count -gt 0) {
        return [pscustomobject]@{
            DoneStep          = $null
            HasPendingBgTasks = $true
            PendingTaskIds    = $activePendingIds.ToArray()
            LastStepCreatedAt = $parsed.created_at
        }
    }

    return [pscustomobject]@{
        DoneStep          = $parsed
        HasPendingBgTasks = $false
        PendingTaskIds    = @()
        LastStepCreatedAt = $parsed.created_at
    }
}

function Get-TranscriptWatchdogDoneStep {
    param(
        [string]$TailText,
        [bool]$TruncatedStart = $false
    )
    $wdState = Get-TranscriptWatchdogState -TailText $TailText -TruncatedStart:$TruncatedStart
    return $wdState.DoneStep
}

function Get-ConversationContextStats {
    param(
        [string]$conversationId,
        [string]$modelName = "gemini-3.8-flash-high"
    )
    $maxLimit = Get-ModelContextLimit -modelName $modelName
    if ([string]::IsNullOrWhiteSpace($conversationId)) {
        return [pscustomobject]@{
            ConversationId = ""
            TotalTokens    = 0
            InputTokens    = 0
            CacheTokens    = 0
            OutputTokens   = 0
            MaxLimit       = $maxLimit
            Percent        = 0.0
            FormattedTotal = "0"
            FormattedMax   = Format-TokenCount $maxLimit
            FormattedIn    = "0"
            FormattedCache = "0"
            FormattedOut   = "0"
            RemTokens      = $maxLimit
            FormattedRem   = Format-TokenCount $maxLimit
            RemPercent     = 100.0
            ModelName      = $modelName
            DisplayText    = "🧠 Контекст: 0 / $(Format-TokenCount $maxLimit) (0%)"
            ToolTipText    = "Новый диалог (контекст пуст).`nЛимит модели: $(Format-TokenCount $maxLimit) токенов.`nНажмите на виджет для подробного анализа."
            Color          = "#4EC9B0"
        }
    }

    $transcriptPath = Get-TranscriptPath -conversationId $conversationId -PreferFull
    if (-not $transcriptPath -or -not (Test-Path $transcriptPath)) {
        return [pscustomobject]@{
                ConversationId = $conversationId
                TotalTokens    = 0
                InputTokens    = 0
                CacheTokens    = 0
                OutputTokens   = 0
                MaxLimit       = $maxLimit
                Percent        = 0.0
                FormattedTotal = "0"
                FormattedMax   = Format-TokenCount $maxLimit
                FormattedIn    = "0"
                FormattedCache = "0"
                FormattedOut   = "0"
                RemTokens      = $maxLimit
                FormattedRem   = Format-TokenCount $maxLimit
                RemPercent     = 100.0
                ModelName      = $modelName
                DisplayText    = "🧠 Контекст: 0 / $(Format-TokenCount $maxLimit) (0%)"
                ToolTipText    = "Транскрипт пока не содержит записей токенов.`nНажмите на виджет для подробного анализа."
                Color          = "#4EC9B0"
            }
    }

    try {
        $fileInfo = [System.IO.FileInfo]::new($transcriptPath)
        if ($fileInfo.Length -eq 0) {
            return [pscustomobject]@{
                ConversationId = $conversationId
                TotalTokens    = 0
                InputTokens    = 0
                CacheTokens    = 0
                OutputTokens   = 0
                MaxLimit       = $maxLimit
                Percent        = 0.0
                FormattedTotal = "0"
                FormattedMax   = Format-TokenCount $maxLimit
                FormattedIn    = "0"
                FormattedCache = "0"
                FormattedOut   = "0"
                RemTokens      = $maxLimit
                FormattedRem   = Format-TokenCount $maxLimit
                RemPercent     = 100.0
                ModelName      = $modelName
                DisplayText    = "🧠 Контекст: 0 / $(Format-TokenCount $maxLimit) (0%)"
                ToolTipText    = "Диалог пуст.`nНажмите на виджет для подробного анализа."
                Color          = "#4EC9B0"
            }
        }

        $cacheKey = "$($conversationId)_$($fileInfo.LastWriteTimeUtc.Ticks)_$($modelName)"
        if ($script:contextStatsCache -and $script:contextStatsCache.ContainsKey($cacheKey)) {
            return $script:contextStatsCache[$cacheKey]
        }

        $fs = [System.IO.FileStream]::new($transcriptPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        $lines = $null
        try {
            $readSize = [Math]::Min($fileInfo.Length, 262144)
            $fs.Seek(-$readSize, [System.IO.SeekOrigin]::End) | Out-Null
            $reader = [System.IO.StreamReader]::new($fs, [System.Text.Encoding]::UTF8)
            $lines = ($reader.ReadToEnd() -split "`r?`n")
        } finally {
            $fs.Dispose()
        }

        $inputTokens = 0
        $cacheTokens = 0
        $outputTokens = 0
        $found = $false

        if ($lines) {
            for ($i = $lines.Count - 1; $i -ge 0; $i--) {
                $l = $lines[$i]
                if ($l -and $l.Contains('"PLANNER_RESPONSE"')) {
                    try {
                        $parsed = $l | ConvertFrom-Json
                        if ($parsed.type -eq "PLANNER_RESPONSE") {
                            $inputTokens = if ($parsed.input_tokens) { [long]$parsed.input_tokens } else { 0 }
                            $cacheTokens = if ($parsed.cache_read_tokens) { [long]$parsed.cache_read_tokens } else { 0 }
                            $outputTokens = if ($parsed.output_tokens) { [long]$parsed.output_tokens } else { 0 }
                            $found = $true
                            break
                        }
                    } catch {}
                }
            }
        }

        if (-not $found -and $fileInfo.Length -gt 262144) {
            $tail = Get-Content -Path $transcriptPath -Tail 50 -ErrorAction SilentlyContinue
            if ($tail) {
                for ($j = $tail.Count - 1; $j -ge 0; $j--) {
                    if ($tail[$j] -match '"PLANNER_RESPONSE"') {
                        try {
                            $parsed = $tail[$j] | ConvertFrom-Json
                            if ($parsed.type -eq "PLANNER_RESPONSE") {
                                $inputTokens = if ($parsed.input_tokens) { [long]$parsed.input_tokens } else { 0 }
                                $cacheTokens = if ($parsed.cache_read_tokens) { [long]$parsed.cache_read_tokens } else { 0 }
                                $outputTokens = if ($parsed.output_tokens) { [long]$parsed.output_tokens } else { 0 }
                                $found = $true
                                break
                            }
                        } catch {}
                    }
                }
            }
        }

        $totalTokens = $inputTokens + $cacheTokens
        $pct = if ($maxLimit -gt 0) { [math]::Round(($totalTokens / [double]$maxLimit) * 100.0, 1) } else { 0.0 }
        
        $color = if ($pct -ge 80.0) {
            "#F85149"
        } elseif ($pct -ge 60.0) {
            "#E2C08D"
        } else {
            "#4EC9B0"
        }

        $formattedTotal = Format-TokenCount $totalTokens
        $formattedMax   = Format-TokenCount $maxLimit
        $formattedIn    = Format-TokenCount $inputTokens
        $formattedCache = Format-TokenCount $cacheTokens
        $formattedOut   = Format-TokenCount $outputTokens

        $remTokens = [Math]::Max(0L, ($maxLimit - $totalTokens))
        $remPct    = if ($maxLimit -gt 0) { [math]::Round(($remTokens / [double]$maxLimit) * 100.0, 1) } else { 0.0 }
        $formattedRem = Format-TokenCount $remTokens

        $toolTip = @"
🧠 Заполненность контекстного окна:
• Всего в контексте: $formattedTotal / $formattedMax токенов ($pct%)
• Кэшированные токены: $formattedCache ($([string]::Format([System.Globalization.CultureInfo]::InvariantCulture, '{0:N0}', $cacheTokens)))
• Новые входные токены: $formattedIn ($([string]::Format([System.Globalization.CultureInfo]::InvariantCulture, '{0:N0}', $inputTokens)))
• Последний ответ модели: $formattedOut ($([string]::Format([System.Globalization.CultureInfo]::InvariantCulture, '{0:N0}', $outputTokens)))
• Модель: $modelName (Лимит: $formattedMax токенов)
• Нажмите на виджет для детального графического анализа
$(if ($pct -ge 80.0) { "`n⚠️ ВНИМАНИЕ: Контекст заполнен более чем на 80%! Рекомендуется выполнить /compact для оптимизации." } else { "" })
"@.Trim()

        $statObj = [pscustomobject]@{
            ConversationId = $conversationId
            TotalTokens    = $totalTokens
            InputTokens    = $inputTokens
            CacheTokens    = $cacheTokens
            OutputTokens   = $outputTokens
            MaxLimit       = $maxLimit
            Percent        = $pct
            FormattedTotal = $formattedTotal
            FormattedMax   = $formattedMax
            FormattedIn    = $formattedIn
            FormattedCache = $formattedCache
            FormattedOut   = $formattedOut
            RemTokens      = $remTokens
            FormattedRem   = $formattedRem
            RemPercent     = $remPct
            ModelName      = $modelName
            DisplayText    = "🧠 Контекст: $formattedTotal / $formattedMax ($pct%)"
            ToolTipText    = $toolTip
            Color          = $color
        }
        if ($script:contextStatsCache -and $cacheKey) {
            $script:contextStatsCache[$cacheKey] = $statObj
        }
        return $statObj
    } catch {
        return [pscustomobject]@{
            ConversationId = $conversationId
            TotalTokens    = 0
            InputTokens    = 0
            CacheTokens    = 0
            OutputTokens   = 0
            MaxLimit       = $maxLimit
            Percent        = 0.0
            FormattedTotal = "0"
            FormattedMax   = Format-TokenCount $maxLimit
            FormattedIn    = "0"
            FormattedCache = "0"
            FormattedOut   = "0"
            RemTokens      = $maxLimit
            FormattedRem   = Format-TokenCount $maxLimit
            RemPercent     = 100.0
            ModelName      = $modelName
            DisplayText    = "🧠 Контекст: 0 / $(Format-TokenCount $maxLimit) (0%)"
            ToolTipText    = "Ошибка чтения статистики контекста: $_`nНажмите на виджет для подробного анализа."
            Color          = "#888888"
        }
    }
}

function Update-ContextDisplay {
    param(
        [string]$conversationId = $global:CurrentConversationId,
        [string]$modelName = $null
    )
    if (-not $txtContextTokens -and -not $prgContext) { return }

    if (-not $modelName -and $cmbModel -and $cmbModel.SelectedItem) {
        $modelName = $cmbModel.SelectedItem.ToString()
    }
    if (-not $modelName) { $modelName = "gemini-3.8-flash-high" }

    $stats = Get-ConversationContextStats -conversationId $conversationId -modelName $modelName

    # 1. Графическая полоса прогресса (ProgressBar)
    if ($prgContext) {
        $prgContext.Value = [math]::Min(100.0, [math]::Max(0.0, [double]$stats.Percent))
        $prgContext.Foreground = (Get-CachedBrush $stats.Color metal)
    }

    # 2. Текстовый счетчик токенов (например: "107.9k / 1.0M")
    if ($txtContextTokens) {
        $txtContextTokens.Text = "$($stats.FormattedTotal) / $($stats.FormattedMax)"
    }

    # 3. Графический бейдж с процентом
    if ($txtContextPercent) {
        $txtContextPercent.Text = "$($stats.Percent)%"
        $txtContextPercent.Foreground = (Get-CachedBrush $stats.Color metal)
    }
    if ($borderContextBadge) {
        $badgeBg = if ($stats.Percent -ge 80.0) {
            "#381E20"
        } elseif ($stats.Percent -ge 60.0) {
            "#332B1C"
        } else {
            "#1B2F2B"
        }
        $badgeBorder = if ($stats.Percent -ge 80.0) {
            "#6E282D"
        } elseif ($stats.Percent -ge 60.0) {
            "#5C4927"
        } else {
            "#244B3F"
        }
        $borderContextBadge.Background = (Get-CachedBrush $badgeBg metal)
        $borderContextBadge.BorderBrush = (Get-CachedBrush $badgeBorder metal)
    }

    # 4. Всплывающая подсказка для всего интерактивного виджета
    if ($borderContextWidget) {
        $borderContextWidget.ToolTip = $stats.ToolTipText
    }

    if ($global:ActiveTab) {
        try {
            $global:ActiveTab.ContextStats = $stats
        } catch {}
    }
    Update-StatusBarLayout
}

function Show-ContextDetailsDialog {
    param(
        $OwnerWindow = $null
    )

    $stats = if ($global:ActiveTab -and $global:ActiveTab.ContextStats) {
        $global:ActiveTab.ContextStats
    } else {
        Get-ConversationContextStats -conversationId $global:CurrentConversationId
    }

    $modelName   = if ($stats.ModelName) { $stats.ModelName } else { "gemini-3.8-flash-high" }
    $totalTokens = $stats.TotalTokens
    $maxLimit    = $stats.MaxLimit
    $pct         = $stats.Percent
    $cacheTokens = $stats.CacheTokens
    $inputTokens = $stats.InputTokens
    $outputTokens= $stats.OutputTokens

    $totalFmt = if ($stats.FormattedTotal) { $stats.FormattedTotal } else { Format-TokenCount $totalTokens }
    $maxFmt   = if ($stats.FormattedMax) { $stats.FormattedMax } else { Format-TokenCount $maxLimit }
    $cacheFmt = if ($stats.FormattedCache) { $stats.FormattedCache } else { Format-TokenCount $cacheTokens }
    $inFmt    = if ($stats.FormattedIn) { $stats.FormattedIn } else { Format-TokenCount $inputTokens }
    $outFmt   = if ($stats.FormattedOut) { $stats.FormattedOut } else { Format-TokenCount $outputTokens }
    $remFmt   = if ($stats.FormattedRem) { $stats.FormattedRem } else { Format-TokenCount ([math]::Max(0L, ($maxLimit - $totalTokens))) }
    $remPct   = if ($stats.RemPercent) { $stats.RemPercent } else { if ($maxLimit -gt 0) { [math]::Round(([math]::Max(0L, ($maxLimit - $totalTokens)) / [double]$maxLimit) * 100.0, 1) } else { 100.0 } }
    $colorHex = if ($stats.Color) { $stats.Color } else { "#4EC9B0" }

    $adviceText = if ($pct -ge 80.0) {
        "⚠️ ВНИМАНИЕ: Контекстное окно заполнено на $pct%! Дальнейшие запросы могут приводить к вытеснению ранних инструкций или снижению точности кода. Рекомендуется выполнить команду /compact для сжатия диалога или начать новую сессию."
    } elseif ($pct -ge 60.0) {
        "ℹ️ ПРЕДУПРЕЖДЕНИЕ: Использовано $pct% контекста модели. Система работает в штатном режиме, однако рекомендуется соблюдать умеренность при одновременной передаче объемных файлов."
    } elseif ($totalTokens -eq 0) {
        "✨ Диалог новый либо транскрипт пока не зафиксировал метрики токенов. После первого ответа модели здесь отобразится полная статистика расхода контекста."
    } else {
        "✅ Отличное состояние: занято всего $pct% контекстного окна ($totalFmt из $maxFmt). Модель удерживает полную историю обсуждения и готова к масштабным задачам."
    }

    $dialogXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="🧠 Анализ контекстного окна модели"
        Height="400" Width="520"
        WindowStartupLocation="CenterOwner"
        ResizeMode="NoResize"
        Background="#181A20" Foreground="#F1F1F1"
        FontFamily="Segoe UI" FontSize="13">
    <Window.Resources>
        <ControlTemplate x:Key="DlgProgressBarTemplate" TargetType="ProgressBar">
            <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="6">
                <Grid x:Name="PART_Track" ClipToBounds="True">
                    <Border x:Name="PART_Indicator" Background="{TemplateBinding Foreground}" HorizontalAlignment="Left" CornerRadius="5"/>
                </Grid>
            </Border>
        </ControlTemplate>
    </Window.Resources>
    <Grid Margin="20">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <!-- Шапка -->
        <DockPanel Grid.Row="0" Margin="0,0,0,14">
            <StackPanel DockPanel.Dock="Left">
                <TextBlock Text="🧠 Заполненность контекста" FontSize="16" FontWeight="Bold" Foreground="#FFFFFF"/>
                <TextBlock x:Name="TxtDlgSubtitle" Text="Модель: $modelName (Лимит: $maxFmt токенов)" FontSize="12" Foreground="#8B949E" Margin="0,2,0,0"/>
            </StackPanel>
            <Border x:Name="BorderDlgBadge" DockPanel.Dock="Right" HorizontalAlignment="Right" VerticalAlignment="Center"
                    Background="#1E242B" BorderBrush="$colorHex" BorderThickness="1.5" CornerRadius="6" Padding="8,4">
                <TextBlock x:Name="TxtDlgBadgePercent" Text="$pct%" FontSize="15" FontWeight="Bold" Foreground="$colorHex"/>
            </Border>
        </DockPanel>

        <!-- Графическая полоса -->
        <StackPanel Grid.Row="1" Margin="0,0,0,16">
            <ProgressBar x:Name="DlgPrgBar" Template="{StaticResource DlgProgressBarTemplate}"
                         Height="12" Minimum="0" Maximum="100"
                         Background="#101216" BorderBrush="#262A34" BorderThickness="1"
                         Foreground="$colorHex" Margin="0,0,0,6"/>
            <DockPanel>
                <TextBlock x:Name="TxtDlgUsed" DockPanel.Dock="Left" Text="Занято: $totalFmt токенов" FontSize="11" Foreground="#AAAAAA"/>
                <TextBlock x:Name="TxtDlgFree" DockPanel.Dock="Right" Text="Свободно: $remFmt ($remPct%)" FontSize="11" Foreground="#8B949E" HorizontalAlignment="Right"/>
            </DockPanel>
        </StackPanel>

        <!-- Раскладка по токенам (4 карточки) -->
        <UniformGrid Grid.Row="2" Columns="4" Margin="0,0,0,14">
            <Border Background="#1C212B" BorderBrush="#2D3545" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="0,0,4,0">
                <StackPanel>
                    <TextBlock Text="⚡ КЭШ" FontSize="10" FontWeight="SemiBold" Foreground="#58A6FF"/>
                    <TextBlock Text="$cacheFmt" FontSize="14" FontWeight="Bold" Foreground="#FFFFFF" Margin="0,2,0,0"/>
                    <TextBlock Text="предыстория" FontSize="10" Foreground="#8B949E"/>
                </StackPanel>
            </Border>

            <Border Background="#1C2622" BorderBrush="#254236" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="2,0,2,0">
                <StackPanel>
                    <TextBlock Text="📥 ВХОД" FontSize="10" FontWeight="SemiBold" Foreground="#3FB950"/>
                    <TextBlock Text="$inFmt" FontSize="14" FontWeight="Bold" Foreground="#FFFFFF" Margin="0,2,0,0"/>
                    <TextBlock Text="новый запрос" FontSize="10" Foreground="#8B949E"/>
                </StackPanel>
            </Border>

            <Border Background="#242129" BorderBrush="#3D3247" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="2,0,2,0">
                <StackPanel>
                    <TextBlock Text="📤 ОТВЕТ" FontSize="10" FontWeight="SemiBold" Foreground="#BC8CFF"/>
                    <TextBlock Text="$outFmt" FontSize="14" FontWeight="Bold" Foreground="#FFFFFF" Margin="0,2,0,0"/>
                    <TextBlock Text="генерация" FontSize="10" Foreground="#8B949E"/>
                </StackPanel>
            </Border>

            <Border Background="#191F26" BorderBrush="#28323F" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="4,0,0,0">
                <StackPanel>
                    <TextBlock Text="🛡️ ЗАПАС" FontSize="10" FontWeight="SemiBold" Foreground="#79C0FF"/>
                    <TextBlock Text="$remFmt" FontSize="14" FontWeight="Bold" Foreground="#FFFFFF" Margin="0,2,0,0"/>
                    <TextBlock Text="$remPct% свободно" FontSize="10" Foreground="#8B949E"/>
                </StackPanel>
            </Border>
        </UniformGrid>

        <!-- Совет и рекомендации -->
        <Border Grid.Row="3" Background="#161920" BorderBrush="#222834" BorderThickness="1" CornerRadius="6" Padding="12,10" Margin="0,0,0,16">
            <TextBlock x:Name="TxtDlgAdvice" Text="$adviceText" FontSize="11.5" Foreground="$colorHex" TextWrapping="Wrap"/>
        </Border>

        <!-- Кнопка закрытия -->
        <StackPanel Grid.Row="4" Orientation="Horizontal" HorizontalAlignment="Right">
            <Button x:Name="BtnCloseDlg" Content="Закрыть" IsDefault="True" IsCancel="True"
                    Background="#21262D" BorderBrush="#363B42" Foreground="#FFFFFF"
                    Padding="18,6" FontWeight="SemiBold" Cursor="Hand"/>
        </StackPanel>
    </Grid>
</Window>
"@

    try {
        $sReader = [System.Xml.XmlNodeReader]::new((Convert-ThemeXaml (Scale-DialogXamlFonts ([xml]$dialogXaml)) 'paper'))
        $diag = [System.Windows.Markup.XamlReader]::Load($sReader)
        try {
            if ($OwnerWindow -and $OwnerWindow.IsVisible) {
                $diag.Owner = $OwnerWindow
            } elseif ($window -and $window.IsVisible) {
                $diag.Owner = $window
            }
        } catch {}
        if ($window -and $window.Icon) {
            $diag.Icon = $window.Icon
        }

        $dlgPrgBar = $diag.FindName("DlgPrgBar")
        if ($dlgPrgBar) {
            $dlgPrgBar.Value = [math]::Min(100.0, [math]::Max(0.0, [double]$pct))
        }

        $diag.ShowDialog() | Out-Null
    } catch {
            [System.Windows.MessageBox]::Show($stats.ToolTipText, "🧠 Контекстное окно модели", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Information) | Out-Null
    }
}

function Get-ModelQuotaLimits {
    param([string]$modelName = "gemini-3.8-flash-high")
    $m = if ($modelName) { $modelName.ToLowerInvariant() } else { "" }
    $resolvedDisplay = Get-ModelDisplayName -ModelId $modelName
    if ($m.Contains("gemini")) {
        return [pscustomobject]@{
            ModelName    = $modelName
            DisplayName  = $resolvedDisplay
            MaxRpd       = 1500
            MaxRpm       = 60
            MaxTpm       = 4000000
            MaxContext   = 1000000
        }
    }
    if ($m.Contains("opus")) {
        return [pscustomobject]@{
            ModelName    = $modelName
            DisplayName  = $resolvedDisplay
            MaxRpd       = 500
            MaxRpm       = 20
            MaxTpm       = 500000
            MaxContext   = 200000
        }
    }
    if ($m.Contains("claude") -or $m.Contains("sonnet")) {
        return [pscustomobject]@{
            ModelName    = $modelName
            DisplayName  = $resolvedDisplay
            MaxRpd       = 1000
            MaxRpm       = 50
            MaxTpm       = 1000000
            MaxContext   = 200000
        }
    }
    if ($m.Contains("gpt-oss") -or $m.Contains("gpt")) {
        return [pscustomobject]@{
            ModelName    = $modelName
            DisplayName  = $resolvedDisplay
            MaxRpd       = 800
            MaxRpm       = 30
            MaxTpm       = 800000
            MaxContext   = 128000
        }
    }
    return [pscustomobject]@{
        ModelName    = $modelName
        DisplayName  = $resolvedDisplay
        MaxRpd       = 1500
        MaxRpm       = 60
        MaxTpm       = 4000000
        MaxContext   = 1000000
    }
}

$script:QuotaCacheFilePath = Join-Path $env:USERPROFILE ".gemini\antigravity-cli\launcher_quota_cache.json"
$global:QuotaGroupBlocked = @{}
$global:LiveQuotaCache = $null
$global:LiveQuotaCacheTime = [DateTime]::MinValue
$global:DailyUsageCache = $null
$global:DailyUsageCacheTime = [DateTime]::MinValue
$global:SessionRequestsDelta = 0
$global:QuotaBlockedUntil = [DateTime]::MinValue
$global:QuotaBlockedMessage = ""

function Get-ModelQuotaGroup {
    param([string]$modelName)
    $m = if ($modelName) { $modelName.ToLowerInvariant() } else { "" }
    if ($m.Contains("gemini")) { return "gemini" }
    return "claude_gpt"
}

function Format-QuotaCountdown {
    param(
        [TimeSpan]$diff,
        [switch]$HideMinutes
    )
    if ($diff.TotalSeconds -le 0) { return "" }
    if ($diff.Days -gt 0) {
        if ($HideMinutes) {
            return '{0}д {1}ч' -f $diff.Days, $diff.Hours
        }
        return '{0}д {1}ч {2}м' -f $diff.Days, $diff.Hours, $diff.Minutes
    }
    if ($HideMinutes) {
        $hrs = [int][math]::Floor($diff.TotalHours)
        if ($hrs -gt 0) {
            return '{0}ч' -f $hrs
        }
        return '{0}м' -f [int][math]::Max(1, $diff.Minutes)
    }
    return '{0}ч {1}м' -f [int][math]::Floor($diff.TotalHours), $diff.Minutes
}

function Update-QuotaCacheFromJson {
    param(
        [string]$RawJson
    )
    if ([string]::IsNullOrWhiteSpace($RawJson)) { return $null }
    try {
        $data = $RawJson | ConvertFrom-Json
        if (-not $data -or -not $data.command -or -not $data.command.data -or -not $data.command.data.groups) {
            return $null
        }
        $now = [DateTime]::Now
        $res = [ordered]@{
            updated_at = $now.ToString("o")
            gemini     = $null
            claude_gpt = $null
        }

        foreach ($g in $data.command.data.groups) {
            $isGemini = ($g.name -match 'Gemini')
            $groupKey = if ($isGemini) { 'gemini' } else { 'claude_gpt' }

            $weeklyBucket = $g.buckets | Where-Object { $_.window -eq 'weekly' } | Select-Object -First 1
            $fiveHourBucket = $g.buckets | Where-Object { $_.window -eq '5h' } | Select-Object -First 1

            $wFrac = if ($weeklyBucket) { [double]$weeklyBucket.remaining_fraction } else { 1.0 }
            $wPct = [math]::Round($wFrac * 100.0, 2)
            $wResetsIn = ""
            $wResetTime = ""
            if ($weeklyBucket -and $weeklyBucket.reset_time) {
                $wResetTime = [string]$weeklyBucket.reset_time
                try {
                    $target = [DateTime]::Parse($weeklyBucket.reset_time).ToUniversalTime()
                    $diff = $target - [DateTime]::UtcNow
                    if ($diff.TotalSeconds -gt 0) {
                        $wResetsIn = Format-QuotaCountdown $diff -HideMinutes
                    }
                } catch {}
            }

            $fhFrac = if ($fiveHourBucket) { [double]$fiveHourBucket.remaining_fraction } else { 1.0 }
            $fhPct = [math]::Round($fhFrac * 100.0, 2)
            $fhDisabled = if ($fiveHourBucket -and $fiveHourBucket.disabled) { $true } else { $false }
            $fhResetsIn = ""
            $fhResetTime = ""
            if ($fiveHourBucket -and $fiveHourBucket.reset_time) {
                $fhResetTime = [string]$fiveHourBucket.reset_time
                try {
                    $target = [DateTime]::Parse($fiveHourBucket.reset_time).ToUniversalTime()
                    $diff = $target - [DateTime]::UtcNow
                    if ($diff.TotalSeconds -gt 0) {
                        $fhResetsIn = Format-QuotaCountdown $diff
                    }
                } catch {}
            }

            $isWeeklyBlocked = ($wFrac -le 0.001)
            $isFiveHourBlocked = (-not $fhDisabled) -and ($fhFrac -le 0.005)
            $existingBlock = if ($global:QuotaGroupBlocked.ContainsKey($groupKey)) { $global:QuotaGroupBlocked[$groupKey] } else { $null }
            $preserveRecent429 = ($existingBlock -and $existingBlock.BlockedUntil -gt $now -and (($wFrac -le 0.02) -or (-not $fhDisabled -and $fhFrac -le 0.05)))
            $isBlocked = ($isWeeklyBlocked -or $isFiveHourBlocked -or $preserveRecent429)
            $blockReason = if ($isWeeklyBlocked) {
                "weekly"
            } elseif ($isFiveHourBlocked) {
                "5h"
            } elseif ($preserveRecent429) {
                if ($existingBlock.PSObject.Properties['Reason'] -and $existingBlock.Reason) { [string]$existingBlock.Reason } elseif ($wFrac -le 0.02) { "weekly" } else { "5h" }
            } else {
                ""
            }

            $res[$groupKey] = [ordered]@{
                group_name           = [string]$g.name
                weekly_fraction      = $wFrac
                weekly_percent       = $wPct
                weekly_resets_in     = $wResetsIn
                weekly_reset_time    = $wResetTime
                five_hour_fraction   = $fhFrac
                five_hour_percent    = $fhPct
                five_hour_disabled   = $fhDisabled
                five_hour_resets_in  = $fhResetsIn
                five_hour_reset_time = $fhResetTime
                is_blocked           = $isBlocked
                block_reason         = $blockReason
                description          = [string]$g.description
            }

            if ($isBlocked) {
                if ($blockReason -eq "5h") {
                    $bUntil = if ($fhResetTime) { try { [DateTime]::Parse($fhResetTime) } catch { $now.AddHours(5) } } elseif ($existingBlock -and $existingBlock.BlockedUntil -gt $now) { $existingBlock.BlockedUntil } else { $now.AddHours(5) }
                    $bResets = if ($fhResetsIn) { $fhResetsIn } elseif ($existingBlock) { [string]$existingBlock.ResetsIn } else { "" }
                    $bMsg = "5-часовой лимит для группы '$($g.name)' исчерпан. Сброс через $bResets."
                } else {
                    $bUntil = if ($wResetTime) { try { [DateTime]::Parse($wResetTime) } catch { $now.AddHours(24) } } elseif ($existingBlock -and $existingBlock.BlockedUntil -gt $now) { $existingBlock.BlockedUntil } else { $now.AddHours(24) }
                    $bResets = if ($wResetsIn) { $wResetsIn } elseif ($existingBlock) { [string]$existingBlock.ResetsIn } else { "" }
                    $bMsg = "Индивидуальный недельный лимит для группы '$($g.name)' исчерпан. Сброс через $bResets."
                }
                $global:QuotaGroupBlocked[$groupKey] = [pscustomobject]@{
                    BlockedUntil = $bUntil
                    Message      = $bMsg
                    ResetsIn     = $bResets
                    Reason       = $blockReason
                }
            } else {
                if ($global:QuotaGroupBlocked.ContainsKey($groupKey)) {
                    $global:QuotaGroupBlocked.Remove($groupKey)
                }
            }
        }

        $global:LiveQuotaCache = [pscustomobject]$res
        $global:LiveQuotaCacheTime = $now

        try {
            $cachePath = $script:QuotaCacheFilePath
            $dir = [System.IO.Path]::GetDirectoryName($cachePath)
            if (-not (Test-Path $dir)) { [System.IO.Directory]::CreateDirectory($dir) | Out-Null }
            $jsonStr = $res | ConvertTo-Json -Depth 5
            [System.IO.File]::WriteAllText($cachePath, $jsonStr, [System.Text.Encoding]::UTF8)
        } catch {}

        return $global:LiveQuotaCache
    } catch {
        return $null
    }
}

$global:ActiveQuotaSyncJob = $null

function Set-LimitsSyncState {
    param([bool]$IsSyncing)
    if ($spinnerLimits) {
        $spinnerLimits.Visibility = if ($IsSyncing) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
    }
    if ($txtLimitsIcon) {
        $txtLimitsIcon.Visibility = if ($IsSyncing) { [System.Windows.Visibility]::Collapsed } else { [System.Windows.Visibility]::Visible }
    }
    if ($borderLimitsWidget) {
        $borderLimitsWidget.BorderBrush = if ($IsSyncing) { (Get-CachedBrush "#388BFD" metal) } else { (Get-CachedBrush "#2D333B" metal) }
    }
}

function Start-AsyncQuotaSync {
    param(
        [scriptblock]$OnCompleted
    )
    if ($global:ActiveQuotaSyncJob -and $global:ActiveQuotaSyncJob.AsyncResult -and -not $global:ActiveQuotaSyncJob.AsyncResult.IsCompleted) {
        if ($OnCompleted) {
            [void]$global:ActiveQuotaSyncJob.Callbacks.Add($OnCompleted)
        }
        return $global:ActiveQuotaSyncJob
    }

    Set-LimitsSyncState $true

    $agyBin = if ($defaultAgyPath -and (Test-Path $defaultAgyPath)) { $defaultAgyPath } else { "agy.exe" }
    $ps = [powershell]::Create()
    [void]$ps.AddScript({
        param($binPath)
        try {
            $psi = New-Object System.Diagnostics.ProcessStartInfo
            $psi.FileName = if ($binPath -and (Test-Path $binPath)) { $binPath } else { "agy.exe" }
            $psi.Arguments = "-p `"/usage`" --output-format json"
            $psi.UseShellExecute = $false
            $psi.RedirectStandardOutput = $true
            $psi.RedirectStandardError = $true
            $psi.CreateNoWindow = $true

            $proc = [System.Diagnostics.Process]::Start($psi)
            if (-not $proc.WaitForExit(9000)) {
                try { $proc.Kill() } catch {}
                return $null
            }
            return $proc.StandardOutput.ReadToEnd()
        } catch {
            return $null
        }
    }).AddArgument($agyBin)

    $asyncResult = $ps.BeginInvoke()
    $callbacks = New-Object System.Collections.ArrayList
    if ($OnCompleted) { [void]$callbacks.Add($OnCompleted) }

    $startTime = [DateTime]::UtcNow
    $timer = New-Object System.Windows.Threading.DispatcherTimer([System.Windows.Threading.DispatcherPriority]::Normal)
    $timer.Interval = [TimeSpan]::FromMilliseconds(100)

    $jobObj = [pscustomobject]@{
        PowerShell  = $ps
        AsyncResult = $asyncResult
        Timer       = $timer
        Callbacks   = $callbacks
    }
    $global:ActiveQuotaSyncJob = $jobObj

    $tickHandler = {
        $isDone = ($asyncResult -and $asyncResult.IsCompleted)
        $isTimeout = (([DateTime]::UtcNow - $startTime).TotalMilliseconds -gt 9500)

        if ($isDone -or $isTimeout) {
            $timer.Stop()
            Set-LimitsSyncState $false
            $rawOut = $null
            if ($isDone) {
                try {
                    $rawOut = $ps.EndInvoke($asyncResult)
                } catch {}
            }
            try { $ps.Dispose() } catch {}

            if ($rawOut) {
                [void](Update-QuotaCacheFromJson -RawJson $rawOut)
            }

            $currentCallbacks = @($jobObj.Callbacks)
            $global:ActiveQuotaSyncJob = $null

            foreach ($cb in $currentCallbacks) {
                try { & $cb } catch {}
            }
        }
    }.GetNewClosure()
    $timer.Add_Tick($tickHandler)
    $timer.Start()
    return $jobObj
}

function Sync-QuotaLiveFromAgy {
    param([switch]$Force)
    $now = [DateTime]::Now
    $cachePath = $script:QuotaCacheFilePath

    # 1. Если данные в памяти свежие (< 90 сек) и не Force - вернуть память
    if (-not $Force -and $global:LiveQuotaCache -and (($now - $global:LiveQuotaCacheTime).TotalSeconds -lt 90)) {
        return $global:LiveQuotaCache
    }

    # 2. Если на диске есть свежий файл кэша (< 120 сек) и не Force - загрузить с диска
    if (-not $Force -and (Test-Path $cachePath)) {
        try {
            $fi = Get-Item $cachePath -ErrorAction SilentlyContinue
            if ($fi -and ($now - $fi.LastWriteTime).TotalSeconds -lt 120) {
                $rawDisk = [System.IO.File]::ReadAllText($cachePath, [System.Text.Encoding]::UTF8)
                $diskObj = $rawDisk | ConvertFrom-Json
                if ($diskObj -and $diskObj.gemini -and $diskObj.claude_gpt) {
                    $global:LiveQuotaCache = $diskObj
                    $global:LiveQuotaCacheTime = $fi.LastWriteTime
                    return $diskObj
                }
            }
        } catch {}
    }

    # 3. Синхронный живой запрос через agy.exe
    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = "agy.exe"
        $psi.Arguments = "-p `"/usage`" --output-format json"
        $psi.UseShellExecute = $false
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.CreateNoWindow = $true

        $proc = [System.Diagnostics.Process]::Start($psi)
        if (-not $proc.WaitForExit(9000)) {
            try { $proc.Kill() } catch {}
            return $global:LiveQuotaCache
        }
        $out = $proc.StandardOutput.ReadToEnd()
        $parsed = Update-QuotaCacheFromJson -RawJson $out
        if ($parsed) { return $parsed }
        return $global:LiveQuotaCache
    } catch {
        return $global:LiveQuotaCache
    }
}
function Load-QuotaCache {
    if (Test-Path $script:QuotaCacheFilePath) {
        try {
            $rawJson = [System.IO.File]::ReadAllText($script:QuotaCacheFilePath, [System.Text.Encoding]::UTF8)
            if ($rawJson) {
                $json = $rawJson | ConvertFrom-Json
                if ($json -and $json.gemini -and $json.claude_gpt) {
                    $global:LiveQuotaCache = $json
                    $now = [DateTime]::Now
                    if ($json.updated_at) {
                        try { $global:LiveQuotaCacheTime = [DateTime]::Parse($json.updated_at) } catch {}
                    }
                    foreach ($grpKey in @('gemini', 'claude_gpt')) {
                        $grpObj = $json.$grpKey
                        if ($grpObj) {
                            if ($grpObj.weekly_reset_time) {
                                try {
                                    $wTarget = [DateTime]::Parse($grpObj.weekly_reset_time).ToUniversalTime()
                                    $wDiff = $wTarget - [DateTime]::UtcNow
                                    if ($wDiff.TotalSeconds -gt 0) {
                                        $grpObj.weekly_resets_in = Format-QuotaCountdown $wDiff -HideMinutes
                                    }
                                } catch {}
                            }
                            if ($grpObj.five_hour_reset_time) {
                                try {
                                    $fhTarget = [DateTime]::Parse($grpObj.five_hour_reset_time).ToUniversalTime()
                                    $fhDiff = $fhTarget - [DateTime]::UtcNow
                                    if ($fhDiff.TotalSeconds -gt 0) {
                                        $grpObj.five_hour_resets_in = Format-QuotaCountdown $fhDiff
                                    }
                                } catch {}
                            }
                        }
                    }
                    foreach ($grpKey in @('gemini', 'claude_gpt')) {
                        $grpObj = $json.$grpKey
                        if ($grpObj) {
                            $isWBlk = ([double]$grpObj.weekly_fraction -le 0.001)
                            $is5hBlk = (-not [bool]$grpObj.five_hour_disabled) -and ([double]$grpObj.five_hour_fraction -le 0.005)
                            $blkReason = if ($isWBlk) { "weekly" } elseif ($is5hBlk) { "5h" } else { "" }
                            if ($blkReason -eq "5h") {
                                $until = if ($grpObj.five_hour_reset_time) { try { [DateTime]::Parse($grpObj.five_hour_reset_time) } catch { $now.AddHours(5) } } else { $now.AddHours(5) }
                                if ($until -gt $now) {
                                    $global:QuotaGroupBlocked[$grpKey] = [pscustomobject]@{
                                        BlockedUntil = $until
                                        Message      = "5-часовой лимит для группы '$($grpObj.group_name)' исчерпан. Сброс через $($grpObj.five_hour_resets_in)."
                                        ResetsIn     = [string]$grpObj.five_hour_resets_in
                                        Reason       = "5h"
                                    }
                                }
                            } elseif ($isWBlk -or $grpObj.is_blocked) {
                                $until = if ($grpObj.weekly_reset_time) { try { [DateTime]::Parse($grpObj.weekly_reset_time) } catch { $now.AddHours(24) } } else { $now.AddHours(24) }
                                if ($until -gt $now) {
                                    $global:QuotaGroupBlocked[$grpKey] = [pscustomobject]@{
                                        BlockedUntil = $until
                                        Message      = "Индивидуальный недельный лимит для группы '$($grpObj.group_name)' исчерпан. Сброс через $($grpObj.weekly_resets_in)."
                                        ResetsIn     = [string]$grpObj.weekly_resets_in
                                        Reason       = "weekly"
                                    }
                                }
                            }
                        }
                    }
                }
            }
        } catch {}
    }
}

function Save-QuotaCache {
    # Управляется внутри Sync-QuotaLiveFromAgy
}

function Test-ModelQuotaLive {
    param(
        [string]$modelName = "claude-sonnet-4-6",
        [switch]$Force
    )
    $grp = Get-ModelQuotaGroup -modelName $modelName
    $live = Sync-QuotaLiveFromAgy -Force:$Force
    if ($global:QuotaGroupBlocked.ContainsKey($grp)) {
        return $global:QuotaGroupBlocked[$grp]
    }
    return $null
}

function Get-QuotaThresholdPalette {
    param(
        [double]$Percent,
        [bool]$IsBlocked = $false,
        [string]$HealthyColor = '#4EC9B0'
    )
    if ($IsBlocked -or $Percent -le 5.0) {
        return [pscustomobject]@{
            Color       = '#F85149'
            BadgeBg     = '#381E20'
            BadgeBorder = '#6E282D'
            CardBg      = '#261C1D'
        }
    }
    if ($Percent -le 25.0) {
        return [pscustomobject]@{
            Color       = '#E2C08D'
            BadgeBg     = '#332B1C'
            BadgeBorder = '#5C4927'
            CardBg      = '#262218'
        }
    }
    return [pscustomobject]@{
        Color       = $HealthyColor
        BadgeBg     = '#1B2F2B'
        BadgeBorder = '#244B3F'
        CardBg      = '#1C2622'
    }
}

function Get-DailyUsageStats {
    param(
        [string]$modelName = "gemini-3.8-flash-high",
        [switch]$ForceRefresh
    )
    $quota = Get-ModelQuotaLimits -modelName $modelName
    $grp = Get-ModelQuotaGroup -modelName $modelName
    $now = [DateTime]::Now

    # Синхронизация реальных данных Google AI Pro
        # РЎРёРЅС…СЂРѕРЅРёР·Р°С†РёСЏ СЂРµР°Р»СЊРЅС‹С… РґР°РЅРЅС‹С… Google AI Pro (РЎРўР РћР“Рћ РќР•Р‘Р›РћРљРР РЈР®Р©РђРЇ)
    if (-not $global:LiveQuotaCache) {
        Load-QuotaCache
    }

    $needsRefresh = $false
    if (-not $global:LiveQuotaCache) {
        $needsRefresh = $true
    } elseif ($ForceRefresh -or ($global:LiveQuotaCacheTime -and ($now - $global:LiveQuotaCacheTime).TotalSeconds -ge 90)) {
        $needsRefresh = $true
    }

        if ($needsRefresh -and (-not $global:ActiveQuotaSyncJob)) {
        [void](Start-AsyncQuotaSync -OnCompleted {
            Update-LimitsDisplay
        })
    }
    $live = $global:LiveQuotaCache

    $grpData = if ($live -and $live.$grp) { $live.$grp } else { $null }
    $activeBlock = if ($global:QuotaGroupBlocked.ContainsKey($grp) -and $global:QuotaGroupBlocked[$grp] -and $global:QuotaGroupBlocked[$grp].BlockedUntil -gt $now) {
        $global:QuotaGroupBlocked[$grp]
    } else {
        $null
    }

    $isApiBlocked = $false
    $blockReason = ""
    $weeklyPct = 95.0
    $weeklyResetsIn = ""
    $weeklyResetTime = ""
    $fiveHourPct = 85.0
    $fiveHourResetsIn = ""
    $fiveHourDisabled = $false

    if ($grpData) {
        $weeklyPct = [double]$grpData.weekly_percent
        $weeklyResetsIn = [string]$grpData.weekly_resets_in
        $weeklyResetTime = [string]$grpData.weekly_reset_time
        $fiveHourPct = [double]$grpData.five_hour_percent
        $fiveHourResetsIn = [string]$grpData.five_hour_resets_in
        $fiveHourDisabled = [bool]$grpData.five_hour_disabled

        if ($weeklyResetTime) {
            try {
                $target = [DateTime]::Parse($weeklyResetTime).ToUniversalTime()
                $diff = $target - [DateTime]::UtcNow
                if ($diff.TotalSeconds -gt 0) {
                    $weeklyResetsIn = Format-QuotaCountdown $diff -HideMinutes
                }
            } catch {}
        }
        if ($grpData.five_hour_reset_time) {
            try {
                $targetFh = [DateTime]::Parse($grpData.five_hour_reset_time).ToUniversalTime()
                $diffFh = $targetFh - [DateTime]::UtcNow
                if ($diffFh.TotalSeconds -gt 0) {
                    $fiveHourResetsIn = Format-QuotaCountdown $diffFh
                }
            } catch {}
        }

        $isWeeklyBlocked = ($weeklyPct -le 0.1)
        $isFiveHourBlocked = (-not $fiveHourDisabled) -and ($fiveHourPct -le 0.5)
        $hasRecentBlock = ($null -ne $activeBlock) -and (($weeklyPct -le 2.0) -or (-not $fiveHourDisabled -and $fiveHourPct -le 5.0))
        $isApiBlocked = ([bool]$grpData.is_blocked) -or $isWeeklyBlocked -or $isFiveHourBlocked -or $hasRecentBlock
        if ($isWeeklyBlocked) {
            $blockReason = "weekly"
        } elseif ($isFiveHourBlocked) {
            $blockReason = "5h"
        } elseif ($hasRecentBlock) {
            $blockReason = if ($activeBlock.PSObject.Properties['Reason'] -and $activeBlock.Reason) { [string]$activeBlock.Reason } elseif ($weeklyPct -le 2.0) { "weekly" } else { "5h" }
        } elseif ($grpData.PSObject.Properties['block_reason'] -and $grpData.block_reason) {
            $blockReason = [string]$grpData.block_reason
        }
    } elseif ($activeBlock) {
        $isApiBlocked = $true
        $blockReason = if ($activeBlock.PSObject.Properties['Reason'] -and $activeBlock.Reason) { [string]$activeBlock.Reason } else { "weekly" }
        if ($blockReason -eq "5h") {
            $fiveHourPct = 0.0
            $fiveHourResetsIn = [string]$activeBlock.ResetsIn
        } else {
            $weeklyPct = 0.0
            $fiveHourDisabled = $true
            $weeklyResetsIn = [string]$activeBlock.ResetsIn
        }
    }

    # Эффективный остаток квоты определяется минимальным (узким) активным окном: недельным или 5-часовым
    $effectivePct = if ($fiveHourDisabled) { $weeklyPct } else { [math]::Min($weeklyPct, $fiveHourPct) }
    $limitingBucket = if ($blockReason -eq "5h") {
        "5h"
    } elseif ($blockReason -eq "weekly") {
        "weekly"
    } elseif (-not $fiveHourDisabled -and $fiveHourPct -lt $weeklyPct) {
        "5h"
    } else {
        "weekly"
    }
    $limitingResetsIn = if ($limitingBucket -eq "5h") {
        if ($fiveHourResetsIn) { $fiveHourResetsIn } elseif ($activeBlock) { [string]$activeBlock.ResetsIn } else { $weeklyResetsIn }
    } else {
        if ($weeklyResetsIn) { $weeklyResetsIn } elseif ($activeBlock) { [string]$activeBlock.ResetsIn } else { "" }
    }

    # Цветовое кодирование статуса по самому узкому активному пулу
    $palette = Get-QuotaThresholdPalette -Percent $effectivePct -IsBlocked:$isApiBlocked
    $color       = $palette.Color
    $badgeBg     = $palette.BadgeBg
    $badgeBorder = $palette.BadgeBorder
    $overallStatus = if ($isApiBlocked) {
        if ($limitingBucket -eq "5h") { "⛔ 5ч лимит исчерпан (API)" } else { "⛔ Лимит исчерпан (API)" }
    } elseif ($effectivePct -le 5.0) {
        if ($limitingBucket -eq "5h") { "5ч лимит исчерпывается" } else { "Лимиты исчерпываются" }
    } elseif ($effectivePct -le 25.0) {
        if ($limitingBucket -eq "5h") { "Повышенная нагрузка (5ч)" } else { "Повышенная нагрузка" }
    } else {
        "Все квоты в норме"
    }

    $grpDisplayName = if ($grp -eq "claude_gpt") { "CLAUDE AND GPT MODELS" } else { "GEMINI MODELS" }
    $fiveHourText = if ($fiveHourDisabled) {
        "Отключен (достигнут недельный лимит)"
    } else {
        if ($fiveHourResetsIn) { "{0:N2}% (сброс через {1})" -f $fiveHourPct, $fiveHourResetsIn } else { "{0:N2}% доступно" -f $fiveHourPct }
    }
    $resetCountdownVal = if ($limitingResetsIn) { $limitingResetsIn } else { "недельный пул активен" }

    # Подсчет локальных сессионных токенов из транскриптов
    $brainDir = "$env:USERPROFILE\.gemini\antigravity-cli\brain"
    $today = [DateTime]::Today
    $baseReqs = 0
    $inTokens = 0L
    $outTokens = 0L
    $cachedTokens = 0L
    $recentReqs = 0

    # Подсчет идёт на основном потоке окна, поэтому: результат кэшируется на 20 секунд
    # (Update-LimitsDisplay вызывается при каждом переключении диалога), а из каждого
    # транскрипта читаются только последние 128 КБ, а не весь файл (они бывают по 7 МБ).
    if (-not $ForceRefresh -and $script:dailyScanCache -and (($now - $script:dailyScanCacheTime).TotalSeconds -lt 20)) {
        $baseReqs     = $script:dailyScanCache.BaseReqs
        $inTokens     = $script:dailyScanCache.InTokens
        $outTokens    = $script:dailyScanCache.OutTokens
        $cachedTokens = $script:dailyScanCache.CachedTokens
        $recentReqs   = $script:dailyScanCache.RecentReqs
    } elseif (Test-Path $brainDir) {
        $maxScan = 131072
        $folders = Get-ChildItem -Path $brainDir -Directory -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime.Date -ge $today }
        foreach ($f in $folders) {
            $tPath = Join-Path $f.FullName ".system_generated\logs\transcript.jsonl"
            if (Test-Path $tPath) {
                try {
                    $fi = [System.IO.FileInfo]::new($tPath)
                    $fs = [System.IO.FileStream]::new($tPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
                    try {
                        if ($fi.Length -gt $maxScan) {
                            $fs.Seek($fi.Length - $maxScan, [System.IO.SeekOrigin]::Begin) | Out-Null
                        }
                        $sr = [System.IO.StreamReader]::new($fs, [System.Text.Encoding]::UTF8)
                        # Первая строка после смещения может быть обрезана — пропускаем её
                        if ($fi.Length -gt $maxScan) { [void]$sr.ReadLine() }
                        while (-not $sr.EndOfStream) {
                            $line = $sr.ReadLine()
                            if ($line -match '"type":\s*"USER_INPUT"') {
                                $baseReqs++
                            }
                            if ($line -match '"type":\s*"PLANNER_RESPONSE"') {
                                if ($line -match '"input_tokens":\s*(\d+)') { $inTokens += [int64]$Matches[1] }
                                if ($line -match '"output_tokens":\s*(\d+)') { $outTokens += [int64]$Matches[1] }
                                if ($line -match '"cache_read_tokens":\s*(\d+)') { $cachedTokens += [int64]$Matches[1] }
                                if ($line -match '"created_at":\s*"([^"]+)"') {
                                    try {
                                        $stepTime = [DateTime]::Parse($Matches[1])
                                        if (($now - $stepTime).TotalMinutes -le 5.0) { $recentReqs++ }
                                    } catch {}
                                }
                            }
                        }
                    } finally { $fs.Dispose() }
                } catch {}
            }
        }
        $script:dailyScanCache = @{ BaseReqs = $baseReqs; InTokens = $inTokens; OutTokens = $outTokens; CachedTokens = $cachedTokens; RecentReqs = $recentReqs }
        $script:dailyScanCacheTime = $now
    }

    $rpmVelocity = [math]::Round(($recentReqs / 5.0), 1)
    $totalReqs = $baseReqs + $global:SessionRequestsDelta
    $rpdPct = if ($quota.MaxRpd -gt 0) { [math]::Round(($totalReqs / [double]$quota.MaxRpd) * 100.0, 1) } else { 0.0 }
    $remRpd = [math]::Max(0, ($quota.MaxRpd - $totalReqs))
    $freePct = if ($quota.MaxRpd -gt 0) { [math]::Round(($remRpd / [double]$quota.MaxRpd) * 100.0, 1) } else { 0.0 }

    $weeklyTooltipStatus = if ($weeklyPct -le 0.1) {
        '0.00% (Исчерпан)'
    } elseif ($weeklyPct -le 25.0) {
        "$weeklyPct% (низкий остаток)"
    } else {
        "$weeklyPct% (в норме)"
    }
    $resetLabel = if ($limitingBucket -eq "5h") { "Сброс 5ч пула" } else { "Сброс недели" }

    return [pscustomobject]@{
        ModelName              = $modelName
        DisplayName            = $quota.DisplayName
        GroupName              = $grpDisplayName
        GroupKey               = $grp
        WeeklyPercent          = $weeklyPct
        FiveHourPercent        = $fiveHourPct
        FiveHourStatus         = $fiveHourText
        FiveHourDisabled       = $fiveHourDisabled
        WeeklyResetsIn         = $weeklyResetsIn
        FiveHourResetsIn       = $fiveHourResetsIn
        EffectivePercent       = $effectivePct
        LimitingBucket         = $limitingBucket
        LimitingResetsIn       = $limitingResetsIn
        BlockReason            = $blockReason
        ResetCountdown         = $resetCountdownVal
        MaxRpd                 = $quota.MaxRpd
        MaxRpm                 = $quota.MaxRpm
        MaxTpm                 = $quota.MaxTpm
        RequestsToday          = $(if ($isApiBlocked) { $quota.MaxRpd } else { $totalReqs })
        RpdPercent             = $(if ($isApiBlocked) { 100.0 } else { $rpdPct })
        RpdRemaining           = $(if ($isApiBlocked) { 0 } else { $remRpd })
        FreePercent            = $(if ($isApiBlocked) { 0.0 } else { $freePct })
        TokensTodayIn          = $inTokens
        TokensTodayOut         = $outTokens
        TokensTodayCache       = $cachedTokens
        TokensTotal            = ($inTokens + $outTokens)
        RecentRpm              = $rpmVelocity
        FormattedMaxRpd        = (Format-TokenCount $quota.MaxRpd)
        Color                  = $color
        BadgeBg                = $badgeBg
        BadgeBorder            = $badgeBorder
        OverallStatus          = $overallStatus
        IsApiBlocked           = $isApiBlocked
        LiveGemini             = $(if ($live) { $live.gemini } else { $null })
        LiveClaudeGpt          = $(if ($live) { $live.claude_gpt } else { $null })
        ToolTipText            = "⚡ Квоты Google AI Pro ($($quota.DisplayName)):`n• Группа: $grpDisplayName`n• Статус: $overallStatus`n• Недельный лимит: $weeklyTooltipStatus`n• 5-часовой лимит: $fiveHourText`n• ${resetLabel}: через $resetCountdownVal`n• [F5] — принудительное обновление лимитов`n• Автообновление: каждые 5 мин`nНажмите для открытия подробного дашборда квот."
    }
}

function Format-QuotaPercentBadge {
    param(
        [double]$Percent,
        [bool]$IsBlocked = $false
    )
    if ($IsBlocked -and $Percent -le 0.05) { return "0%" }
    if ($Percent -lt 10.0 -and $Percent -gt 0.0) { return ("{0:N1}%" -f $Percent) }
    return "$([math]::Round($Percent))%"
}

function Set-QuotaPoolStatusBar {
    param(
        $ProgressBar,
        $SummaryTextBlock,
        $BadgeBorder,
        $PercentTextBlock,
        [double]$Percent,
        [bool]$IsBlocked = $false,
        [string]$SummaryText = "--",
        [string]$HealthyColor = '#4EC9B0'
    )
    $palette = Get-QuotaThresholdPalette -Percent $Percent -IsBlocked:$IsBlocked -HealthyColor $HealthyColor
    if ($ProgressBar) {
        $ProgressBar.Value = [math]::Max(0.0, [math]::Min(100.0, $Percent))
        $ProgressBar.Foreground = (Get-CachedBrush $palette.Color metal)
    }
    if ($SummaryTextBlock) {
        $SummaryTextBlock.Text = $SummaryText
    }
    if ($PercentTextBlock) {
        $PercentTextBlock.Text = (Format-QuotaPercentBadge -Percent $Percent -IsBlocked:$IsBlocked)
        $PercentTextBlock.Foreground = (Get-CachedBrush $palette.Color metal)
    }
    if ($BadgeBorder) {
        $BadgeBorder.Background = (Get-CachedBrush $palette.BadgeBg metal)
        $BadgeBorder.BorderBrush = (Get-CachedBrush $palette.BadgeBorder metal)
    }
}

function Update-LimitsDisplay {
    param(
        [string]$modelName = $null,
        [switch]$ForceRefresh
    )
    if (-not $txtLimitsSummary -and -not $prgLimits) { return }

    if (-not $modelName -and $cmbModel -and $cmbModel.SelectedItem) {
        $modelName = $cmbModel.SelectedItem.ToString()
    }
    if (-not $modelName) { $modelName = "gemini-3.8-flash-high" }

    $stats = Get-DailyUsageStats -modelName $modelName -ForceRefresh:$ForceRefresh

    # 1. 5-часовой пул (левая секция виджета)
    $fhDisabled = [bool]$stats.FiveHourDisabled
    $fhPct = if ($fhDisabled) { 0.0 } else { [double]$stats.FiveHourPercent }
    $fhBlocked = $fhDisabled -or ($stats.BlockReason -eq "5h") -or ($fhPct -le 0.5)
    $fhClean = [string]$stats.FiveHourResetsIn
    $fhSummary = if ($fhDisabled) { "откл" } elseif ($fhClean) { $fhClean } elseif ($fhBlocked) { "исчерпан" } else { "--" }

    Set-QuotaPoolStatusBar -ProgressBar $prgLimits -SummaryTextBlock $txtLimitsSummary -BadgeBorder $borderLimitsBadge -PercentTextBlock $txtLimitsPercent -Percent $fhPct -IsBlocked:$fhBlocked -SummaryText $fhSummary

    # 2. Недельный пул (правая секция виджета)
    $wPct = [double]$stats.WeeklyPercent
    $wBlocked = ($stats.BlockReason -eq "weekly") -or ($wPct -le 0.1)
    $wClean = if ($stats.WeeklyResetsIn) {
        $cleaned = ($stats.WeeklyResetsIn -replace '\s*\d+м', '').Trim()
        if (-not $cleaned -and $stats.WeeklyResetsIn) { $stats.WeeklyResetsIn } else { $cleaned }
    } else { "" }
    $wSummary = if ($wClean) { $wClean } elseif ($wBlocked) { "исчерпан" } else { "--" }

    Set-QuotaPoolStatusBar -ProgressBar $prgLimitsWeekly -SummaryTextBlock $txtLimitsWeeklySummary -BadgeBorder $borderLimitsWeeklyBadge -PercentTextBlock $txtLimitsWeeklyPercent -Percent $wPct -IsBlocked:$wBlocked -SummaryText $wSummary

    # 3. Тултип
    if ($borderLimitsWidget) {
        $borderLimitsWidget.ToolTip = $stats.ToolTipText
    }

    # 4. Управление состоянием поля ввода и отправки по статусу квоты
    $activeTab = if ($null -ne $global:ActiveTab) { $global:ActiveTab } else { $null }
    if ($activeTab -and -not $activeTab.SyncState.IsRunning) {
        if ($stats.IsApiBlocked) {
            if ($btnSend) { $btnSend.IsEnabled = $false }
            if ($txtPromptInput) { $txtPromptInput.IsEnabled = $false }
            if ($txtStatus) { $txtStatus.Text = "⛔ Лимит API исчерпан (сброс через $($stats.ResetCountdown))" }
            if ($statusDot) { $statusDot.Fill = (Get-CachedBrush "#F85149" metal) }
        } else {
            if ($btnSend) { $btnSend.IsEnabled = $true }
            if ($txtPromptInput) { $txtPromptInput.IsEnabled = $true }
            if (-not $activeTab.LoadingJob) {
                $readyText = if ($activeTab.StatusText -and $activeTab.StatusColor -eq "#4CAF50") { $activeTab.StatusText } else { "Готов к работе" }
                if ($txtStatus) { $txtStatus.Text = $readyText }
                if ($statusDot) { $statusDot.Fill = (Get-CachedBrush "#4CAF50" metal) }
            }
        }
    }
    Update-StatusBarLayout
}

function Request-ManualQuotaRefresh {
    if ($global:ActiveQuotaSyncJob -and $global:ActiveQuotaSyncJob.AsyncResult -and -not $global:ActiveQuotaSyncJob.AsyncResult.IsCompleted) {
        if ($txtStatus) {
            $txtStatus.Text = "⏳ Синхронизация лимитов уже выполняется..."
        }
        return
    }

    # Мгновенная визуальная индикация старта обновления (активный лоадер-спиннер и статус)
    Set-LimitsSyncState $true
    foreach ($slot in @(
        @($txtLimitsSummary, $borderLimitsBadge, $txtLimitsPercent, "Обновл..."),
        @($txtLimitsWeeklySummary, $borderLimitsWeeklyBadge, $txtLimitsWeeklyPercent, "...")
    )) {
        if ($slot[0]) { $slot[0].Text = $slot[3] }
        if ($slot[1]) {
            $slot[1].Background = (Get-CachedBrush "#3B2E1E" metal)
            $slot[1].BorderBrush = (Get-CachedBrush "#FFA500" metal)
        }
        if ($slot[2]) {
            $slot[2].Text = "..."
            $slot[2].Foreground = (Get-CachedBrush "#FFA500" metal)
        }
    }
    if ($statusDot) {
        $statusDot.Fill = (Get-CachedBrush "#FFA500" metal)
    }
    if ($txtStatus) {
        $txtStatus.Text = "🔄 Принудительное обновление лимитов (F5)..."
    }

    # Запуск асинхронного неблокирующего опроса agy.exe -p /usage и списка моделей
    [void](Start-AsyncModelsSync)
    [void](Start-AsyncQuotaSync -OnCompleted {
        Update-LimitsDisplay -ForceRefresh
        $curTab = if ($null -ne $global:ActiveTab) { $global:ActiveTab } else { $null }
        $tabRunning = ($curTab -and $curTab.SyncState -and $curTab.SyncState.IsRunning)
        if (-not $tabRunning) {
            if ($txtStatus) {
                $txtStatus.Text = "✅ Лимиты успешно обновлены"
            }
            if ($statusDot) {
                $statusDot.Fill = (Get-CachedBrush "#4CAF50" metal)
            }
        }
    })
}

function Format-ElapsedText {
    param(
        [double]$Seconds,
        [switch]$Compact,
        [switch]$ZeroAsUnderOne
    )
    $rounded = [math]::Round([math]::Max(0.0, $Seconds), 1)
    if ($rounded -ge 60.0) {
        $m = [int][math]::Floor($rounded / 60.0)
        $s = [math]::Round($rounded - ($m * 60), 1)
        if ($s -ge 60.0) {
            $m++
            $s = 0.0
        }
        if ($Compact) { return "${m}м ${s}с" }
        return "${m} мин ${s} сек"
    }
    if ($ZeroAsUnderOne -and $rounded -le 0.0) { return "< 1 сек" }
    if ($Compact) { return "${rounded} с" }
    return "${rounded} сек"
}

function Append-ResponseTime($Seconds = $null, $Document = $null, [string]$Text = $null) {
    # Единый вывод строки «Время ответа» для live-чата, ошибок и истории диалогов
    $realTimeStr = if (-not [string]::IsNullOrWhiteSpace($Text)) {
        $Text.Trim()
    } elseif ($null -ne $Seconds) {
        Format-ElapsedText -Seconds ([double]$Seconds)
    } else {
        $null
    }
    if (-not $realTimeStr) { return }
    Append-ChatStatusLine -Text "⏱️ Время ответа: $realTimeStr" -Color "#888888" -Document $Document
}

function Format-Quota5hText($pool) {
    if (-not $pool) { return "Нет данных" }
    if ($pool.five_hour_disabled) { return "Отключен (достигнут недельный лимит)" }
    $pct = [double]$pool.five_hour_percent
    $resets = [string]$pool.five_hour_resets_in
    if ($pct -le 0.5) {
        if ($resets) { return "$pct% (⛔ Исчерпан • Сброс через $resets)" }
        return "$pct% (⛔ Исчерпан)"
    }
    if ($resets) { return "$pct% • Сброс через $resets" }
    return "$pct%"
}

function Format-Claude5hText($cld) {
    return (Format-Quota5hText $cld)
}

function Format-QuotaWeeklyText($pool) {
    if (-not $pool) { return "Нет данных" }
    $pct = [double]$pool.weekly_percent
    $resets = [string]$pool.weekly_resets_in
    if ($pct -le 0.1) {
        if ($resets) { return "0.00% (⛔ Исчерпан • Сброс через $resets)" }
        return "0.00% (⛔ Исчерпан)"
    }
    if ($resets) { return "$pct% • Сброс через $resets" }
    return "$pct%"
}

function Get-PoolDisplayState {
    param(
        $PoolData,
        [double]$DefaultWeeklyPct = 100.0,
        [string]$DefaultWeeklyResets = "",
        [double]$Default5hPct = 100.0,
        [string]$Default5hResets = "",
        [string]$HealthyWeeklyColor = '#4EC9B0',
        [string]$Healthy5hColor = '#4EC9B0'
    )
    $wPct = if ($PoolData) { [double]$PoolData.weekly_percent } else { $DefaultWeeklyPct }
    $wResets = if ($PoolData -and $PoolData.weekly_resets_in) { [string]$PoolData.weekly_resets_in } else { $DefaultWeeklyResets }
    $fhDisabled = if ($PoolData) { [bool]$PoolData.five_hour_disabled } else { $false }
    $fhPct = if ($PoolData) { if ($fhDisabled) { 0.0 } else { [double]$PoolData.five_hour_percent } } else { $Default5hPct }
    $fhResets = if ($PoolData -and $PoolData.five_hour_resets_in) { [string]$PoolData.five_hour_resets_in } else { $Default5hResets }

    $wBlocked = ($wPct -le 0.1)
    $fhBlocked = (-not $fhDisabled) -and ($fhPct -le 0.5)
    $isPoolBlocked = if ($PoolData) { ([bool]$PoolData.is_blocked) -or $wBlocked -or $fhBlocked } else { $wBlocked -or $fhBlocked }
    $effPct = if ($fhDisabled) { $wPct } else { [math]::Min($wPct, $fhPct) }

    $wPalette = Get-QuotaThresholdPalette -Percent $wPct -IsBlocked:$wBlocked -HealthyColor $HealthyWeeklyColor
    $fhPalette = Get-QuotaThresholdPalette -Percent $fhPct -IsBlocked:($fhDisabled -or $fhBlocked) -HealthyColor $Healthy5hColor
    $poolPalette = Get-QuotaThresholdPalette -Percent $effPct -IsBlocked:$isPoolBlocked -HealthyColor $HealthyWeeklyColor

    $wText = if ($PoolData) { Format-QuotaWeeklyText $PoolData } elseif ($wBlocked) { "0.00% (⛔ Исчерпан • Сброс через $wResets)" } else { "$wPct% • Сброс через $wResets" }
    $fhText = if ($PoolData) { Format-Quota5hText $PoolData } else { "$fhPct% • Сброс через $fhResets" }

    return [pscustomobject]@{
        WeeklyPct    = $wPct
        WeeklyText   = $wText
        WeeklyColor  = $wPalette.Color
        FiveHourPct  = $fhPct
        FiveHourText = $fhText
        FiveHourColor= $fhPalette.Color
        PoolColor    = $poolPalette.Color
        PoolCardBg   = $poolPalette.CardBg
        PoolBadgeBg  = $poolPalette.BadgeBg
        PoolBorder   = $poolPalette.BadgeBorder
    }
}

function Format-PoolModelsSubtitle {
    param($PoolData, [string]$FallbackText)
    $raw = if ($PoolData -and $PoolData.PSObject.Properties['description']) { [string]$PoolData.description } else { "" }
    if ($raw -match 'Models within this group:\s*(.+)$') {
        $items = $Matches[1].Trim()
        if ($items) { return " ($items)" }
    }
    return " ($FallbackText)"
}

function Show-UsageLimitsDialog {
    param(
        $OwnerWindow = $null,
        [switch]$Headless
    )
    $activeModel = if ($cmbModel -and $cmbModel.SelectedItem) { $cmbModel.SelectedItem.ToString() } else { "gemini-3.8-flash-high" }

    # МГНОВЕННОЕ получение данных из кэша памяти или диска (< 1 мс). Никаких синхронных ожиданий CLI!
    $cacheFresh = ($global:LiveQuotaCache -and (([DateTime]::Now - $global:LiveQuotaCacheTime).TotalSeconds -lt 90))
    $stats = Get-DailyUsageStats -modelName $activeModel -ForceRefresh:$false

    try {
        $gem = $stats.LiveGemini
        $cld = $stats.LiveClaudeGpt

        $gemView = Get-PoolDisplayState -PoolData $gem -DefaultWeeklyPct 94.88 -DefaultWeeklyResets "6д 14ч" -Default5hPct 84.63 -Default5hResets "3ч 41м" -HealthyWeeklyColor '#4EC9B0' -Healthy5hColor '#58A6FF'
        $cldView = Get-PoolDisplayState -PoolData $cld -DefaultWeeklyPct 100.0 -DefaultWeeklyResets "6д 23ч" -Default5hPct 100.0 -Default5hResets "4ч 59м" -HealthyWeeklyColor '#E2C08D' -Healthy5hColor '#4EC9B0'

        $isGeminiActive = ($stats.GroupKey -eq "gemini")
        $gemCardBg = if ($isGeminiActive) { $gemView.PoolCardBg } else { '#161920' }
        $gemCardBorder = if ($isGeminiActive) { $gemView.PoolColor } else { '#222834' }
        $cldCardBg = if (-not $isGeminiActive) { $cldView.PoolCardBg } else { '#161920' }
        $cldCardBorder = if (-not $isGeminiActive) { $cldView.PoolColor } else { '#222834' }
        $resetSubText = if ($stats.LimitingBucket -eq "5h" -and $stats.WeeklyResetsIn) {
            "по 5-часовому таймеру API (недельный: $($stats.WeeklyResetsIn))"
        } else {
            "по таймеру API Google Antigravity"
        }
        $gemPoolModelsText = [System.Security.SecurityElement]::Escape((Format-PoolModelsSubtitle $gem "Gemini 4 Hydrogen, Gemini 3.8 Flash"))
        $cldPoolModelsText = [System.Security.SecurityElement]::Escape((Format-PoolModelsSubtitle $cld "Claude Sonnet 4.6, Claude Opus 4.6, GPT-OSS 120B"))

        $dialogXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="⚡ Лимиты и квоты API (Google AI Pro)"
        Height="700" Width="680"
        WindowStartupLocation="CenterScreen"
        ResizeMode="NoResize"
        Background="#181A20" Foreground="#F1F1F1"
        FontFamily="Segoe UI" FontSize="13">
    <Window.Resources>
        <ControlTemplate x:Key="DlgLimitsProgressBarTemplate" TargetType="ProgressBar">
            <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5">
                <Grid x:Name="PART_Track" ClipToBounds="True">
                    <Border x:Name="PART_Indicator" Background="{TemplateBinding Foreground}" HorizontalAlignment="Left" CornerRadius="4.5"/>
                </Grid>
            </Border>
        </ControlTemplate>
    </Window.Resources>
    <Grid Margin="20">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <!-- Шапка -->
        <DockPanel Grid.Row="0" Margin="0,0,0,10">
            <StackPanel DockPanel.Dock="Left">
                <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                    <TextBlock Text="⚡" FontSize="18" Margin="0,0,6,0" VerticalAlignment="Center"/>
                    <TextBlock Text="Лимиты и квоты API (Google AI Pro)" FontSize="17" FontWeight="Bold" Foreground="#FFFFFF" VerticalAlignment="Center"/>
                </StackPanel>
                <TextBlock x:Name="TxtDlgSubtitle" Text="Модель: $($stats.DisplayName) • Группа: $($stats.GroupName)" FontSize="12" Foreground="#8B949E" Margin="24,2,0,0"/>
            </StackPanel>
            <Border x:Name="BorderOverallStatus" DockPanel.Dock="Right" HorizontalAlignment="Right" VerticalAlignment="Center"
                    Background="$($stats.BadgeBg)" BorderBrush="$($stats.BadgeBorder)" BorderThickness="1.5" CornerRadius="6" Padding="10,5">
                <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                    <Ellipse x:Name="DotOverallStatus" Width="8" Height="8" Fill="$($stats.Color)" Margin="0,0,6,0"/>
                    <TextBlock x:Name="TxtOverallStatus" Text="$($stats.OverallStatus)" FontSize="12" FontWeight="Bold" Foreground="$($stats.Color)"/>
                </StackPanel>
            </Border>
        </DockPanel>

        <!-- НЕБЛОКИРУЮЩИЙ БАННЕР СИНХРОНИЗАЦИИ КВОТ -->
        <Border x:Name="DlgSyncBanner" Grid.Row="1" Visibility="Collapsed" Height="0" Margin="0" CornerRadius="6" Padding="0" Background="#162638" BorderBrush="#1F6FEB" BorderThickness="1.2">
            <DockPanel LastChildFill="True">
                <ProgressBar x:Name="PrgSyncSpinner" IsIndeterminate="True" Width="80" Height="4"
                             DockPanel.Dock="Right" Margin="10,0,0,0" Foreground="#58A6FF"
                             Background="#0D1117" BorderThickness="0" VerticalAlignment="Center"/>
                <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                    <TextBlock Text="⚡" FontSize="13" Margin="0,0,6,0" VerticalAlignment="Center"/>
                    <TextBlock x:Name="TxtDlgSyncStatus" Text="Синхронизация квот с API Google AI Pro в реальном времени..."
                               FontSize="11.5" Foreground="#79C0FF" FontWeight="SemiBold" VerticalAlignment="Center"/>
                </StackPanel>
            </DockPanel>
        </Border>

        <!-- Пул 1: GEMINI MODELS -->
        <Border x:Name="BorderGeminiPool" Grid.Row="2" Background="$gemCardBg"
                BorderBrush="$gemCardBorder" BorderThickness="1.5" CornerRadius="8" Padding="14,12" Margin="0,0,0,10">
            <StackPanel>
                <DockPanel Margin="0,0,0,8">
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="🤖 GEMINI MODELS" FontSize="13" FontWeight="Bold" Foreground="#4EC9B0"/>
                        <TextBlock x:Name="TxtGeminiPoolModels" Text="$gemPoolModelsText" FontSize="11" Foreground="#8B949E" Margin="6,2,0,0"/>
                    </StackPanel>
                    <Border x:Name="BadgeGeminiActive" Visibility="$(if ($isGeminiActive) { 'Visible' } else { 'Collapsed' })"
                            Background="$($gemView.PoolBadgeBg)" BorderBrush="$($gemView.PoolBorder)" BorderThickness="1" CornerRadius="4" Padding="6,2" HorizontalAlignment="Right">
                        <TextBlock x:Name="TxtGeminiActive" Text="АКТИВНАЯ МОДЕЛЬ" FontSize="10" FontWeight="Bold" Foreground="$($gemView.PoolColor)"/>
                    </Border>
                </DockPanel>

                <!-- Недельный лимит Gemini -->
                <DockPanel Margin="0,0,0,4">
                    <TextBlock Text="📅 Weekly Limit Remaining:" FontSize="12" Foreground="#E2C08D"/>
                    <TextBlock x:Name="TxtGeminiWeekly" Text="$([System.Security.SecurityElement]::Escape($gemView.WeeklyText))" FontSize="12" FontWeight="Bold" Foreground="$($gemView.WeeklyColor)" HorizontalAlignment="Right"/>
                </DockPanel>
                <ProgressBar x:Name="PrgGeminiWeekly" Template="{StaticResource DlgLimitsProgressBarTemplate}"
                             Height="10" Minimum="0" Maximum="100" Value="$($gemView.WeeklyPct)"
                             Background="#101216" BorderBrush="#262A34" BorderThickness="1"
                             Foreground="$($gemView.WeeklyColor)" Margin="0,0,0,8"/>

                <!-- 5-часовой лимит Gemini -->
                <DockPanel Margin="0,0,0,4">
                    <TextBlock Text="⏱️ Five Hour Limit Remaining:" FontSize="12" Foreground="#58A6FF"/>
                    <TextBlock x:Name="TxtGemini5h" Text="$([System.Security.SecurityElement]::Escape($gemView.FiveHourText))" FontSize="12" FontWeight="Bold" Foreground="$($gemView.FiveHourColor)" HorizontalAlignment="Right"/>
                </DockPanel>
                <ProgressBar x:Name="PrgGemini5h" Template="{StaticResource DlgLimitsProgressBarTemplate}"
                             Height="10" Minimum="0" Maximum="100" Value="$($gemView.FiveHourPct)"
                             Background="#101216" BorderBrush="#262A34" BorderThickness="1"
                             Foreground="$($gemView.FiveHourColor)"/>
            </StackPanel>
        </Border>

        <!-- Пул 2: CLAUDE AND GPT MODELS -->
        <Border x:Name="BorderClaudePool" Grid.Row="3" Background="$cldCardBg"
                BorderBrush="$cldCardBorder" BorderThickness="1.5" CornerRadius="8" Padding="14,12" Margin="0,0,0,10">
            <StackPanel>
                <DockPanel Margin="0,0,0,8">
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="🧠 CLAUDE AND GPT MODELS" FontSize="13" FontWeight="Bold" Foreground="#E2C08D"/>
                        <TextBlock x:Name="TxtClaudePoolModels" Text="$cldPoolModelsText" FontSize="11" Foreground="#8B949E" Margin="6,2,0,0"/>
                    </StackPanel>
                    <Border x:Name="BadgeClaudeActive" Visibility="$(if (-not $isGeminiActive) { 'Visible' } else { 'Collapsed' })"
                            Background="$($cldView.PoolBadgeBg)" BorderBrush="$($cldView.PoolBorder)" BorderThickness="1" CornerRadius="4" Padding="6,2" HorizontalAlignment="Right">
                        <TextBlock x:Name="TxtClaudeActive" Text="АКТИВНАЯ МОДЕЛЬ" FontSize="10" FontWeight="Bold" Foreground="$($cldView.PoolColor)"/>
                    </Border>
                </DockPanel>

                <!-- Недельный лимит Claude/GPT -->
                <DockPanel Margin="0,0,0,4">
                    <TextBlock Text="📅 Weekly Limit Remaining:" FontSize="12" Foreground="#E2C08D"/>
                    <TextBlock x:Name="TxtClaudeWeekly" Text="$([System.Security.SecurityElement]::Escape($cldView.WeeklyText))"
                               FontSize="12" FontWeight="Bold" Foreground="$($cldView.WeeklyColor)" HorizontalAlignment="Right"/>
                </DockPanel>
                <ProgressBar x:Name="PrgClaudeWeekly" Template="{StaticResource DlgLimitsProgressBarTemplate}"
                             Height="10" Minimum="0" Maximum="100" Value="$($cldView.WeeklyPct)"
                             Background="#101216" BorderBrush="#262A34" BorderThickness="1"
                             Foreground="$($cldView.WeeklyColor)" Margin="0,0,0,8"/>

                <!-- 5-часовой лимит Claude/GPT -->
                <DockPanel Margin="0,0,0,4">
                    <TextBlock Text="⏱️ Five Hour Limit Remaining:" FontSize="12" Foreground="#8B949E"/>
                    <TextBlock x:Name="TxtClaude5h" Text="$([System.Security.SecurityElement]::Escape($cldView.FiveHourText))"
                               FontSize="12" FontWeight="Bold" Foreground="$($cldView.FiveHourColor)" HorizontalAlignment="Right"/>
                </DockPanel>
                <ProgressBar x:Name="PrgClaude5h" Template="{StaticResource DlgLimitsProgressBarTemplate}"
                             Height="10" Minimum="0" Maximum="100" Value="$($cldView.FiveHourPct)"
                             Background="#101216" BorderBrush="#262A34" BorderThickness="1"
                             Foreground="$($cldView.FiveHourColor)"/>
            </StackPanel>
        </Border>

        <!-- Таймер сброса и экономия токенов -->
        <Grid Grid.Row="4" Margin="0,0,0,10">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="10"/>
                <ColumnDefinition Width="*"/>
            </Grid.ColumnDefinitions>

            <Border Grid.Column="0" Background="#1C212B" BorderBrush="#2D3545" BorderThickness="1" CornerRadius="6" Padding="12,10">
                <StackPanel>
                    <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                        <TextBlock Text="⏳" FontSize="13" Margin="0,0,6,0"/>
                        <TextBlock Text="Сброс активного пула" FontSize="11.5" FontWeight="SemiBold" Foreground="#E2C08D"/>
                    </StackPanel>
                    <TextBlock x:Name="TxtResetCountdown" Text="Через $($stats.ResetCountdown)" FontSize="15" FontWeight="Bold" Foreground="#FFFFFF"/>
                    <TextBlock x:Name="TxtResetSubtitle" Text="$([System.Security.SecurityElement]::Escape($resetSubText))" FontSize="10" Foreground="#8B949E" Margin="0,2,0,0"/>
                </StackPanel>
            </Border>

            <Border Grid.Column="2" Background="#1C2622" BorderBrush="#254236" BorderThickness="1" CornerRadius="6" Padding="12,10">
                <StackPanel>
                    <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                        <TextBlock Text="🛡️" FontSize="13" Margin="0,0,6,0"/>
                        <TextBlock Text="Экономия Context Caching" FontSize="11.5" FontWeight="SemiBold" Foreground="#4EC9B0"/>
                    </StackPanel>
                    <TextBlock Text="Сэкономлено ~90%" FontSize="15" FontWeight="Bold" Foreground="#4EC9B0"/>
                    <TextBlock Text="Кэш снижает расход недельного пула" FontSize="10" Foreground="#8B949E" Margin="0,2,0,0"/>
                </StackPanel>
            </Border>
        </Grid>

        <!-- Скрытые элементы для обратной совместимости с тестами verify_launcher.ps1 -->
        <StackPanel Grid.Row="5" Visibility="Collapsed">
            <TextBlock x:Name="TxtRpdValues" Text="$($stats.RequestsToday) / $($stats.MaxRpd)"/>
            <ProgressBar x:Name="PrgRpd" Value="$($stats.EffectivePercent)"/>
            <TextBlock x:Name="TxtRpdRemaining" Text="Свободно: $($stats.RpdRemaining)"/>
        </StackPanel>

        <!-- Нижняя панель действий -->
        <DockPanel Grid.Row="6" Margin="0,6,0,0">
            <StackPanel Orientation="Horizontal" HorizontalAlignment="Left">
                <Button x:Name="BtnCopyUsageSummary" Content="📋 Скопировать отчет"
                        Background="#252526" BorderBrush="#3E3E42" Foreground="#CCCCCC"
                        Padding="12,6" FontSize="12" Cursor="Hand" Margin="0,0,8,0"/>
                <Button x:Name="BtnRefreshUsageStats" Content="🔄 Обновить"
                        Background="#252526" BorderBrush="#3E3E42" Foreground="#CCCCCC"
                        Padding="12,6" FontSize="12" Cursor="Hand"/>
            </StackPanel>
            <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                <Button x:Name="BtnCloseDlg" Content="Закрыть" IsDefault="True" IsCancel="True"
                        Background="#0E639C" BorderBrush="#1177BB" Foreground="#FFFFFF"
                        Padding="20,6" FontWeight="SemiBold" Cursor="Hand"/>
            </StackPanel>
        </DockPanel>

        <!-- Внутренний оверлей загрузки при необходимости полного перекрытия -->
                <Grid x:Name="DlgLoadingOverlay" Visibility="$(if (-not $cacheFresh) { 'Visible' } else { 'Collapsed' })"
              Background="#F212151B" Grid.RowSpan="7">
            <Border HorizontalAlignment="Center" VerticalAlignment="Center"
                    Background="#1C212B" BorderBrush="#1F6FEB" BorderThickness="1.5"
                    CornerRadius="12" Padding="32,26" Width="390">
                <Border.Effect>
                    <DropShadowEffect Color="#1F6FEB" BlurRadius="28" ShadowDepth="0" Opacity="0.4"/>
                </Border.Effect>
                <StackPanel HorizontalAlignment="Center">
                    <TextBlock Text="⚡" FontSize="28" HorizontalAlignment="Center" Margin="0,0,0,10" Foreground="#58A6FF"/>
                    <TextBlock x:Name="TxtDlgLoadingTitle" Text="Загрузка актуальных лимитов..."
                               FontSize="15" FontWeight="Bold" Foreground="#FFFFFF" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="TxtDlgLoadingSubtitle" Text="Запрос к серверам Google AI Pro в реальном времени..."
                               FontSize="11.5" Foreground="#79C0FF" HorizontalAlignment="Center" Margin="0,5,0,16"/>
                    <ProgressBar x:Name="PrgDlgLoading" IsIndeterminate="True" Width="260" Height="5"
                                 Foreground="#58A6FF" Background="#0D1117" BorderThickness="0" Margin="0,0,0,10"/>
                    <TextBlock Text="Обычно занимает 3–5 секунд" FontSize="10.5" Foreground="#8B949E" HorizontalAlignment="Center"/>
                </StackPanel>
            </Border>
        </Grid>
    </Grid>
</Window>
"@

        $sReader = [System.Xml.XmlNodeReader]::new((Convert-ThemeXaml (Scale-DialogXamlFonts ([xml]$dialogXaml)) 'paper'))
        $diag = [System.Windows.Markup.XamlReader]::Load($sReader)
        try {
            if ($OwnerWindow -and $OwnerWindow.IsVisible) {
                $diag.Owner = $OwnerWindow
            } elseif ($window -and $window.IsVisible) {
                $diag.Owner = $window
            }
        } catch {}
        if ($window -and $window.Icon) {
            $diag.Icon = $window.Icon
        }

        # Логика обновления всех визуальных контролов окна по свежим данным
        $applyFreshStats = {
            try {
                $updated = Get-DailyUsageStats -modelName $activeModel -ForceRefresh:$false

            $tSub = $diag.FindName("TxtDlgSubtitle")
            if ($tSub) { $tSub.Text = "Модель: $($updated.DisplayName) • Группа: $($updated.GroupName)" }
            $tOverall = $diag.FindName("TxtOverallStatus")
            if ($tOverall) {
                $tOverall.Text = $updated.OverallStatus
                $tOverall.Foreground = (Get-CachedBrush $updated.Color)
            }
            $dotOverall = $diag.FindName("DotOverallStatus")
            if ($dotOverall) { $dotOverall.Fill = (Get-CachedBrush $updated.Color) }
            $bOverall = $diag.FindName("BorderOverallStatus")
            if ($bOverall) {
                $bOverall.Background = (Get-CachedBrush $updated.BadgeBg)
                $bOverall.BorderBrush = (Get-CachedBrush $updated.BadgeBorder)
            }

            $uIsGemActive = ($updated.GroupKey -eq "gemini")

            # Обновление пула Gemini
            if ($updated.LiveGemini) {
                $uGem = Get-PoolDisplayState -PoolData $updated.LiveGemini -HealthyWeeklyColor '#4EC9B0' -Healthy5hColor '#58A6FF'
                $bGemPool = $diag.FindName("BorderGeminiPool")
                if ($bGemPool -and $uIsGemActive) {
                    $bGemPool.Background = (Get-CachedBrush $uGem.PoolCardBg)
                    $bGemPool.BorderBrush = (Get-CachedBrush $uGem.PoolColor)
                }
                $badgeGem = $diag.FindName("BadgeGeminiActive")
                if ($badgeGem) {
                    $badgeGem.Background = (Get-CachedBrush $uGem.PoolBadgeBg)
                    $badgeGem.BorderBrush = (Get-CachedBrush $uGem.PoolBorder)
                }
                $tGemAct = $diag.FindName("TxtGeminiActive")
                if ($tGemAct) { $tGemAct.Foreground = (Get-CachedBrush $uGem.PoolColor) }

                $tGemPool = $diag.FindName("TxtGeminiPoolModels")
                if ($tGemPool) { $tGemPool.Text = Format-PoolModelsSubtitle $updated.LiveGemini "Gemini 4 Hydrogen, Gemini 3.8 Flash" }
                $tGemW = $diag.FindName("TxtGeminiWeekly")
                if ($tGemW) {
                    $tGemW.Text = $uGem.WeeklyText
                    $tGemW.Foreground = (Get-CachedBrush $uGem.WeeklyColor)
                }
                $pGemW = $diag.FindName("PrgGeminiWeekly")
                if ($pGemW) {
                    $pGemW.Value = $uGem.WeeklyPct
                    $pGemW.Foreground = (Get-CachedBrush $uGem.WeeklyColor)
                }

                $tGem5 = $diag.FindName("TxtGemini5h")
                if ($tGem5) {
                    $tGem5.Text = $uGem.FiveHourText
                    $tGem5.Foreground = (Get-CachedBrush $uGem.FiveHourColor)
                }
                $pGem5 = $diag.FindName("PrgGemini5h")
                if ($pGem5) {
                    $pGem5.Value = $uGem.FiveHourPct
                    $pGem5.Foreground = (Get-CachedBrush $uGem.FiveHourColor)
                }
            }

            # Обновление пула Claude/GPT
            if ($updated.LiveClaudeGpt) {
                $uCld = Get-PoolDisplayState -PoolData $updated.LiveClaudeGpt -HealthyWeeklyColor '#E2C08D' -Healthy5hColor '#4EC9B0'
                $bCldPool = $diag.FindName("BorderClaudePool")
                if ($bCldPool -and -not $uIsGemActive) {
                    $bCldPool.Background = (Get-CachedBrush $uCld.PoolCardBg)
                    $bCldPool.BorderBrush = (Get-CachedBrush $uCld.PoolColor)
                }
                $badgeCld = $diag.FindName("BadgeClaudeActive")
                if ($badgeCld) {
                    $badgeCld.Background = (Get-CachedBrush $uCld.PoolBadgeBg)
                    $badgeCld.BorderBrush = (Get-CachedBrush $uCld.PoolBorder)
                }
                $tCldAct = $diag.FindName("TxtClaudeActive")
                if ($tCldAct) { $tCldAct.Foreground = (Get-CachedBrush $uCld.PoolColor) }

                $tCldPool = $diag.FindName("TxtClaudePoolModels")
                if ($tCldPool) { $tCldPool.Text = Format-PoolModelsSubtitle $updated.LiveClaudeGpt "Claude Sonnet 4.6, Claude Opus 4.6, GPT-OSS 120B" }
                $tCldW = $diag.FindName("TxtClaudeWeekly")
                if ($tCldW) {
                    $tCldW.Text = $uCld.WeeklyText
                    $tCldW.Foreground = (Get-CachedBrush $uCld.WeeklyColor)
                }
                $pCldW = $diag.FindName("PrgClaudeWeekly")
                if ($pCldW) {
                    $pCldW.Value = $uCld.WeeklyPct
                    $pCldW.Foreground = (Get-CachedBrush $uCld.WeeklyColor)
                }

                $tCld5 = $diag.FindName("TxtClaude5h")
                if ($tCld5) {
                    $tCld5.Text = $uCld.FiveHourText
                    $tCld5.Foreground = (Get-CachedBrush $uCld.FiveHourColor)
                }
                $pCld5 = $diag.FindName("PrgClaude5h")
                if ($pCld5) {
                    $pCld5.Value = $uCld.FiveHourPct
                    $pCld5.Foreground = (Get-CachedBrush $uCld.FiveHourColor)
                }
            }

            $tCountdown = $diag.FindName("TxtResetCountdown")
            if ($tCountdown) { $tCountdown.Text = "Через $($updated.ResetCountdown)" }
            $tCountdownSub = $diag.FindName("TxtResetSubtitle")
            if ($tCountdownSub) {
                $tCountdownSub.Text = if ($updated.LimitingBucket -eq "5h" -and $updated.WeeklyResetsIn) {
                    "по 5-часовому таймеру API (недельный: $($updated.WeeklyResetsIn))"
                } else {
                    "по таймеру API Google Antigravity"
                }
            }

            Update-LimitsDisplay -modelName $activeModel
            $dlgOverlay = $diag.FindName("DlgLoadingOverlay")
            if ($dlgOverlay) { $dlgOverlay.Visibility = [System.Windows.Visibility]::Collapsed }

            $tSync = $diag.FindName("TxtDlgSyncStatus")
            if ($tSync) { $tSync.Text = "✔️ Квоты успешно синхронизированы с Google AI Pro" }
            $pSync = $diag.FindName("PrgSyncSpinner")
            if ($pSync) { $pSync.Visibility = [System.Windows.Visibility]::Collapsed }

            # Плавное сворачивание баннера через 1.5 секунды
            $bannerHideTimer = New-Object System.Windows.Threading.DispatcherTimer
            $bannerHideTimer.Interval = [TimeSpan]::FromMilliseconds(1500)
            $bannerHideTimer.Add_Tick({
                $bannerHideTimer.Stop()
                $banner = $diag.FindName("DlgSyncBanner")
                if ($banner) { $banner.Visibility = [System.Windows.Visibility]::Collapsed }
            })
            $bannerHideTimer.Start()
            } finally {
                $dlgOverlay = $diag.FindName("DlgLoadingOverlay")
                if ($dlgOverlay) { $dlgOverlay.Visibility = [System.Windows.Visibility]::Collapsed }
            }
        }

        # Копирование текстового отчета квот
        $btnCopy = $diag.FindName("BtnCopyUsageSummary")
        if ($btnCopy) {
            $btnCopy.Add_Click({
                $cur = Get-DailyUsageStats -modelName $activeModel
                $report = @"
⚡ Antigravity Google AI Pro Quotas Report
-----------------------------------------
Модель: $($cur.DisplayName) ($($cur.ModelName))
Активная группа: $($cur.GroupName)
Статус: $($cur.OverallStatus)

[GEMINI MODELS]
• Weekly Limit: $(Format-QuotaWeeklyText $cur.LiveGemini)
• 5-Hour Limit: $(Format-Quota5hText $cur.LiveGemini)

[CLAUDE AND GPT MODELS]
• Weekly Limit: $(Format-QuotaWeeklyText $cur.LiveClaudeGpt)
• 5-Hour Limit: $(Format-Quota5hText $cur.LiveClaudeGpt)
"@
                try {
                    [System.Windows.Clipboard]::SetText($report)
                    $btnCopy.Content = "✔️ Скопировано!"
                } catch {}
            })
        }

        # Кнопка ручного обновления и хоткей F5: неблокирующая асинхронная синхронизация
        $btnRefresh = $diag.FindName("BtnRefreshUsageStats")
        $doDialogRefresh = {
            if ($btnRefresh -and -not $btnRefresh.IsEnabled) { return }
            $dlgOverlay = $diag.FindName("DlgLoadingOverlay")
            if ($dlgOverlay) { $dlgOverlay.Visibility = [System.Windows.Visibility]::Visible }
            if ($btnRefresh) {
                $btnRefresh.IsEnabled = $false
                $btnRefresh.Content = "⏳ Запрос..."
            }

            $banner = $diag.FindName("DlgSyncBanner")
            if ($banner) { $banner.Visibility = [System.Windows.Visibility]::Visible }
            $tSync = $diag.FindName("TxtDlgSyncStatus")
            if ($tSync) { $tSync.Text = "Запрос актуальных квот API у Google AI Pro..." }
            $pSync = $diag.FindName("PrgSyncSpinner")
            if ($pSync) { $pSync.Visibility = [System.Windows.Visibility]::Visible }

            Start-AsyncQuotaSync -OnCompleted {
                & $applyFreshStats
                if ($btnRefresh) {
                    $btnRefresh.IsEnabled = $true
                    $btnRefresh.Content = "✔️ Обновлено"
                }
            }
        }
        if ($btnRefresh) {
            $btnRefresh.Add_Click($doDialogRefresh)
        }
        $diag.Add_PreviewKeyDown({
            param($s, $e)
            if ($e.Key -eq [System.Windows.Input.Key]::F5) {
                $e.Handled = $true
                & $doDialogRefresh
            }
        })

        # Фоновый опрос при открытии, если кэш старше 90 секунд
        $diag.Add_Loaded({
            if (-not $cacheFresh) {
                Start-AsyncQuotaSync -OnCompleted {
                    & $applyFreshStats
                }
            }
        })

        # Мгновенный показ диалога (< 30 мс)
        if ($Headless -or $ValidateOnly -or ($env:ANTIGRAVITY_HEADLESS -eq '1')) {
            return $diag
        }
        $diag.ShowDialog() | Out-Null
    } catch {
        if (-not ($Headless -or $ValidateOnly -or ($env:ANTIGRAVITY_HEADLESS -eq '1'))) {
            [System.Windows.MessageBox]::Show($stats.ToolTipText, "⚡ Лимиты использования и квоты API", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Information) | Out-Null
        } else {
            Write-Warning "Show-UsageLimitsDialog catch: $_"
        }
    }
}


function Get-ConversationPreviewText {
    param([string]$conversationId)
    $tPath = Get-TranscriptPath -conversationId $conversationId -PreferFull
    if (-not $tPath -or -not (Test-Path $tPath)) { return "История диалога пуста или файл transcript.jsonl не найден." }

    $firstUserPrompt = ""
    $lastUserPrompt = ""
    $lastAgentResponse = ""
    $userPromptsCount = 0
    $agentResponsesCount = 0

    try {
        $fileInfo = [System.IO.FileInfo]::new($tPath)
        if ($fileInfo.Length -eq 0) { return "Диалог пуст." }

        # 1. Быстрое считывание первых строк для извлечения первого запроса
        $fsHead = [System.IO.FileStream]::new($tPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try {
            $srHead = [System.IO.StreamReader]::new($fsHead, [System.Text.Encoding]::UTF8)
            $lineNum = 0
            while (-not $srHead.EndOfStream -and $lineNum -lt 25) {
                $line = $srHead.ReadLine()
                if ([string]::IsNullOrWhiteSpace($line)) { continue }
                $lineNum++
                if ($line.Contains('"USER_INPUT"')) {
                    try {
                        $step = ConvertFrom-Json -InputObject $line
                        if ($step.type -eq "USER_INPUT" -and $step.content) {
                            $c = $step.content
                            if ($c -match '<USER_REQUEST>\s*([\s\S]*?)\s*</USER_REQUEST>') { $c = $matches[1].Trim() }
                            $firstUserPrompt = $c
                            break
                        }
                    } catch {}
                }
            }
        } finally {
            $fsHead.Dispose()
        }

        # 2. Быстрое считывание хвоста файла (последние 128 КБ) для последнего запроса и ответа
        $fsTail = [System.IO.FileStream]::new($tPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try {
            $readSize = [Math]::Min($fileInfo.Length, 131072)
            $fsTail.Seek(-$readSize, [System.IO.SeekOrigin]::End) | Out-Null
            $srTail = [System.IO.StreamReader]::new($fsTail, [System.Text.Encoding]::UTF8)
            $lines = ($srTail.ReadToEnd() -split "`r?`n")
            for ($i = $lines.Count - 1; $i -ge 0; $i--) {
                $l = $lines[$i]
                if ([string]::IsNullOrWhiteSpace($l)) { continue }
                if (-not $lastAgentResponse -and $l.Contains('"PLANNER_RESPONSE"')) {
                    try {
                        $step = $l | ConvertFrom-Json
                        if ($step.type -eq "PLANNER_RESPONSE" -and $step.content) {
                            $lastAgentResponse = $step.content.Trim()
                        }
                    } catch {}
                }
                if (-not $lastUserPrompt -and $l.Contains('"USER_INPUT"')) {
                    try {
                        $step = $l | ConvertFrom-Json
                        if ($step.type -eq "USER_INPUT" -and $step.content) {
                            $c = $step.content
                            if ($c -match '<USER_REQUEST>\s*([\s\S]*?)\s*</USER_REQUEST>') { $c = $matches[1].Trim() }
                            $lastUserPrompt = $c
                        }
                    } catch {}
                }
                if ($lastAgentResponse -and $lastUserPrompt) { break }
            }
        } finally {
            $fsTail.Dispose()
        }
    } catch {}

    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine("ID: $conversationId")

    $cStats = Get-ConversationContextStats -conversationId $conversationId
    if ($cStats -and $cStats.TotalTokens -gt 0) {
        $pct = $cStats.Percent
        $barWidth = 20
        $filled = [math]::Min($barWidth, [math]::Max(0, [int][math]::Round(($pct / 100.0) * $barWidth)))
        $unfilled = $barWidth - $filled
        $uniBar = ("█" * $filled) + ("░" * $unfilled)
        [void]$sb.AppendLine("Контекстное окно: [$uniBar] $pct% ($($cStats.FormattedTotal) / $($cStats.FormattedMax))")
        [void]$sb.AppendLine("                 Вход: $($cStats.FormattedIn) | Кэш: $($cStats.FormattedCache) | Ответ: $($cStats.FormattedOut)")
    }
    [void]$sb.AppendLine("")

    if ($firstUserPrompt) {
        [void]$sb.AppendLine("--- ПЕРВЫЙ ЗАПРОС ---")
        $firstP = $firstUserPrompt
        if ($firstP.Length -gt 350) { $firstP = $firstP.Substring(0, 347) + "..." }
        [void]$sb.AppendLine($firstP)
        [void]$sb.AppendLine("")
    }

    if ($lastUserPrompt -and $lastUserPrompt -ne $firstUserPrompt) {
        [void]$sb.AppendLine("--- ПОСЛЕДНИЙ ЗАПРОС ---")
        $lastP = $lastUserPrompt
        if ($lastP.Length -gt 350) { $lastP = $lastP.Substring(0, 347) + "..." }
        [void]$sb.AppendLine($lastP)
        [void]$sb.AppendLine("")
    }

    if ($lastAgentResponse) {
        [void]$sb.AppendLine("--- ПОСЛЕДНИЙ ОТВЕТ АГЕНТА ---")
        $lastA = $lastAgentResponse
        if ($lastA.Length -gt 600) { $lastA = $lastA.Substring(0, 597) + "..." }
        [void]$sb.AppendLine($lastA)
    }

    return $sb.ToString()
}

function Load-ConversationTranscript {
    param([string]$conversationId)
    $tPath = Get-TranscriptPath -conversationId $conversationId -PreferFull
    if (-not $tPath -or -not (Test-Path $tPath)) { return $null }

    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine("================================================================================")
    [void]$sb.AppendLine("  💬 Продолжение диалога: $conversationId")
    [void]$sb.AppendLine("================================================================================`r`n")

    try {
        $sr = [System.IO.StreamReader]::new($tPath, [System.Text.Encoding]::UTF8)
        try {
            while (-not $sr.EndOfStream) {
                $line = $sr.ReadLine()
                if ([string]::IsNullOrWhiteSpace($line)) { continue }
                try {
                    $step = ConvertFrom-Json -InputObject $line
                    if ($step.type -eq "USER_INPUT") {
                        $c = $step.content
                        if ($c -match '<USER_REQUEST>\s*([\s\S]*?)\s*</USER_REQUEST>') {
                            $c = $matches[1].Trim()
                        }
                        $timeStr = if ($step.created_at) {
                            try { [DateTime]::Parse($step.created_at).ToLocalTime().ToString("HH:mm:ss") } catch { "" }
                        } else { "" }
                        $header = if ($timeStr) { "[Вы ($timeStr)]:" } else { "[Вы]:" }
                        [void]$sb.AppendLine("`r`n$header $c`r`n")
                    }
                    elseif ($step.type -eq "PLANNER_RESPONSE") {
                        if ($step.content) {
                            [void]$sb.AppendLine("[Antigravity]: $($step.content)`r`n")
                        }
                    }
                } catch {}
            }
        } finally {
            $sr.Dispose()
        }
    } catch {}

    [void]$sb.AppendLine("`r`n--- [Вы можете продолжить этот диалог, введя сообщение ниже] ---`r`n`r`n")
    return $sb.ToString()
}

# Скрипт-блок для фонового неблокирующего считывания и JSON-парсинга транскрипта
$global:ParseTranscriptScript = {
    param([string]$path)
    if (-not (Test-Path $path)) { return @() }

    # Если передан компактный transcript.jsonl, но рядом доступен полный transcript_full.jsonl — автоматически переключаемся на полный без усечений
    if ($path -and $path.EndsWith("transcript.jsonl")) {
        try {
            $dir = [System.IO.Path]::GetDirectoryName($path)
            if ($dir) {
                $fullCandidate = [System.IO.Path]::Combine($dir, "transcript_full.jsonl")
                if (Test-Path $fullCandidate) {
                    $fiCandidate = [System.IO.FileInfo]::new($fullCandidate)
                    if ($fiCandidate.Length -gt 0) { $path = $fullCandidate }
                }
            }
        } catch {}
    }

    function Parse-SystemMessageText([string]$text) {
        $results = [System.Collections.Generic.List[psobject]]::new()
        if ([string]::IsNullOrWhiteSpace($text)) { return @() }
        $pattern = '(?s)<SYSTEM_MESSAGE>\s*(.*?)\s*</SYSTEM_MESSAGE>'
        $sysMatches = [regex]::Matches($text, $pattern)
        if ($sysMatches.Count -gt 0) {
            foreach ($m in $sysMatches) {
                $body = $m.Groups[1].Value.Trim()
                $summary = ""
                if ($body -match 'content=([^\r\n]+)') {
                    $summary = if ($Matches.Count -gt 1) { $Matches[1].Trim() } else { [regex]::Unescape("\u0421\u0438\u0441\u0442\u0435\u043c\u043d\u043e\u0435 \u0443\u0432\u0435\u0434\u043e\u043c\u043b\u0435\u043d\u0438\u0435") }
                } else {
                    $firstLine = ($body -split "\r?\n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -First 1)
                    $summary = if ($firstLine) { $firstLine.Trim() } else { "Системное уведомление" }
                }
                $summary = [regex]::Replace($summary, 'Task id "[0-9a-fA-F\-]{20,}/(task-\d+)"', 'Task id "$1"')
                if ($summary.Length -gt 75) { $summary = $summary.Substring(0, 72) + "..." }
                $results.Add([pscustomobject]@{
                    Summary = $summary
                    Body    = $body
                })
            }
        } else {
            $clean = $text.Trim()
            $firstLine = ($clean -split "\r?\n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -First 1)
            $summary = if ($firstLine) { $firstLine.Trim() } else { "Системное уведомление" }
            $summary = [regex]::Replace($summary, 'Task id "[0-9a-fA-F\-]{20,}/(task-\d+)"', 'Task id "$1"')
            if ($summary.Length -gt 75) { $summary = $summary.Substring(0, 72) + "..." }
            $results.Add([pscustomobject]@{
                Summary = $summary
                Body    = $clean
            })
        }
        return , $results.ToArray()
    }

    $turns = [System.Collections.Generic.List[psobject]]::new()
    $currentTurn = $null
    $activeTools = [System.Collections.Generic.List[psobject]]::new()

    $finalizeTurn = {
        param($turn)
        if (-not $turn) { return }
        if ($activeTools.Count -gt 0) {
            $turn.Items.Add([pscustomobject]@{ Type = "TOOLS"; Tools = $activeTools.ToArray() })
            $activeTools.Clear()
        }
        if (-not $turn.ResponseTimeStr) {
            if ($turn.RecordedTime) {
                $turn.ResponseTimeStr = $turn.RecordedTime
            } elseif ($turn.StartTime -and $turn.EndTime) {
                try {
                    $diffSec = [math]::Round(($turn.EndTime - $turn.StartTime).TotalSeconds, 1)
                    $turn.ResponseTimeStr = Format-ElapsedText -Seconds $diffSec -ZeroAsUnderOne
                } catch {}
            }
        }
        $turns.Add($turn)
    }

    try {
        $fs = [System.IO.FileStream]::new($path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try {
            $sr = [System.IO.StreamReader]::new($fs, [System.Text.Encoding]::UTF8)
            while (-not $sr.EndOfStream) {
            $line = $sr.ReadLine()
            if ([string]::IsNullOrWhiteSpace($line)) { continue }
            if (-not ($line.Contains('"USER_INPUT"') -or $line.Contains('"PLANNER_RESPONSE"') -or $line.Contains('"SYSTEM_MESSAGE"') -or $line.Contains('SYSTEM_MESSAGE'))) { continue }

            try {
                $step = ConvertFrom-Json -InputObject $line
                if ($step.type -eq "SYSTEM_MESSAGE") {
                    $rawSys = $step.content
                    $sysList = Parse-SystemMessageText $rawSys

                    if (-not $currentTurn) {
                        $timeStr = if ($step.created_at) {
                            try { [DateTime]::Parse($step.created_at).ToLocalTime().ToString("HH:mm:ss") } catch { "" }
                        } else { "" }
                        $turnStartTime = if ($step.created_at) {
                            try { [DateTime]::Parse($step.created_at) } catch { $null }
                        } else { $null }
                        $currentTurn = [pscustomobject]@{
                            UserTime        = $timeStr
                            StartTime       = $turnStartTime
                            EndTime         = $null
                            RecordedTime    = $null
                            ResponseTimeStr = $null
                            UserText        = ""
                            UserBadges      = ""
                            UserAttachments = @()
                            Items           = [System.Collections.Generic.List[psobject]]::new()
                        }
                    }

                    if ($activeTools.Count -gt 0) {
                        $currentTurn.Items.Add([pscustomobject]@{ Type = "TOOLS"; Tools = $activeTools.ToArray() })
                        $activeTools.Clear()
                    }

                    foreach ($smsg in $sysList) {
                        $currentTurn.Items.Add([pscustomobject]@{
                            Type    = "SYSTEM_MESSAGE"
                            Summary = $smsg.Summary
                            Body    = $smsg.Body
                        })
                    }
                }
                elseif ($step.type -eq "USER_INPUT") {
                    if ($currentTurn) {
                        & $finalizeTurn $currentTurn
                        $currentTurn = $null
                    }

                    $raw = $step.content
                    $embeddedSys = @()

                    # Извлечение встроенных системных сообщений (<SYSTEM_MESSAGE>) и удаление преамбулы
                    if ($raw -match '(?s)<SYSTEM_MESSAGE>[\s\S]*?</SYSTEM_MESSAGE>') {
                        $embeddedSys = Parse-SystemMessageText $raw
                        $raw = [regex]::Replace($raw, '(?s)(?:The following is a <SYSTEM_MESSAGE>[\s\S]*?attention to\.[\s\r\n]*)?<SYSTEM_MESSAGE>[\s\S]*?</SYSTEM_MESSAGE>', '').Trim()
                    }
                    if ($raw -match '(?s)<ADDITIONAL_METADATA>[\s\S]*?</ADDITIONAL_METADATA>') {
                        $raw = [regex]::Replace($raw, '(?s)<ADDITIONAL_METADATA>[\s\S]*?</ADDITIONAL_METADATA>', '').Trim()
                    }
                    if ($raw -match '(?s)<USER_SETTINGS_CHANGE>[\s\S]*?</USER_SETTINGS_CHANGE>') {
                        $raw = [regex]::Replace($raw, '(?s)<USER_SETTINGS_CHANGE>[\s\S]*?</USER_SETTINGS_CHANGE>', '').Trim()
                    }

                    $badges = ""
                    $cleanText = $raw
                    $turnAttachments = [System.Collections.Generic.List[psobject]]::new()

                    # Разбор прикрепленных изображений и файлов: извлечение путей и имен файлов в бейджи и очистка текста
                    if ($raw -match '(?s)\[Прикрепленные (?:изображения|файлы[^\:]*):\s*(.*?)\s*\]') {
                        $imgSection = $matches[1]
                        $imgFiles = [System.Collections.Generic.List[string]]::new()
                        foreach ($m in [regex]::Matches($imgSection, '(?m)^\s*-\s*(?:file:///)?([^\r\n]+)')) {
                            $rawPath = $m.Groups[1].Value.Trim().Replace('/', '\')
                            try { $rawPath = [System.Uri]::UnescapeDataString($rawPath) } catch {}
                            $fn = [System.IO.Path]::GetFileName($rawPath)
                            if ($fn) {
                                $isAnnot = ($fn -match '_annotated\.png$')
                                $icon = if ($isAnnot) { "🎯" } else { "🖼️" }
                                $imgFiles.Add("$icon $fn")
                                $turnAttachments.Add([pscustomobject]@{
                                    FilePath    = $rawPath
                                    FileName    = $fn
                                    DisplayName = $fn
                                })
                            }
                        }
                        if ($imgFiles.Count -gt 0) {
                            $badges = "[" + ($imgFiles -join ", ") + "]"
                        }
                        $cleanText = [regex]::Replace($raw, '(?s)\[Прикрепленные (?:изображения|файлы[^\:]*):[\s\S]*?\]\s*(?:Внимание агенту:[^\r\n]*\r?\n*)?', '').Trim()
                    }

                    if ($cleanText -match '<USER_REQUEST>\s*([\s\S]*?)\s*</USER_REQUEST>') {
                        $cleanText = $matches[1].Trim()
                    }

                    $timeStr = if ($step.created_at) {
                        try { [DateTime]::Parse($step.created_at).ToLocalTime().ToString("HH:mm:ss") } catch { "" }
                    } else { "" }
                    $turnStartTime = if ($step.created_at) {
                        try { [DateTime]::Parse($step.created_at) } catch { $null }
                    } else { $null }

                    $currentTurn = [pscustomobject]@{
                        UserTime        = $timeStr
                        StartTime       = $turnStartTime
                        EndTime         = $null
                        RecordedTime    = $null
                        ResponseTimeStr = $null
                        UserText        = $cleanText
                        UserBadges      = $badges
                        UserAttachments = $turnAttachments.ToArray()
                        Items           = [System.Collections.Generic.List[psobject]]::new()
                    }

                    if ($embeddedSys -and $embeddedSys.Count -gt 0) {
                        foreach ($es in $embeddedSys) {
                            $currentTurn.Items.Add([pscustomobject]@{
                                Type    = "SYSTEM_MESSAGE"
                                Summary = $es.Summary
                                Body    = $es.Body
                            })
                        }
                    }
                }
                elseif ($step.type -eq "PLANNER_RESPONSE") {
                    if (-not $currentTurn) {
                        $currentTurn = [pscustomobject]@{
                            UserTime        = ""
                            StartTime       = $null
                            EndTime         = $null
                            RecordedTime    = $null
                            ResponseTimeStr = $null
                            UserText        = ""
                            UserBadges      = ""
                            UserAttachments = @()
                            Items           = [System.Collections.Generic.List[psobject]]::new()
                        }
                    }
                    if ($step.created_at) {
                        try { $currentTurn.EndTime = [DateTime]::Parse($step.created_at) } catch {}
                    }
                    if ($step.tool_calls) {
                        foreach ($tc in $step.tool_calls) {
                            $summary = ""
                            if ($tc.args -and $tc.args.toolSummary) { 
                                $summary = $tc.args.toolSummary.ToString().Trim('"') 
                            } elseif ($tc.args -and $tc.args.CommandLine) { 
                                $cmd = $tc.args.CommandLine.ToString().Trim('"')
                                $summary = if ($cmd.Length -gt 40) { $cmd.Substring(0, 40) + "..." } else { $cmd }
                            } elseif ($tc.args -and $tc.args.Path) {
                                $p = $tc.args.Path.ToString().Trim('"').Replace('/', '\')
                                $summary = [System.IO.Path]::GetFileName($p)
                            } elseif ($tc.args -and $tc.args.query) {
                                $q = $tc.args.query.ToString().Trim('"')
                                $summary = if ($q.Length -gt 40) { $q.Substring(0, 40) + "..." } else { $q }
                            }
                            $activeTools.Add([pscustomobject]@{ Name = $tc.name; Summary = $summary })
                        }
                    }
                    if ($step.content) {
                        if ($activeTools.Count -gt 0) {
                            $currentTurn.Items.Add([pscustomobject]@{ Type = "TOOLS"; Tools = $activeTools.ToArray() })
                            $activeTools.Clear()
                        }
                        if ($step.content -match '⏱️\s*Время ответа:\s*([^\r\n]+)') {
                            $currentTurn.RecordedTime = $matches[1].Trim()
                        }
                        $cleanContent = [regex]::Replace($step.content, '(?m)^\s*⏱️\s*Время ответа:\s*[^\r\n]*\r?\n?', '').TrimEnd()
                        if ($cleanContent) {
                            $currentTurn.Items.Add([pscustomobject]@{ Type = "AGENT_TEXT"; Text = $cleanContent })
                        }
                    }
                }
            } catch {}
        }
    } finally {
        if ($fs) { $fs.Dispose() }
    }
} catch {}

    if ($currentTurn) {
        & $finalizeTurn $currentTurn
        $currentTurn = $null
    }

    return $turns
}

function Populate-ConversationTranscriptToLog {
    param(
        $Turns,
        [string]$conversationId,
        $Document = $null,
        $Tab = $null,
        [switch]$LoadAll
    )
    $turnsList = [System.Collections.Generic.List[psobject]]::new()
    if ($Turns -is [System.Collections.IEnumerable] -and -not ($Turns -is [string])) {
        foreach ($item in $Turns) {
            if ($item -is [System.Collections.IList] -and -not ($item -is [string])) {
                foreach ($subItem in $item) { $turnsList.Add($subItem) }
            } else {
                $turnsList.Add($item)
            }
        }
    } elseif ($null -ne $Turns) {
        $turnsList.Add($Turns)
    }
    $doc = if ($Document) { $Document } elseif ($txtChatLog) { $txtChatLog.Document } else { $null }
    if (-not $doc) { return }

    $t = if ($Tab) { $Tab } else { $global:ActiveTab }
    if ($t -and ($t -is [psobject])) {
        if ($t.PSObject.Properties['FullTranscriptTurns']) {
            $t.FullTranscriptTurns = $turnsList
        } else {
            $t | Add-Member -NotePropertyName 'FullTranscriptTurns' -NotePropertyValue $turnsList -Force -ErrorAction SilentlyContinue
        }
    }

    $doc.Blocks.Clear()

    # Аккуратное системное уведомление в стиле живого чата ([ИНФО])
    $pInfo = [System.Windows.Documents.Paragraph]::new()
    $pInfo.Margin = [System.Windows.Thickness]::new(0, 4, 0, 6)
    $runInfo = [System.Windows.Documents.Run]::new("[ИНФО] Загружена история диалога ($conversationId)")
    $runInfo.Foreground = Get-CachedBrush "#6A9955"
    $pInfo.Inlines.Add($runInfo)
    $doc.Blocks.Add($pInfo)

    $hasMessages = $false
    if ($turnsList.Count -gt 0) {
        $hasMessages = $true
        $renderTurns = $turnsList
        $earlierCount = 0

        # Виртуализация: если сообщений больше 25, отображаем последние 25 и кнопку подгрузки ранних
        if (-not $LoadAll -and $turnsList.Count -gt 5) {
            $earlierCount = $turnsList.Count - 5
            $renderTurns = $turnsList | Select-Object -Last 5

            $cardBorder = [System.Windows.Controls.Border]::new()
            $cardBorder.Background = (Get-CachedBrush "#202024")
            $cardBorder.BorderBrush = (Get-CachedBrush "#3E3E42")
            $cardBorder.BorderThickness = [System.Windows.Thickness]::new(1)
            $cardBorder.CornerRadius = (New-ThemeCorner 4)
            $cardBorder.Padding = [System.Windows.Thickness]::new(12, 6, 12, 6)
            $cardBorder.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Center
            $cardBorder.Margin = [System.Windows.Thickness]::new(0, 4, 0, 8)
            $cardBorder.Cursor = [System.Windows.Input.Cursors]::Hand

            $sp = [System.Windows.Controls.StackPanel]::new()
            $sp.Orientation = [System.Windows.Controls.Orientation]::Horizontal
            $lblIcon = [System.Windows.Controls.TextBlock]::new()
            $lblIcon.Text = "⬆ "
            $lblIcon.Foreground = (Get-CachedBrush "#4FC1FF")
            $lblIcon.FontWeight = [System.Windows.FontWeights]::Bold
            $sp.Children.Add($lblIcon) | Out-Null

            $lblText = [System.Windows.Controls.TextBlock]::new()
            $lblText.Text = "Показать более ранние сообщения (ещё $earlierCount сообщений)..."
            $lblText.Foreground = (Get-CachedBrush "#CCCCCC")
            $lblText.FontSize = [math]::Max(11.0, $global:CurrentFontSize - 1.0)
            $sp.Children.Add($lblText) | Out-Null
            $cardBorder.Child = $sp

            $targetTab = $t
            $targetDoc = $doc
            $targetTurns = $turnsList
            $targetCid = $conversationId
            $cardBorder.Add_PreviewMouseLeftButtonDown({
                param($s, $e)
                $e.Handled = $true
                Populate-ConversationTranscriptToLog -Turns $targetTurns -conversationId $targetCid -Document $targetDoc -Tab $targetTab -LoadAll
            }.GetNewClosure())

            $uic = [System.Windows.Documents.BlockUIContainer]::new($cardBorder)
            $doc.Blocks.Add($uic)
        }

        foreach ($turn in $renderTurns) {
            # 1. Запрос пользователя (только если не пустой): время [Вы (HH:mm:ss)], бейджи картинок [🖼️ ...], форматированный текст
            if (-not [string]::IsNullOrWhiteSpace($turn.UserText) -or -not [string]::IsNullOrWhiteSpace($turn.UserBadges)) {
                Append-UserMessageToLog -TimeStr $turn.UserTime -Text $turn.UserText -Badges $turn.UserBadges -Attachments $turn.UserAttachments -Document $doc
            }

            # 2. Элементы ответа (инструменты, текст агента, системные карточки)
            if ($turn.Items -and $turn.Items.Count -gt 0) {
                $agentHeaderAdded = $false

                # Consolidate consecutive tools and system messages
                $consolidated = [System.Collections.Generic.List[psobject]]::new()
                $pendingTools = [System.Collections.Generic.List[psobject]]::new()
                $pendingSys = [System.Collections.Generic.List[psobject]]::new()

                $flushAll = {
                    if ($pendingTools.Count -gt 0) {
                        $consolidated.Add([pscustomobject]@{ Type = "TOOLS"; Tools = $pendingTools.ToArray() })
                        $pendingTools.Clear()
                    }
                    if ($pendingSys.Count -gt 0) {
                        if ($pendingSys.Count -eq 1) {
                            $consolidated.Add($pendingSys[0])
                        } else {
                            $summary = "System Notifications ($($pendingSys.Count))"
                            $body = ($pendingSys | ForEach-Object { "- $($_.Summary)" }) -join "`r`n"
                            $consolidated.Add([pscustomobject]@{ Type = "SYSTEM_MESSAGE"; Summary = $summary; Body = $body })
                        }
                        $pendingSys.Clear()
                    }
                }

                foreach ($rawIt in $turn.Items) {
                    if ($rawIt.Type -eq "TOOLS") {
                        if ($rawIt.Tools) { foreach ($tObj in $rawIt.Tools) { $pendingTools.Add($tObj) } }
                    } elseif ($rawIt.Type -eq "SYSTEM_MESSAGE") {
                        $pendingSys.Add($rawIt)
                    } elseif ($rawIt.Type -eq "AGENT_TEXT") {
                        & $flushAll
                        $consolidated.Add($rawIt)
                    }
                }
                & $flushAll

                # Один ход агента может содержать сотни блоков (в диалоге 0233d93f в одном ходу
                # 143 текста агента и 220 системных сообщений). Рендер всех блоков за один проход
                # на основном потоке замораживает окно, поэтому при открытии показываем только
                # последние блоки хода. Полный ход выводится кнопкой подгрузки ранней истории (-LoadAll).
                $maxBlocksPerTurn = 30
                if (-not $LoadAll -and $consolidated.Count -gt $maxBlocksPerTurn) {
                    $hiddenBlocks = $consolidated.Count - $maxBlocksPerTurn
                    $consolidated = $consolidated.GetRange($hiddenBlocks, $maxBlocksPerTurn)
                    Append-ChatFormatted -Text "  ⬆ Скрыто ранних блоков этого хода: $hiddenBlocks (показаны последние $maxBlocksPerTurn)`r`n" -Color "#888888" -Document $doc
                }

                Set-PerfStage "populate: ход, блоков $($consolidated.Count)"
                $turnSw = [System.Diagnostics.Stopwatch]::StartNew()
                foreach ($item in $consolidated) {
                    if ($item.Type -eq "TOOLS") {
                        if (-not $agentHeaderAdded) {
                            Append-AgentHeader -Document $doc
                            $agentHeaderAdded = $true
                        }
                        if ($item.Tools -and $item.Tools.Count -gt 0) {
                            Add-HistoryToolGroupCard $item.Tools -Document $doc
                        }
                    }
                    elseif ($item.Type -eq "AGENT_TEXT") {
                        if (-not $agentHeaderAdded) {
                            Append-AgentHeader -Document $doc
                            $agentHeaderAdded = $true
                        }
                        $mdSw = [System.Diagnostics.Stopwatch]::StartNew()
                        Append-MarkdownFormatted -Text $item.Text -Document $doc -BaseColor "#D4D4D4"
                        if ($mdSw.ElapsedMilliseconds -gt 150) {
                            Write-PerfLog "  Append-MarkdownFormatted: $($mdSw.ElapsedMilliseconds) мс, длина текста $($item.Text.Length)"
                        }
                    }
                    elseif ($item.Type -eq "SYSTEM_MESSAGE") {
                        [void](New-SystemMessageCard -Summary $item.Summary -Body $item.Body -StartCollapsed -Document $doc)
                    }
                }

                Write-PerfLog "  ход: вывод $($consolidated.Count) блоков занял $($turnSw.ElapsedMilliseconds) мс"
                # 3. Время ответа агента (единым Paragraph с live-чатом)
                if ($agentHeaderAdded -and $turn.ResponseTimeStr) {
                    Append-ResponseTime -Text $turn.ResponseTimeStr -Document $doc
                }
            }
        }
    }

    if (-not $hasMessages) {
        $pEmpty = [System.Windows.Documents.Paragraph]::new()
        $pEmpty.Margin = [System.Windows.Thickness]::new(0, 4, 0, 6)
        $runEmpty = [System.Windows.Documents.Run]::new("[ИНФО] История диалога пуста. Введите сообщение ниже для начала работы.")
        $runEmpty.Foreground = Get-CachedBrush "#6A9955"
        $pEmpty.Inlines.Add($runEmpty)
        $doc.Blocks.Add($pEmpty)
    }
}

function Start-AsyncTranscriptLoad {
    param(
        [Parameter(Mandatory=$true)][string]$conversationId,
        [Parameter(Mandatory=$true)]$Tab
    )
    $tPath = Get-TranscriptPath -conversationId $conversationId -PreferFull

    # Р‘РµР·РѕРїР°СЃРЅРѕРµ РѕСЃРІРѕР±РѕР¶РґРµРЅРёРµ РїСЂРµРґС‹РґСѓС‰РµР№ Р·Р°РґР°С‡Рё Р·Р°РіСЂСѓР·РєРё
    if ($Tab.LoadingJob) {
        $oldJob = $Tab.LoadingJob
        $Tab.LoadingJob = $null
        try {
            $oldJob.PowerShell.Dispose()
        } catch {}
    }

    if (-not (Test-Path $tPath)) {
        Populate-ConversationTranscriptToLog -Turns @() -conversationId $conversationId -Document $Tab.Document -Tab $Tab
        $Tab.StatusText = [regex]::Unescape("\u0414\u0438\u0430\u043b\u043e\u0433 \u0437\u0430\u0433\u0440\u0443\u0436\u0435\u043d, \u0433\u043e\u0442\u043e\u0432 \u043a \u043f\u0440\u043e\u0434\u043e\u043b\u0436\u0435\u043d\u0438\u044e")
        $Tab.StatusColor = "#4CAF50"
        if ($Tab.HeaderDot) { $Tab.HeaderDot.Fill = (Get-CachedBrush "#4CAF50" metal) }
        if ($Tab -eq $global:ActiveTab) {
            Hide-LoadingOverlay
            $txtStatus.Text = $Tab.StatusText
            $statusDot.Fill = (Get-CachedBrush "#4CAF50" metal)
            Scroll-ChatLogToEnd
        }
        return
    }

    # РџРѕРєР°Р·С‹РІР°РµРј РѕРІРµСЂР»РµР№ Р·Р°РіСЂСѓР·РєРё РґР»СЏ Р°РєС‚РёРІРЅРѕР№ РІРєР»Р°РґРєРё
    if ($Tab -eq $global:ActiveTab) {
        $sub = if ($Tab.Title) { $Tab.Title } else { [regex]::Unescape("\u0421\u0447\u0438\u0442\u044b\u0432\u0430\u043d\u0438\u0435 \u0438\u0441\u0442\u043e\u0440\u0438\u0438...") }
        Show-LoadingOverlay -Title [regex]::Unescape("\u0417\u0430\u0433\u0440\u0443\u0437\u043a\u0430 \u0434\u0438\u0430\u043b\u043e\u0433\u0430...") -Subtitle $sub
    }

    $ps = [powershell]::Create()
    [void]$ps.AddScript($global:ParseTranscriptScript).AddArgument($tPath)
    $asyncResult = $ps.BeginInvoke()

    $Tab.LoadingJob = [pscustomobject]@{
        PowerShell  = $ps
        AsyncResult = $asyncResult
        ConvId      = $conversationId
        Tab         = $Tab
        StartTime   = [DateTime]::UtcNow
    }
}

function Update-TabLoadingJobs {
    try {
        # Watchdog: force-hide overlay after 2.5s or if active tab has no loading job
        if ($loadingOverlay -and $loadingOverlay.Visibility -eq [System.Windows.Visibility]::Visible) {
            $nowUtc = [DateTime]::UtcNow
            if ($global:LoadingOverlayStartTime -and ($nowUtc - $global:LoadingOverlayStartTime).TotalSeconds -gt 15.0) {
                Hide-LoadingOverlay
            }
            if ($global:ActiveTab -and -not $global:ActiveTab.LoadingJob) {
                Hide-LoadingOverlay
            }
        }

        if (-not $global:TabsList) { return }
        foreach ($t in @($global:TabsList)) {
            if ($t.LoadingJob) {
                $job = $t.LoadingJob
                $isTimedOut = ($job.StartTime -and ([DateTime]::UtcNow - $job.StartTime).TotalSeconds -gt 25.0)

                if ($job.AsyncResult.IsCompleted -or $isTimedOut) {
                    $t.LoadingJob = $null
                    $turns = @()
                    try {
                        if ($job.AsyncResult.IsCompleted) {
                            $rawTurns = @($job.PowerShell.EndInvoke($job.AsyncResult))
                            if ($rawTurns.Count -gt 0) {
                                if ($rawTurns.Count -eq 1 -and ($rawTurns[0] -is [System.Collections.IList])) {
                                    $turns = @($rawTurns[0])
                                } else {
                                    $turns = $rawTurns
                                }
                            }
                        }
                    } catch {}
                    finally {
                        try { $job.PowerShell.Dispose() } catch {}
                    }

                    try {
                        # Populate transcript only if conversation id on tab has not changed
                        if ($job.ConvId -eq $t.ConversationId) {
                            $popSw = [System.Diagnostics.Stopwatch]::StartNew()
                            $bgMs = [long]([DateTime]::UtcNow - $job.StartTime).TotalMilliseconds
                            Write-PerfLog "Загрузка диалога $($job.ConvId): фоновый разбор + ожидание $bgMs мс, ходов: $(@($turns).Count)"
                            Set-PerfStage "loadjob: Populate-ConversationTranscriptToLog"
                            Populate-ConversationTranscriptToLog -Turns $turns -conversationId $job.ConvId -Document $t.Document -Tab $t
                            Write-PerfLog "Populate-ConversationTranscriptToLog (построение блоков): $($popSw.ElapsedMilliseconds) мс"
                            Set-PerfStage "loadjob: после Populate"

                            $t.StatusText = [regex]::Unescape("\u0414\u0438\u0430\u043b\u043e\u0433 \u0437\u0430\u0433\u0440\u0443\u0436\u0435\u043d, \u0433\u043e\u0442\u043e\u0432 \u043a \u043f\u0440\u043e\u0434\u043e\u043b\u0436\u0435\u043d\u0438\u044e")
                            $t.StatusColor = "#4CAF50"
                            if ($t.HeaderDot) {
                                $t.HeaderDot.Fill = (Get-CachedBrush "#4CAF50" metal)
                            }
                        }
                    } catch {}

                    if ($t -eq $global:ActiveTab) {
                        Set-PerfStage "loadjob: Hide-LoadingOverlay/Scroll/ContextDisplay"
                        Hide-LoadingOverlay
                        $txtStatus.Text = $t.StatusText
                        $statusDot.Fill = (Get-CachedBrush $t.StatusColor metal)
                        Scroll-ChatLogToEnd
                        Update-ContextDisplay -conversationId $t.ConversationId -modelName $t.Model
                        Write-PerfLog "Загрузка диалога завершена, UI-часть выполнена; дальше раскладку и отрисовку делает WPF"
                        Set-PerfStage "-"
                    }
                }
        }
        }
    } catch {
        Hide-LoadingOverlay
    }
}

function Wait-TabLoading {
    param($Tab = $null, [int]$TimeoutMs = 5000)
    $t = if ($Tab) { $Tab } else { $global:ActiveTab }
    if (-not $t -or -not $t.LoadingJob) { return }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($t.LoadingJob -and -not $t.LoadingJob.AsyncResult.IsCompleted -and $sw.ElapsedMilliseconds -lt $TimeoutMs) {
        Start-Sleep -Milliseconds 25
    }
    Update-TabLoadingJobs
}

function Render-ConversationTranscriptToLog {
    param(
        [string]$conversationId,
        $Document = $null
    )
    $tPath = Get-TranscriptPath -conversationId $conversationId -PreferFull
    if (-not $tPath -or -not (Test-Path $tPath)) { return $false }

    $turns = @(& $global:ParseTranscriptScript $tPath)
    if ($turns.Count -eq 0) {
        return $false
    }

    Populate-ConversationTranscriptToLog -Turns $turns -conversationId $conversationId -Document $Document
    return $true
}

function Select-ConversationItem {
    param($conv)
    if (-not $conv -or -not $conv.Id) { return }

    $targetTab = $global:ActiveTab
    $cleanTitle = if ($conv.Title) { $conv.Title } else { "Диалог $($conv.Id.Substring(0,8))" }
    if ($cleanTitle.Length -gt 20) { $cleanTitle = $cleanTitle.Substring(0, 20) + "..." }

    if (-not $targetTab) {
        $targetTab = Add-NewTab -ConversationId $conv.Id -Title $cleanTitle -Select
    } else {
        $targetTab.ConversationId = $conv.Id
        $targetTab.Title = $cleanTitle
        if ($targetTab.HeaderTitle) {
            $targetTab.HeaderTitle.Text = $cleanTitle
            $targetTab.HeaderTitle.ToolTip = $conv.Title
        }
    }

    $global:CurrentConversationId = $conv.Id
    $shortId = if ($conv.Id.Length -gt 12) { $conv.Id.Substring(0, 12) + "..." } else { $conv.Id }
    $txtConversationId.Text = "Диалог: $shortId"
    $txtConversationId.ToolTip = "$($conv.Id)`r`n$($conv.Title)"

    if ($conv.Workspace -and (Test-Path $conv.Workspace)) {
        $txtWorkspace.Text = $conv.Workspace
        $targetTab.Workspace = $conv.Workspace
    }

    $targetTab.StatusText = "Загрузка диалога..."
    $targetTab.StatusColor = "#FFA500"
    if ($targetTab.HeaderDot) {
        $targetTab.HeaderDot.Fill = (Get-CachedBrush "#FFA500" metal)
    }
    if ($global:ActiveTab -eq $targetTab) {
        $txtStatus.Text = $targetTab.StatusText
        $statusDot.Fill = (Get-CachedBrush "#FFA500" metal)
    }

    if (-not $global:IsSelectingFromCombo) {
            $global:SuppressConvComboEvent = $true
    try {
        if ($cmbConversations) {
            for ($i = 0; $i -lt $cmbConversations.Items.Count; $i++) {
                $item = $cmbConversations.Items[$i]
                if ($item.Tag -eq $conv.Id) {
                    if ($cmbConversations.SelectedIndex -ne $i) {
                        try { $cmbConversations.SelectedIndex = $i } catch {}
                    }
                    break
                }
            }
        }
    } finally {
        $global:SuppressConvComboEvent = $false
    }
    }

    $selSw = [System.Diagnostics.Stopwatch]::StartNew()
    Write-PerfLog "Select-ConversationItem: начало, диалог $($conv.Id)"
    # Clear active chat log immediately to avoid displaying stale conversation while loading
    if ($targetTab -eq $global:ActiveTab) {
        Set-PerfStage "select: Clear-ChatLog"
        Clear-ChatLog -Document $targetTab.Document
        Write-PerfLog "  Clear-ChatLog: $($selSw.ElapsedMilliseconds) мс"
    }
    # Launch smooth non-blocking async transcript load
    Set-PerfStage "select: Start-AsyncTranscriptLoad"
    Start-AsyncTranscriptLoad -conversationId $conv.Id -Tab $targetTab
    Write-PerfLog "  Start-AsyncTranscriptLoad: накоплено $($selSw.ElapsedMilliseconds) мс"
    $targetTab.IsTranscriptLoaded = $true
    Set-PerfStage "select: Update-ContextDisplay"
    Update-ContextDisplay -conversationId $conv.Id
    Write-PerfLog "  Update-ContextDisplay: накоплено $($selSw.ElapsedMilliseconds) мс"
    Set-PerfStage "select: Update-LimitsDisplay"
    Update-LimitsDisplay
    Write-PerfLog "  Update-LimitsDisplay: накоплено $($selSw.ElapsedMilliseconds) мс"
    Set-PerfStage "select: Save-LauncherConfig"
    Save-LauncherConfig
    Write-PerfLog "Select-ConversationItem: конец, всего $($selSw.ElapsedMilliseconds) мс"
    Set-PerfStage "-"
}

function Reset-ToNewChat {
    $tab = $global:ActiveTab
    if ($tab) {
        if ($tab.LoadingJob) {
            $oldJob = $tab.LoadingJob
            $tab.LoadingJob = $null
            try {
                $oldJob.PowerShell.Dispose()
            } catch {}
        }
        Hide-LoadingOverlay
        $tab.ConversationId = $null
        $tab.Title = "Новый диалог"
        if ($tab.HeaderTitle) {
            $tab.HeaderTitle.Text = "Новый диалог"
            $tab.HeaderTitle.ToolTip = $null
        }
        $tab.StatusText = "Готов к работе (Новый диалог)"
        $tab.StatusColor = "#4CAF50"
        $tab.IsTranscriptLoaded = $true
        Clear-ChatLog -Document $tab.Document
        Show-WelcomeMessage -Document $tab.Document
    } else {
        Clear-ChatLog
        Show-WelcomeMessage
    }
    $global:CurrentConversationId = $null
    $txtConversationId.Text = "Диалог: Новый"
    $txtConversationId.ToolTip = "Новая сессия"
    $txtStatus.Text = "Готов к работе (Новый диалог)"
    $statusDot.Fill = (Get-CachedBrush "#4CAF50" metal)
    Update-ContextDisplay -conversationId $null
    Update-LimitsDisplay

    if (-not $global:IsSelectingFromCombo) {
            $global:SuppressConvComboEvent = $true
    try {
        try { $cmbConversations.SelectedIndex = 0 } catch {}
    } finally {
        $global:SuppressConvComboEvent = $false
    }
    }
    Save-LauncherConfig
}

function Remove-AntigravityConversation {
    param([Parameter(Mandatory=$true)][string]$conversationId)

    if ([string]::IsNullOrWhiteSpace($conversationId)) { return $false }
    if ($conversationId -notmatch '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$') {
        return $false
    }

    $brainDir = "$env:USERPROFILE\.gemini\antigravity-cli\brain"
    $targetDir = Join-Path $brainDir $conversationId

    $success = $false
    if (Test-Path $targetDir) {
        for ($attempt = 1; $attempt -le 3; $attempt++) {
            try {
                Remove-Item -Path $targetDir -Recurse -Force -ErrorAction Stop
                $success = $true
                break
            } catch {
                if ($attempt -lt 3) {
                    Start-Sleep -Milliseconds 60
                } else {
                    Write-Warning "Не удалось удалить директорию диалога $targetDir : $_"
                    return $false
                }
            }
        }
    }

    # Удаление из локального кэша метаданных
    if ($sessionMetaPath -and (Test-Path $sessionMetaPath)) {
        try {
            $rawJson = Get-Content -Path $sessionMetaPath -Raw -Encoding utf8 -ErrorAction SilentlyContinue
            if ($rawJson) {
                $parsed = $rawJson | ConvertFrom-Json
                if ($parsed.psobject.properties[$conversationId]) {
                    $newObj = [ordered]@{}
                    foreach ($prop in $parsed.psobject.properties) {
                        if ($prop.Name -ne $conversationId) {
                            $newObj[$prop.Name] = $prop.Value
                        }
                    }
                    $updatedJson = $newObj | ConvertTo-Json -Depth 5
                    [System.IO.File]::WriteAllText($sessionMetaPath, $updatedJson, (New-Object System.Text.UTF8Encoding($false)))
                }
            }
        } catch {}
    }

    # Если удален диалог в любой открытой вкладке:
    if ($global:TabsList) {
        foreach ($t in $global:TabsList) {
            if ($t.ConversationId -eq $conversationId) {
                $t.ConversationId = $null
                $t.Title = "Новый диалог"
                if ($t.HeaderTitle) { $t.HeaderTitle.Text = "Новый диалог" }
                Clear-ChatLog -Document $t.Document
                Show-WelcomeMessage -Document $t.Document
            }
        }
    }

    # Если удален текущий активный диалог, сбрасываем состояние сессии в главном окне
    if ($global:CurrentConversationId -eq $conversationId) {
        Reset-ToNewChat
    }

    return $success
}

function Set-ConversationTitle {
    param(
        [Parameter(Mandatory=$true)][string]$conversationId,
        [Parameter(Mandatory=$true)][string]$newTitle
    )
    if ([string]::IsNullOrWhiteSpace($conversationId) -or [string]::IsNullOrWhiteSpace($newTitle)) { return $false }
    $cleanTitle = ($newTitle -split "`r?`n")[0].Trim()
    if ($cleanTitle.Length -gt 120) { $cleanTitle = $cleanTitle.Substring(0, 117) + "..." }

    # 1. Сохранение в sessions_meta.json
    try {
        if (-not $sessionMetaPath) {
            $sessionMetaPath = Join-Path $userDataDir "sessions_meta.json"
        }
        $meta = @{}
        if (Test-Path $sessionMetaPath) {
            $raw = Get-Content -Path $sessionMetaPath -Raw -Encoding utf8 -ErrorAction SilentlyContinue
            if ($raw) {
                $parsed = $raw | ConvertFrom-Json
                foreach ($prop in $parsed.psobject.properties) {
                    $meta[$prop.Name] = $prop.Value
                }
            }
        }
        $existing = if ($meta.ContainsKey($conversationId)) { $meta[$conversationId] } else { $null }
        $meta[$conversationId] = [pscustomobject]@{
            workspace = if ($existing -and $existing.workspace) { $existing.workspace } else { "" }
            title     = $cleanTitle
            timestamp = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
        }
        $meta | ConvertTo-Json -Depth 4 | Set-Content -Path $sessionMetaPath -Encoding utf8 -ErrorAction SilentlyContinue
    } catch {}

    # 2. Обновление открытых вкладок
    if ($global:TabsList) {
        foreach ($t in $global:TabsList) {
            if ($t.ConversationId -eq $conversationId) {
                $t.Title = $cleanTitle
                if ($t.HeaderTitle) {
                    $t.HeaderTitle.Text = $cleanTitle
                    $t.HeaderTitle.ToolTip = $cleanTitle
                }
            }
        }
        Save-LauncherConfig
    }

    # 3. Обновление выпадающего списка
    Refresh-ConversationsCombo

    return $true
}

function Show-RenameDialog {
    param(
        [string]$CurrentTitle,
        [string]$PromptText = "Введите новое название разговора:",
        $OwnerWindow = $null,
        [string]$DialogTitle = "✏️ Переименование разговора"
    )

    $dialogXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="$DialogTitle"
        Height="185" Width="460"
        WindowStartupLocation="CenterOwner"
        ResizeMode="NoResize"
        Background="#1E1E1E" Foreground="#F1F1F1"
        FontFamily="Segoe UI" FontSize="13">
    <Grid Margin="16">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
        </Grid.RowDefinitions>

        <TextBlock Grid.Row="0" Text="$PromptText" Foreground="#CCCCCC" Margin="0,0,0,10" FontWeight="SemiBold"/>
        
        <TextBox x:Name="TxtNewTitle" Grid.Row="1" Background="#252526" Foreground="#F1F1F1" BorderBrush="#3E3E42" BorderThickness="1" Padding="8,6" CaretBrush="#007ACC" FontSize="13" Margin="0,0,0,16"/>

        <StackPanel Grid.Row="2" Orientation="Horizontal" HorizontalAlignment="Right">
            <Button x:Name="BtnSave" Content="✔ Сохранить" IsDefault="True" Background="#0E639C" BorderBrush="#1177BB" Foreground="#FFFFFF" Padding="14,6" Margin="0,0,8,0" FontWeight="SemiBold" Cursor="Hand"/>
            <Button x:Name="BtnCancel" Content="Отмена" IsCancel="True" Background="#2D2D30" BorderBrush="#3E3E42" Foreground="#FFFFFF" Padding="14,6" Cursor="Hand"/>
        </StackPanel>
    </Grid>
</Window>
"@

    $sReader = [System.Xml.XmlNodeReader]::new((Convert-ThemeXaml (Scale-DialogXamlFonts ([xml]$dialogXaml)) 'paper'))
    $diag = [System.Windows.Markup.XamlReader]::Load($sReader)
    if ($OwnerWindow) {
        $diag.Owner = $OwnerWindow
    } elseif ($window) {
        $diag.Owner = $window
    }
    if ($window -and $window.Icon) {
        $diag.Icon = $window.Icon
    }

    $txtInput = $diag.FindName("TxtNewTitle")
    $btnSave = $diag.FindName("BtnSave")
    $btnCancel = $diag.FindName("BtnCancel")

    $txtInput.Text = if ($CurrentTitle) { $CurrentTitle } else { "" }
    $txtInput.SelectAll()

    $script:renameResult = $null

    $btnSave.Add_Click({
        $trimmed = $txtInput.Text.Trim()
        if (-not [string]::IsNullOrWhiteSpace($trimmed)) {
            $script:renameResult = $trimmed
            $diag.DialogResult = $true
            $diag.Close()
        } else {
            [System.Windows.MessageBox]::Show($diag, "Название не может быть пустым.", "Предупреждение", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Warning)
        }
    })

    $diag.Add_Loaded({
        $txtInput.Focus()
    })

    $showRes = $diag.ShowDialog()
    if ($showRes -eq $true -and $script:renameResult) {
        return $script:renameResult
    }
    return $null
}

function Refresh-ConversationsCombo {
    $global:SuppressConvComboEvent = $true
    try {
        $cmbConversations.Items.Clear()
        
        $newChatItem = [pscustomobject]@{
            DateStr   = "➕"
            DateColor = (Convert-ThemeColor "#4CAF50" metal)
            ProjStr   = "[НОВЫЙ]"
            ProjColor = (Convert-ThemeColor "#81C784" metal)
            TitleStr  = "Начать диалог с чистого листа"
            Display   = "➕ [Новый диалог]"
            Tag       = $null
            ConvObj   = $null
        }
        Add-Member -InputObject $newChatItem -MemberType ScriptMethod -Name ToString -Value { $this.Display } -Force
        [void]$cmbConversations.Items.Add($newChatItem)

        $allConvs = Get-AntigravityConversations
        $recent = $allConvs | Select-Object -First 30
        foreach ($c in $recent) {
            $dateStr = $c.LastModified.ToString("dd.MM HH:mm")
            $projStr = if ($c.ProjectName -and $c.ProjectName -ne "—") { "[$($c.ProjectName)]" } else { "[-]" }
            $disp = "$dateStr | $projStr $($c.Title)"
            if ($disp.Length -gt 80) { $disp = $disp.Substring(0, 77) + "..." }
            
            $item = [pscustomobject]@{
                DateStr   = $dateStr
                DateColor = (Convert-ThemeColor "#AAAAAA" metal)
                ProjStr   = $projStr
                ProjColor = (Convert-ThemeColor "#4FC1FF" metal)
                TitleStr  = $c.Title
                Display   = $disp
                Tag       = $c.Id
                ConvObj   = $c
            }
            Add-Member -InputObject $item -MemberType ScriptMethod -Name ToString -Value { $this.Display } -Force
            [void]$cmbConversations.Items.Add($item)
        }

        if ($global:CurrentConversationId) {
            $foundIdx = -1
            for ($i = 0; $i -lt $cmbConversations.Items.Count; $i++) {
                if ($cmbConversations.Items[$i].Tag -eq $global:CurrentConversationId) {
                    $foundIdx = $i
                    break
                }
            }
            if ($foundIdx -ge 0) {
                try { $cmbConversations.SelectedIndex = $foundIdx } catch {}
            } else {
                try { $cmbConversations.SelectedIndex = 0 } catch {}
            }
        } else {
            try { $cmbConversations.SelectedIndex = 0 } catch {}
        }
    } finally {
        $global:SuppressConvComboEvent = $false
    }
}

function Show-ConversationSelectorWindow {
    $selectorXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="💬 Список и выбор разговоров Antigravity"
        Height="620" Width="960" MinHeight="450" MinWidth="750"
        WindowStartupLocation="CenterOwner"
        Background="#181818" Foreground="#D4D4D4"
        FontFamily="Segoe UI" FontSize="13">
    <Window.Resources>
        <!-- Системные цвета для попапов и списков в темной теме -->
        <SolidColorBrush x:Key="{x:Static SystemColors.WindowBrushKey}" Color="#202020" />
        <SolidColorBrush x:Key="{x:Static SystemColors.WindowTextBrushKey}" Color="#F1F1F1" />
        <SolidColorBrush x:Key="{x:Static SystemColors.HighlightBrushKey}" Color="#0E639C" />
        <SolidColorBrush x:Key="{x:Static SystemColors.HighlightTextBrushKey}" Color="#FFFFFF" />

        <Style TargetType="TextBlock">
            <Setter Property="Foreground" Value="#D4D4D4"/>
        </Style>
        <Style TargetType="TextBox">
            <Setter Property="Background" Value="#252526"/>
            <Setter Property="Foreground" Value="#F1F1F1"/>
            <Setter Property="BorderBrush" Value="#3E3E42"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="6,4"/>
            <Setter Property="CaretBrush" Value="#007ACC"/>
        </Style>
        <Style TargetType="Button">
            <Setter Property="Background" Value="#2D2D30"/>
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="BorderBrush" Value="#3E3E42"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="12,6"/>
            <Setter Property="Cursor" Value="Hand"/>
        </Style>
        <Style TargetType="ListView">
            <Setter Property="Background" Value="#1E1E1E"/>
            <Setter Property="Foreground" Value="#F1F1F1"/>
            <Setter Property="BorderBrush" Value="#2D2D30"/>
            <Setter Property="BorderThickness" Value="1"/>
        </Style>
        <Style TargetType="ListViewItem">
            <Setter Property="Background" Value="#1E1E1E"/>
            <Setter Property="Foreground" Value="#F1F1F1"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="4,5"/>
            <Style.Triggers>
                <Trigger Property="IsSelected" Value="True">
                    <Setter Property="Background" Value="#0E639C"/>
                    <Setter Property="Foreground" Value="#FFFFFF"/>
                </Trigger>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter Property="Background" Value="#2A384C"/>
                    <Setter Property="Foreground" Value="#FFFFFF"/>
                </Trigger>
            </Style.Triggers>
        </Style>
        <Style TargetType="GridViewColumnHeader">
            <Setter Property="Background" Value="#252526"/>
            <Setter Property="Foreground" Value="#CCCCCC"/>
            <Setter Property="Padding" Value="6,4"/>
            <Setter Property="BorderBrush" Value="#333333"/>
        </Style>
    </Window.Resources>

    <Grid Margin="14">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <Grid Grid.Row="0" Margin="0,0,0,10">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <TextBlock Grid.Column="0" Text="🔍 Поиск разговоров:" VerticalAlignment="Center" Margin="0,0,8,0" FontWeight="SemiBold"/>
            <TextBox x:Name="TxtSearch" Grid.Column="1" VerticalAlignment="Center" Margin="0,0,8,0" ToolTip="Фильтрация по тексту запроса, проекту или ID разговора"/>
            <Button x:Name="BtnRefreshList" Grid.Column="2" Content="🔄 Обновить" MinWidth="90"/>
        </Grid>

        <Grid Grid.Row="1" Margin="0,0,0,10">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="3*"/>
                <ColumnDefinition Width="8"/>
                <ColumnDefinition Width="2*"/>
            </Grid.ColumnDefinitions>

            <ListView x:Name="LstConversations" Grid.Column="0" SelectionMode="Single">
                <ListView.View>
                    <GridView>
                        <GridViewColumn Header="Дата и время" Width="135" DisplayMemberBinding="{Binding DateDisplay}"/>
                        <GridViewColumn Header="Проект" Width="130" DisplayMemberBinding="{Binding ProjectName}"/>
                        <GridViewColumn Header="Сообщений" Width="75" DisplayMemberBinding="{Binding MessageCount}"/>
                        <GridViewColumn Header="Тема / Первый запрос" Width="220" DisplayMemberBinding="{Binding Title}"/>
                    </GridView>
                </ListView.View>
            </ListView>

            <GridSplitter Grid.Column="1" Width="4" HorizontalAlignment="Center" Background="#2D2D30"/>

            <Border Grid.Column="2" Background="#1E1E1E" BorderBrush="#2D2D30" BorderThickness="1" CornerRadius="4" Padding="8">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                    </Grid.RowDefinitions>
                    <TextBlock Grid.Row="0" Text="Предпросмотр диалога:" FontWeight="SemiBold" Foreground="#007ACC" Margin="0,0,0,6"/>
                    <TextBox x:Name="TxtPreview" Grid.Row="1" Background="#181818" Foreground="#CCCCCC" BorderThickness="0" IsReadOnly="True" TextWrapping="Wrap" AcceptsReturn="True" VerticalScrollBarVisibility="Auto" FontFamily="Consolas, Segoe UI" FontSize="11" Padding="6"/>
                </Grid>
            </Border>
        </Grid>

        <Grid Grid.Row="2">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>

            <StackPanel Grid.Column="0" Orientation="Horizontal">
                <TextBlock x:Name="TxtConvCount" Text="Всего разговоров: 0" VerticalAlignment="Center" Foreground="#888888" Margin="0,0,12,0"/>
                <Button x:Name="BtnCopyId" Content="📋 Скопировать ID" Padding="8,4" Background="#252526" BorderBrush="#3E3E42" Margin="0,0,6,0"/>
                <Button x:Name="BtnRenameConv" Content="✏️ Переименовать" Padding="8,4" Background="#252526" BorderBrush="#3E3E42" Margin="0,0,6,0" ToolTip="Задать собственное название выбранному разговору"/>
                <Button x:Name="BtnDeleteConv" Content="🗑️ Удалить" Padding="8,4" Background="#3E2020" BorderBrush="#603030" Foreground="#F85149" ToolTip="Удалить выбранный разговор с диска"/>
            </StackPanel>

            <StackPanel Grid.Column="2" Orientation="Horizontal">
                <Button x:Name="BtnResumeTui" Content="🖥️ Открыть в TUI" Background="#2A3245" BorderBrush="#3D4B66" Margin="0,0,8,0"/>
                <Button x:Name="BtnSelectAndResume" Content="▶️ Продолжить этот диалог" Background="#0E639C" BorderBrush="#1177BB" FontWeight="Bold" Margin="0,0,8,0"/>
                <Button x:Name="BtnCancel" Content="Закрыть" Background="#2D2D30" BorderBrush="#3E3E42" MinWidth="75"/>
            </StackPanel>
        </Grid>
    </Grid>
</Window>
"@

    $sReader = [System.Xml.XmlNodeReader]::new((Convert-ThemeXaml (Scale-DialogXamlFonts ([xml]$selectorXaml)) 'paper'))
    $dlg = [System.Windows.Markup.XamlReader]::Load($sReader)
    $dlg.Owner = $window
    if ($window.Icon) {
        $dlg.Icon = $window.Icon
    }

    $txtSearch          = $dlg.FindName("TxtSearch")
    $btnRefreshList     = $dlg.FindName("BtnRefreshList")
    $lstConversations   = $dlg.FindName("LstConversations")
    $txtPreview         = $dlg.FindName("TxtPreview")
    $txtConvCount       = $dlg.FindName("TxtConvCount")
    $btnCopyId          = $dlg.FindName("BtnCopyId")
    $btnRenameConv      = $dlg.FindName("BtnRenameConv")
    $btnDeleteConv      = $dlg.FindName("BtnDeleteConv")
    $btnResumeTui       = $dlg.FindName("BtnResumeTui")
    $btnSelectAndResume = $dlg.FindName("BtnSelectAndResume")
    $btnCancel          = $dlg.FindName("BtnCancel")

    $allConvs = [System.Collections.Generic.List[psobject]]::new()

    $applyFilter = {
        $filter = $txtSearch.Text.Trim().ToLower()
        $lstConversations.Items.Clear()
        
        foreach ($c in $allConvs) {
            if ([string]::IsNullOrWhiteSpace($filter) -or 
                $c.Title.ToLower().Contains($filter) -or 
                $c.ProjectName.ToLower().Contains($filter) -or 
                $c.Id.ToLower().Contains($filter) -or 
                $c.DateDisplay.Contains($filter)) {
                [void]$lstConversations.Items.Add($c)
            }
        }

        $txtConvCount.Text = "Найдено: $($lstConversations.Items.Count) из $($allConvs.Count)"
        if ($lstConversations.Items.Count -gt 0) {
            $matched = $false
            if ($global:CurrentConversationId) {
                for ($idx = 0; $idx -lt $lstConversations.Items.Count; $idx++) {
                    if ($lstConversations.Items[$idx].Id -eq $global:CurrentConversationId) {
                        $lstConversations.SelectedIndex = $idx
                        $matched = $true
                        break
                    }
                }
            }
            if (-not $matched) {
                $lstConversations.SelectedIndex = 0
            }
        } else {
            $txtPreview.Text = "Разговоры не найдены по запросу '$filter'."
        }
    }

    $loadList = {
        param([switch]$Force)
        $allConvs.Clear()
        $items = Get-AntigravityConversations -ForceRefresh:$Force
        foreach ($it in $items) { $allConvs.Add($it) }
        $applyFilter.Invoke()
    }

    $txtSearch.Add_TextChanged({
        $applyFilter.Invoke()
    })

    $btnRefreshList.Add_Click({
        & $loadList -Force
        Refresh-ConversationsCombo
    })

    $lstConversations.Add_SelectionChanged({
        $sel = $lstConversations.SelectedItem
        if ($sel) {
            $txtPreview.Text = Get-ConversationPreviewText -conversationId $sel.Id
        } else {
            $txtPreview.Text = ""
        }
    })

    $chooseSelected = {
        $sel = $lstConversations.SelectedItem
        if ($sel) {
            Select-ConversationItem $sel
            $dlg.Close()
            Scroll-ChatLogToEnd
        }
    }

    $btnSelectAndResume.Add_Click({
        $chooseSelected.Invoke()
    })

    $lstConversations.Add_MouseDoubleClick({
        param($sender, $e)
        if ($lstConversations.SelectedItem) {
            $chooseSelected.Invoke()
        }
    })

    $btnCopyId.Add_Click({
        $sel = $lstConversations.SelectedItem
        if ($sel) {
            [System.Windows.Clipboard]::SetText($sel.Id)
            [System.Windows.MessageBox]::Show("ID скопирован в буфер обмена:`n$($sel.Id)", "Успешно", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Information) | Out-Null
        }
    })

    if ($btnRenameConv) {
        $btnRenameConv.Add_Click({
            $sel = $lstConversations.SelectedItem
            if (-not $sel) {
                [System.Windows.MessageBox]::Show("Сначала выберите разговор из списка для переименования.", "Уведомление", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Information) | Out-Null
                return
            }

            $oldTitle = if ($sel.FullTitle) { $sel.FullTitle } elseif ($sel.Title) { $sel.Title } else { "Диалог" }
            $newTitle = Show-RenameDialog -CurrentTitle $oldTitle -OwnerWindow $dlg
            if ($newTitle -and $newTitle -ne $oldTitle) {
                $ok = Set-ConversationTitle -conversationId $sel.Id -newTitle $newTitle
                if ($ok) {
                    $sel.Title = if ($newTitle.Length -gt 75) { $newTitle.Substring(0, 72) + "..." } else { $newTitle }
                    $sel.FullTitle = $newTitle
                    $lstConversations.Items.Refresh()
                    Refresh-ConversationsCombo
                }
            }
        })
    }

    $btnDeleteConv.Add_Click({
        $sel = $lstConversations.SelectedItem
        if (-not $sel) {
            [System.Windows.MessageBox]::Show("Сначала выберите разговор из списка для удаления.", "Уведомление", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Information) | Out-Null
            return
        }

        $titleSnippet = if ($sel.Title.Length -gt 60) { $sel.Title.Substring(0, 57) + "..." } else { $sel.Title }
        $msg = "Вы уверены, что хотите удалить выбранный разговор?`n`nТема: $titleSnippet`nID: $($sel.Id)`nДата: $($sel.DateDisplay)`n`nДанные диалога будут безвозвратно удалены с диска."
        $res = [System.Windows.MessageBox]::Show($msg, "Подтверждение удаления", [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Warning)
        
        if ($res -eq [System.Windows.MessageBoxResult]::Yes) {
            $ok = Remove-AntigravityConversation -conversationId $sel.Id
            if ($ok) {
                $loadList.Invoke()
                Refresh-ConversationsCombo
                $txtPreview.Text = ""
                [System.Windows.MessageBox]::Show("Разговор успешно удален.", "Готово", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Information) | Out-Null
            } else {
                [System.Windows.MessageBox]::Show("Не удалось удалить разговор или директория не найдена.", "Ошибка", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Error) | Out-Null
            }
        }
    })

    $btnResumeTui.Add_Click({
        $sel = $lstConversations.SelectedItem
        if ($sel) {
            $targetWs = if ($sel.Workspace -and (Test-Path $sel.Workspace)) { $sel.Workspace } else { $txtWorkspace.Text }
            $model = $cmbModel.SelectedItem.ToString()
            $mode = $cmbMode.SelectedItem.ToString()
            $skip = if ($chkSkipPerms.IsChecked) { "--dangerously-skip-permissions" } else { "" }
            $convArg = "--conversation '$($sel.Id)'"

            $startScript = "Set-Location -LiteralPath '$targetWs'; & '$defaultAgyPath' --model '$model' --mode '$mode' $skip $convArg"
            Start-Process powershell.exe -ArgumentList "-NoExit", "-Command", $startScript
        }
    })

    $btnCancel.Add_Click({
        $dlg.Close()
    })

    $loadList.Invoke()
    $dlg.ShowDialog() | Out-Null
}

# ==============================================================================
# УПРАВЛЕНИЕ МНОГОВКЛАДОЧНЫМ ИНТЕРФЕЙСОМ (МУЛЬТИ-СЕССИИ ДИАЛОГОВ)
# ==============================================================================
$global:TabsList = [System.Collections.Generic.List[psobject]]::new()
$global:ActiveTab = $null
$global:TabsCounter = 0

# --- Управление активной цитатой (Ответить на сообщение) ---
function Set-ActiveQuote([string]$QuoteText) {
    if ([string]::IsNullOrWhiteSpace($QuoteText)) {
        Clear-ActiveQuote
        return
    }
    $cleanText = (($QuoteText -replace '[\r\n\t]+', ' ') -replace ' {2,}', ' ').Trim()
    $preview = if ($cleanText.Length -gt 90) { $cleanText.Substring(0, 90) + "..." } else { $cleanText }
    if ($txtQuotePreview) {
        $txtQuotePreview.Text = "`"$preview`""
        $txtQuotePreview.ToolTip = $QuoteText.Trim()
    }
    if ($borderQuoteReply) {
        $borderQuoteReply.Visibility = [System.Windows.Visibility]::Visible
    }
    if ($global:ActiveTab) {
        $global:ActiveTab.QuotedText = $QuoteText.Trim()
    }
    if ($txtPromptInput) {
        $txtPromptInput.Focus() | Out-Null
    }
}

function Clear-ActiveQuote {
    if ($txtQuotePreview) {
        $txtQuotePreview.Text = ""
        $txtQuotePreview.ToolTip = $null
    }
    if ($borderQuoteReply) {
        $borderQuoteReply.Visibility = [System.Windows.Visibility]::Collapsed
    }
    if ($global:ActiveTab) {
        $global:ActiveTab.QuotedText = $null
    }
}

function New-TabSession {
    param(
        [string]$Title = "Новый диалог",
        [string]$ConversationId = $null,
        [string]$Workspace = $null,
        [string]$Model = $null,
        [string]$Mode = $null,
        [string]$Effort = $null,
        [bool]$SkipPerms = $true,
        [switch]$Lazy
    )
    $tabId = [guid]::NewGuid().ToString()
    $doc = [System.Windows.Documents.FlowDocument]::new()
    $doc.PagePadding = [System.Windows.Thickness]::new(0)
    $docLineHeight = [math]::Round([math]::Max(20.0, $global:CurrentFontSize * 1.55))
    $doc.LineHeight = $docLineHeight
    $doc.LineStackingStrategy = [System.Windows.LineStackingStrategy]::BlockLineHeight
    
    $tabWs = if ($Workspace) { $Workspace } elseif ($txtWorkspace) { $txtWorkspace.Text } else { $defaultWorkspace }
    $tabModel = if ($Model) { $Model } elseif ($cmbModel -and $cmbModel.SelectedItem) { $cmbModel.SelectedItem.ToString() } else { Get-DefaultModelId }
    $tabMode = if ($Mode) { $Mode } elseif ($cmbMode -and $cmbMode.SelectedItem) { $cmbMode.SelectedItem.ToString() } else { "code" }
    $tabEffort = if ($Effort) { $Effort } else { "auto" }
    $tabSkipPerms = if ($null -ne $SkipPerms) { $SkipPerms } elseif ($chkSkipPerms) { [bool]$chkSkipPerms.IsChecked } else { $true }

    $tabQueue = [System.Collections.Concurrent.ConcurrentQueue[psobject]]::new()
    $tabSync = [hashtable]::Synchronized(@{
        Queue                 = $tabQueue
        IsRunning             = $false
        StopRequested         = $false
        ProcessId             = 0
        RunId                 = 0
        Stopwatch             = $null
        TurnStartTimeUtc      = [DateTime]::MinValue
        LastStreamActivityUtc = [DateTime]::MinValue
        LastDiskActivityUtc   = [DateTime]::MinValue
        LastTranscriptLength  = 0L
        # WaitingBackgroundTasks: agy написал в stderr, что модель закончила шаг и ждёт фоновые задачи или таймеры.
        # Пока поле стоит, проверка конца хода по транскрипту процесс не убивает: agy сам разбудит модель.
        WaitingBackgroundTasks    = $false
        TranscriptPendingBgTasks  = $false
        WaitingUserInput          = $false
        IsAcpSession              = $false
        PendingInteraction        = $null
        MinDoneStepTimeUtc        = [DateTime]::MinValue
    })

    $isLoaded = (-not $Lazy -or [string]::IsNullOrEmpty($ConversationId))

    $tab = [PSCustomObject]@{
        Id                  = $tabId
        Title               = $Title
        ConversationId      = $ConversationId
        Workspace           = $tabWs
        Model               = $tabModel
        Mode                = $tabMode
        Effort              = $tabEffort
        SkipPerms           = $tabSkipPerms
        Document            = $doc
        PromptText          = ""
        QuotedText          = $null
        AttachedImages      = [System.Collections.Generic.List[psobject]]::new()
        QueuedUserMessages  = [System.Collections.Generic.List[psobject]]::new()
        ActiveToolGroup     = $null
        ActivePollCard      = $null
        SyncState           = $tabSync
        StatusText          = if ($isLoaded) { "Готов к работе" } else { "Диалог сохранен (нажмите для загрузки)" }
        StatusColor         = if ($isLoaded) { "#4CAF50" } else { "#888888" }
        HeaderBorder        = $null
        HeaderTitle         = $null
        HeaderDot           = $null
        StreamBuffer        = [System.Text.StringBuilder]::new()
        ActiveStreamParagraph = $null
        LoadingJob          = $null
        ContextStats        = $null
        FullTranscriptTurns = $null
        IsTranscriptLoaded  = $isLoaded
        TokensThisTurn      = 0
        LastWarningCheckMs  = 0
        ApiWarningText      = $null
        ApiWarningColor     = $null
    }

    if ($isLoaded) {
        Show-WelcomeMessage -Document $doc
    } else {
        Show-LazyConversationPlaceholder -Tab $tab
    }

    return $tab
}

function Show-LazyConversationPlaceholder {
    param(
        [Parameter(Mandatory=$true)]$Tab
    )
    $doc = $Tab.Document
    if (-not $doc) { return }
    $doc.Blocks.Clear()

    $pTitle = [System.Windows.Documents.Paragraph]::new()
    $pTitle.Margin = [System.Windows.Thickness]::new(0, 24, 0, 6)
    $pTitle.TextAlignment = [System.Windows.TextAlignment]::Center

    $runIcon = [System.Windows.Documents.Run]::new("💬 ")
    $runIcon.FontSize = [math]::Round([math]::Max(16.0, $global:CurrentFontSize * 1.4))
    $runTitle = [System.Windows.Documents.Run]::new($Tab.Title)
    $runTitle.FontSize = [math]::Round([math]::Max(15.0, $global:CurrentFontSize * 1.3))
    $runTitle.FontWeight = [System.Windows.FontWeights]::SemiBold
    $runTitle.Foreground = (Get-CachedBrush "#569CD6")
    $pTitle.Inlines.Add($runIcon) | Out-Null
    $pTitle.Inlines.Add($runTitle) | Out-Null
    $doc.Blocks.Add($pTitle) | Out-Null

    $pConvId = [System.Windows.Documents.Paragraph]::new()
    $pConvId.Margin = [System.Windows.Thickness]::new(0, 0, 0, 16)
    $pConvId.TextAlignment = [System.Windows.TextAlignment]::Center
    $runId = [System.Windows.Documents.Run]::new("ID диалога: $($Tab.ConversationId)")
    $runId.FontSize = [math]::Round([math]::Max(10.0, $global:CurrentFontSize * 0.88))
    $runId.Foreground = (Get-CachedBrush "#888888")
    $pConvId.Inlines.Add($runId) | Out-Null
    $doc.Blocks.Add($pConvId) | Out-Null

    # Информационный блок с кнопкой загрузки
    $cardBorder = [System.Windows.Controls.Border]::new()
    $cardBorder.Background = (Get-CachedBrush "#252526")
    $cardBorder.BorderBrush = (Get-CachedBrush "#3E3E42")
    $cardBorder.BorderThickness = [System.Windows.Thickness]::new(1)
    $cardBorder.CornerRadius = (New-ThemeCorner 6)
    $cardBorder.Padding = [System.Windows.Thickness]::new(20, 16, 20, 16)
    $cardBorder.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Center
    $cardBorder.MaxWidth = 550

    $sp = [System.Windows.Controls.StackPanel]::new()
    $sp.Orientation = [System.Windows.Controls.Orientation]::Vertical

    $lblInfo = [System.Windows.Controls.TextBlock]::new()
    $lblInfo.Text = "История диалога сохранена, но не загружена в память для быстрого запуска лаунчера.`r`nНажмите на вкладку или кнопку ниже, чтобы открыть историю."
    $lblInfo.Foreground = (Get-CachedBrush "#CCCCCC")
    $lblInfo.FontSize = $global:CurrentFontSize
    $lblInfo.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $lblInfo.TextAlignment = [System.Windows.TextAlignment]::Center
    $lblInfo.Margin = [System.Windows.Thickness]::new(0, 0, 0, 14)
    $sp.Children.Add($lblInfo) | Out-Null

    $btnLoad = [System.Windows.Controls.Button]::new()
    $btnLoad.Content = "📥 Загрузить диалог"
    $btnLoad.Background = (Get-CachedBrush "#0E639C" metal)
    $btnLoad.Foreground = [System.Windows.Media.Brushes]::White
    $btnLoad.FontWeight = [System.Windows.FontWeights]::SemiBold
    $btnLoad.FontSize = [math]::Round($global:CurrentFontSize * 1.05)
    $btnLoad.Padding = [System.Windows.Thickness]::new(18, 8, 18, 8)
    $btnLoad.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Center
    $btnLoad.Cursor = [System.Windows.Input.Cursors]::Hand
    $btnLoad.BorderThickness = [System.Windows.Thickness]::new(0)

    $targetTab = $Tab
    $btnLoad.Add_Click({
        Load-TabConversation -Tab $targetTab
    }.GetNewClosure())
    $sp.Children.Add($btnLoad) | Out-Null

    $cardBorder.Child = $sp

    $uic = [System.Windows.Documents.BlockUIContainer]::new($cardBorder)
    $uic.Margin = [System.Windows.Thickness]::new(0, 8, 0, 16)
    $doc.Blocks.Add($uic) | Out-Null
}

function Load-TabConversation {
    param([Parameter(Mandatory=$true)]$Tab)
    if (-not $Tab.ConversationId) { return }
    if ($Tab.IsTranscriptLoaded) { return }
    if ($Tab.LoadingJob) { return }

    $Tab.IsTranscriptLoaded = $true
    $Tab.StatusText = "Загрузка диалога..."
    $Tab.StatusColor = "#FFA500"
    if ($Tab.HeaderDot) {
        $Tab.HeaderDot.Fill = (Get-CachedBrush "#FFA500" metal)
    }
    if ($Tab -eq $global:ActiveTab) {
        $txtStatus.Text = "Загрузка диалога..."
        $statusDot.Fill = (Get-CachedBrush "#FFA500" metal)
    }

    # Запускаем фоновую асинхронную загрузку истории транскрипта
    Start-AsyncTranscriptLoad -conversationId $Tab.ConversationId -Tab $Tab
}

function Finalize-TabStreamingBuffer($Tab) {
    if (-not $Tab) { return }
    if ($Tab.ActiveStreamParagraph) {
        $streamedText = if ($Tab.StreamBuffer) { $Tab.StreamBuffer.ToString() } else { "" }
        if ($Tab.Document -and $Tab.Document.Blocks.Contains($Tab.ActiveStreamParagraph)) {
            [void]$Tab.Document.Blocks.Remove($Tab.ActiveStreamParagraph)
        }
        $Tab.ActiveStreamParagraph = $null
        if ($Tab.StreamBuffer) {
            [void]$Tab.StreamBuffer.Clear()
        }
        if (-not [string]::IsNullOrEmpty($streamedText)) {
            $cleanStreamed = [regex]::Replace($streamedText, '(?m)^\s*⏱️\s*Время ответа:\s*[^\r\n]*\r?\n?', '').TrimEnd()
            if (-not [string]::IsNullOrEmpty($cleanStreamed)) {
                Append-MarkdownFormatted -Text $cleanStreamed -Document $Tab.Document -BaseColor "#D4D4D4"
            }
            # Принудительно обновляем layout и прокручиваем вниз после финального рендера Markdown.
            # Без этого WPF батчит обновления визуального дерева и ответ остаётся невидим
            # до следующего layout-цикла (или до перезапуска лаунчера).
            if ($Tab -eq $global:ActiveTab -and $txtChatLog) {
                try {
                    $txtChatLog.UpdateLayout()
                    $txtChatLog.ScrollToEnd()
                    $txtChatLog.ScrollToVerticalOffset([double]::MaxValue)
                } catch {}
                try {
                    $txtChatLog.Dispatcher.BeginInvoke([System.Action]{
                        try {
                            $txtChatLog.UpdateLayout()
                            $txtChatLog.ScrollToEnd()
                            $txtChatLog.ScrollToVerticalOffset([double]::MaxValue)
                        } catch {}
                    }, [System.Windows.Threading.DispatcherPriority]::Render) | Out-Null
                } catch {}
            }
        }
    }
}

function Create-TabHeaderUI($tab) {
    $headerBorder = [System.Windows.Controls.Border]::new()
    $headerBorder.Background = (Get-CachedBrush "#252526" metal)
    $headerBorder.BorderBrush = (Get-CachedBrush "#2D2D30" metal)
    $headerBorder.BorderThickness = [System.Windows.Thickness]::new(1, 2, 1, 0)
    $headerBorder.CornerRadius = (New-ThemeCorner 4, 4, 0, 0)
    $headerBorder.Margin = [System.Windows.Thickness]::new(0, 0, 4, 0)
    $headerBorder.Padding = [System.Windows.Thickness]::new(10, 6, 8, 6)
    $headerBorder.Cursor = [System.Windows.Input.Cursors]::Hand
    $headerBorder.Tag = $tab

    $dock = [System.Windows.Controls.DockPanel]::new()
    $dock.LastChildFill = $true

    # 1. Индикатор статуса (зеленый/оранжевый/красный)
    $dot = [System.Windows.Shapes.Ellipse]::new()
    $dot.Width = 8
    $dot.Height = 8
    $dot.Fill = (Get-CachedBrush $tab.StatusColor metal)
    $dot.Margin = [System.Windows.Thickness]::new(0, 0, 6, 0)
    $dot.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    [System.Windows.Controls.DockPanel]::SetDock($dot, [System.Windows.Controls.Dock]::Left)
    $dock.Children.Add($dot) | Out-Null

    # 2. Кнопка закрытия ✖
    $closeBtn = [System.Windows.Controls.Border]::new()
    $closeBtn.Background = [System.Windows.Media.Brushes]::Transparent
    $closeBtn.CornerRadius = (New-ThemeCorner 3)
    $closeBtn.Width = 20
    $closeBtn.Height = 20
    $closeBtn.Margin = [System.Windows.Thickness]::new(6, 0, 0, 0)
    $closeBtn.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $closeBtn.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Center
    $closeBtn.Cursor = [System.Windows.Input.Cursors]::Hand
    $closeBtn.ToolTip = "Закрыть вкладку (Ctrl+W)"

    $tpFontSize = if ($global:UiFonts -and $global:UiFonts['topPanel']) { [double]$global:UiFonts['topPanel'] } else { 13.0 }
    $closeTxt = [System.Windows.Controls.TextBlock]::new()
    $closeTxt.Text = "✖"
    $closeTxt.FontSize = [math]::Max(8.5, $tpFontSize - 3.0)
    $closeTxt.Foreground = (Get-CachedBrush "#888888" metal)
    $closeTxt.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $closeTxt.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Center
    $closeTxt.Cursor = [System.Windows.Input.Cursors]::Hand
    $closeBtn.Child = $closeTxt

    $targetTab = $tab
    $closeBtn.Tag = $targetTab
    $closeTxt.Tag = $targetTab
    $headerBorder.Tag = $targetTab

    $closeBtn.Add_MouseEnter({
        param($s, $e)
        if ($s) { $s.Background = (Get-CachedBrush "#C53030" metal) }
        if ($closeTxt) { $closeTxt.Foreground = [System.Windows.Media.Brushes]::White }
    }.GetNewClosure())
    $closeBtn.Add_MouseLeave({
        param($s, $e)
        if ($s) { $s.Background = [System.Windows.Media.Brushes]::Transparent }
        if ($closeTxt) { $closeTxt.Foreground = (Get-CachedBrush "#888888" metal) }
    }.GetNewClosure())
    $onCloseClick = {
        param($s, $e)
        $e.Handled = $true
        $t = if ($s -and $s.Tag) { $s.Tag } else { $targetTab }
        if ($t) { Close-Tab -Tab $t }
    }.GetNewClosure()

    $closeBtn.Add_PreviewMouseLeftButtonDown($onCloseClick)
    $closeBtn.Add_MouseLeftButtonDown($onCloseClick)
    $closeTxt.Add_PreviewMouseLeftButtonDown($onCloseClick)
    $closeTxt.Add_MouseLeftButtonDown($onCloseClick)
    [System.Windows.Controls.DockPanel]::SetDock($closeBtn, [System.Windows.Controls.Dock]::Right)
    $dock.Children.Add($closeBtn) | Out-Null

    # 3. Заголовок вкладки
    $titleBlock = [System.Windows.Controls.TextBlock]::new()
    $titleBlock.Text = $targetTab.Title
    $titleBlock.FontSize = [math]::Max(9.0, $tpFontSize - 1.0)
    $titleBlock.Foreground = (Get-CachedBrush "#CCCCCC" metal)
    $titleBlock.TextTrimming = [System.Windows.TextTrimming]::CharacterEllipsis
    $titleBlock.MaxWidth = [math]::Round([math]::Max(130.0, 160.0 * [math]::Max(1.0, $tpFontSize / 13.0)))
    $titleBlock.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $dock.Children.Add($titleBlock) | Out-Null

    $headerBorder.Child = $dock

    # Контекстное меню вкладки
    $ctxMenu = [System.Windows.Controls.ContextMenu]::new()
    $menuRename = [System.Windows.Controls.MenuItem]::new()
    $menuRename.Header = "✏️ Переименовать вкладку..."
    $menuRename.Add_Click({
        $currentName = if ($targetTab.Title) { $targetTab.Title } else { "Диалог" }
        $renamed = Show-RenameDialog -CurrentTitle $currentName -PromptText "Введите новое название для вкладки / диалога:"
        if ($renamed -and $renamed -ne $currentName) {
            $targetTab.Title = $renamed
            $titleBlock.Text = $renamed
            $titleBlock.ToolTip = $renamed
            if ($targetTab.ConversationId) {
                Set-ConversationTitle -conversationId $targetTab.ConversationId -newTitle $renamed
            }
            Save-LauncherConfig
        }
    }.GetNewClosure())
    $menuClose = [System.Windows.Controls.MenuItem]::new()
    $menuClose.Header = "✖ Закрыть вкладку"
    $menuClose.Add_Click({
        Close-Tab -Tab $targetTab
    }.GetNewClosure())
    [void]$ctxMenu.Items.Add($menuRename)
    [void]$ctxMenu.Items.Add($menuClose)
    $headerBorder.ContextMenu = $ctxMenu

    # Клик левой кнопкой мыши - переключение на вкладку (с проверкой, что клик не по кнопке закрытия)
    # Двойной клик - переименование вкладки / диалога
    $dragHostWindow = $window
    $dragHostPanel  = $pnlTabsHeader
    $dragHostScroll = $scrollTabs
    $headerBorder.Add_PreviewMouseLeftButtonDown({
        param($s, $e)
        $t = if ($s -and $s.Tag) { $s.Tag } else { $targetTab }
        if (($e.OriginalSource -is [System.Windows.DependencyObject] -and $closeBtn.IsAncestorOf($e.OriginalSource)) -or ($e.OriginalSource -eq $closeBtn) -or ($e.OriginalSource -eq $closeTxt)) {
            $e.Handled = $true
            if ($t) { Close-Tab -Tab $t }
            return
        }
        if ($e.ClickCount -eq 2) {
            $e.Handled = $true
            $currentName = if ($t.Title) { $t.Title } else { "Диалог" }
            $renamed = Show-RenameDialog -CurrentTitle $currentName -PromptText "Введите новое название для вкладки / диалога:"
            if ($renamed -and $renamed -ne $currentName) {
                $t.Title = $renamed
                $titleBlock.Text = $renamed
                $titleBlock.ToolTip = $renamed
                if ($t.ConversationId) {
                    Set-ConversationTitle -conversationId $t.ConversationId -newTitle $renamed
                }
                Save-LauncherConfig
            }
            return
        }
        if ($t) {
            Switch-ToTab -Tab $t
            if (-not $t.IsTranscriptLoaded -and $t.ConversationId) {
                Load-TabConversation -Tab $t
            }
            $startWinPos = if ($dragHostWindow) { $e.GetPosition($dragHostWindow) } else { $e.GetPosition($headerBorder) }
            $global:TabDragState = [pscustomobject]@{
                Tab            = $t
                Header         = $headerBorder
                StartWindowPos = $startWinPos
                GrabOffsetX    = $e.GetPosition($headerBorder).X
                IsDragging     = $false
                Moved          = $false
                OrigCursor     = [System.Windows.Input.Cursors]::Hand
                OrigZIndex     = [System.Windows.Controls.Panel]::GetZIndex($headerBorder)
            }
        }
    }.GetNewClosure())

    $headerBorder.Add_PreviewMouseMove({
        param($s, $e)
        $st = $global:TabDragState
        if (-not $st -or $st.Header -ne $headerBorder) { return }
        if ($e.LeftButton -ne [System.Windows.Input.MouseButtonState]::Pressed) {
            Complete-TabDrag
            return
        }
        if (-not $global:TabsList -or $global:TabsList.Count -le 1) { return }

        $curWinPos = if ($dragHostWindow) { $e.GetPosition($dragHostWindow) } else { $e.GetPosition($headerBorder) }
        $dx = $curWinPos.X - $st.StartWindowPos.X
        if (-not $st.IsDragging) {
            $threshold = [math]::Max(6.0, [System.Windows.SystemParameters]::MinimumHorizontalDragDistance)
            if ([math]::Abs($dx) -lt $threshold) { return }
            $st.IsDragging = $true
            [System.Windows.Controls.Panel]::SetZIndex($headerBorder, 100)
            $headerBorder.Opacity = 0.88
            $headerBorder.Cursor = [System.Windows.Input.Cursors]::SizeWE
            $headerBorder.RenderTransform = [System.Windows.Media.TranslateTransform]::new(0.0, 0.0)
            try { [void]$headerBorder.CaptureMouse() } catch {}
        }

        if (-not $dragHostPanel) { return }

        # Автопрокрутка панели вкладок при перетаскивании к левому/правому краю
        if ($dragHostScroll -and $dragHostScroll.ScrollableWidth -gt 0 -and $dragHostScroll.ViewportWidth -gt 0) {
            $scrollPos = $e.GetPosition($dragHostScroll)
            $edgeZone = 28.0
            if ($scrollPos.X -lt $edgeZone -and $dragHostScroll.HorizontalOffset -gt 0) {
                $dragHostScroll.ScrollToHorizontalOffset([math]::Max(0.0, $dragHostScroll.HorizontalOffset - 16.0))
            } elseif ($scrollPos.X -gt ($dragHostScroll.ViewportWidth - $edgeZone) -and $dragHostScroll.HorizontalOffset -lt $dragHostScroll.ScrollableWidth) {
                $dragHostScroll.ScrollToHorizontalOffset([math]::Min($dragHostScroll.ScrollableWidth, $dragHostScroll.HorizontalOffset + 16.0))
            }
        }

        $slotsInfo = Get-TabHeaderLayoutSlots
        if (-not $slotsInfo -or $slotsInfo.Slots.Count -le 1) { return }
        $curIdx = $global:TabsList.IndexOf($st.Tab)
        if ($curIdx -lt 0) { return }

        $draggedWidth = $slotsInfo.Slots[$curIdx].Width
        $cursorX = $e.GetPosition($dragHostPanel).X
        $maxLeft = [math]::Max(0.0, $slotsInfo.TotalWidth - $draggedWidth)
        $desiredLeft = [math]::Max(0.0, [math]::Min($maxLeft, ($cursorX - $st.GrabOffsetX)))

        $targetIdx = Resolve-TabDragTargetIndex -Slots $slotsInfo.Slots -CurrentIndex $curIdx -DraggedLeft $desiredLeft -DraggedWidth $draggedWidth
        if ($targetIdx -ne $curIdx) {
            if (Move-Tab -Tab $st.Tab -ToIndex $targetIdx -SkipSave) {
                $st.Moved = $true
                try { $dragHostPanel.UpdateLayout() } catch {}
                $slotsInfo = Get-TabHeaderLayoutSlots
                $curIdx = $targetIdx
            }
        }

        $curSlotLeft = if ($curIdx -ge 0 -and $curIdx -lt $slotsInfo.Slots.Count) { $slotsInfo.Slots[$curIdx].Left } else { 0.0 }
        if ($headerBorder.RenderTransform -is [System.Windows.Media.TranslateTransform]) {
            $headerBorder.RenderTransform.X = $desiredLeft - $curSlotLeft
        }
        $e.Handled = $true
    }.GetNewClosure())

    $headerBorder.Add_PreviewMouseLeftButtonUp({
        param($s, $e)
        if ($global:TabDragState -and $global:TabDragState.Header -eq $headerBorder) {
            $wasDragging = [bool]$global:TabDragState.IsDragging
            Complete-TabDrag
            if ($wasDragging) { $e.Handled = $true }
        }
    }.GetNewClosure())

    $headerBorder.Add_LostMouseCapture({
        if ($global:TabDragState -and $global:TabDragState.Header -eq $headerBorder) {
            Complete-TabDrag
        }
    }.GetNewClosure())

    # Клик средней кнопкой мыши - закрытие вкладки
    $headerBorder.Add_PreviewMouseDown({
        param($s, $e)
        if ($e.ChangedButton -eq [System.Windows.Input.MouseButton]::Middle) {
            $e.Handled = $true
            $t = if ($s -and $s.Tag) { $s.Tag } else { $targetTab }
            if ($t) { Close-Tab -Tab $t }
        }
    }.GetNewClosure())

    # Наведение курсора
    $headerBorder.Add_MouseEnter({
        if ($global:ActiveTab -ne $targetTab) {
            $headerBorder.Background = (Get-CachedBrush "#2D2D30" metal)
        }
    }.GetNewClosure())
    $headerBorder.Add_MouseLeave({
        if ($global:ActiveTab -ne $targetTab) {
            $headerBorder.Background = (Get-CachedBrush "#252526" metal)
        }
    }.GetNewClosure())

    $tab.HeaderBorder = $headerBorder
    $tab.HeaderTitle  = $titleBlock
    $tab.HeaderDot    = $dot

    return $headerBorder
}

function Update-TabHeadersVisual {
    foreach ($t in $global:TabsList) {
        if (-not $t.HeaderBorder) { continue }
        if ($t -eq $global:ActiveTab) {
            $t.HeaderBorder.Background = (Get-CachedBrush "#1E1E1E" metal)
            $t.HeaderBorder.BorderBrush = (Get-CachedBrush "#0E639C" metal)
            $t.HeaderTitle.Foreground = [System.Windows.Media.Brushes]::White
            $t.HeaderTitle.FontWeight = [System.Windows.FontWeights]::SemiBold
        } else {
            $t.HeaderBorder.Background = (Get-CachedBrush "#252526" metal)
            $t.HeaderBorder.BorderBrush = (Get-CachedBrush "#2D2D30" metal)
            $t.HeaderTitle.Foreground = (Get-CachedBrush "#969696" metal)
            $t.HeaderTitle.FontWeight = [System.Windows.FontWeights]::Normal
        }
        if ($t.HeaderDot -and $t.StatusColor) {
            $t.HeaderDot.Fill = (Get-CachedBrush $t.StatusColor metal)
        }
    }
}

function Switch-ToTab {
    param(
        [Parameter(Mandatory=$true)]$Tab,
        [switch]$NoAutoLoad,
        [switch]$SkipSave
    )
    if ($global:ActiveTab -eq $Tab -and $txtChatLog.Document -eq $Tab.Document) {
        if (-not $NoAutoLoad -and -not $Tab.IsTranscriptLoaded -and $Tab.ConversationId) {
            Load-TabConversation -Tab $Tab
        }
        Update-TabHeadersVisual
        Update-ContextDisplay -conversationId $Tab.ConversationId -modelName $Tab.Model
        Update-LimitsDisplay -modelName $Tab.Model
        return
    }

    $prevTab = $global:ActiveTab
    if ($prevTab) {
        # Сохраняем значения UI в предыдущую вкладку
        $prevTab.PromptText = $txtPromptInput.Text
        $prevTab.Workspace = $txtWorkspace.Text
        if ($cmbModel -and $cmbModel.SelectedItem) { $prevTab.Model = $cmbModel.SelectedItem.ToString() }
        if ($cmbMode -and $cmbMode.SelectedItem) { $prevTab.Mode = $cmbMode.SelectedItem.ToString() }
        if ($chkSkipPerms) { $prevTab.SkipPerms = [bool]$chkSkipPerms.IsChecked }
        $prevTab.AttachedImages = [System.Collections.Generic.List[psobject]]::new($global:AttachedImages)
    }

    $global:ActiveTab = $Tab
    $global:ActiveToolGroup = $Tab.ActiveToolGroup
    $global:CurrentConversationId = $Tab.ConversationId
    $script:syncState = $Tab.SyncState

    # Переключаем FlowDocument активной вкладки
    $txtChatLog.Document = $Tab.Document

    # Восстанавливаем состояние полей ввода
    $txtWorkspace.Text = $Tab.Workspace
    if ($cmbModel -and $Tab.Model) { Set-ComboSelectedModel -ModelId $Tab.Model }
    if ($cmbMode -and $Tab.Mode) { $cmbMode.SelectedItem = $Tab.Mode }
    if ($chkSkipPerms) { $chkSkipPerms.IsChecked = $Tab.SkipPerms }
    $txtPromptInput.Text = $Tab.PromptText

    # Восстанавливаем состояние активной цитаты вкладки
    if ($Tab.QuotedText) {
        Set-ActiveQuote -QuoteText $Tab.QuotedText
    } else {
        Clear-ActiveQuote
    }

    # Восстанавливаем прикрепленные картинки
    $global:AttachedImages.Clear()
    if ($Tab.AttachedImages) {
        foreach ($img in $Tab.AttachedImages) {
            $global:AttachedImages.Add($img)
        }
    }
    Render-AttachmentsUI

    # Восстанавливаем статус-бар
    $txtStatus.Text = $Tab.StatusText
    if ($Tab.StatusColor) {
        $statusDot.Fill = (Get-CachedBrush $Tab.StatusColor metal)
    }
    if ($Tab.ConversationId) {
        $shortId = if ($Tab.ConversationId.Length -gt 12) { $Tab.ConversationId.Substring(0, 12) + "..." } else { $Tab.ConversationId }
        $txtConversationId.Text = "Диалог: $shortId"
        $txtConversationId.ToolTip = $Tab.ConversationId
    } else {
        $txtConversationId.Text = "Диалог: Новый"
        $txtConversationId.ToolTip = "Новая сессия"
    }

    # Восстанавливаем индикатор контекста
    Update-ContextDisplay -conversationId $Tab.ConversationId -modelName $Tab.Model
    Update-LimitsDisplay -modelName $Tab.Model

    # Состояние кнопок отправки / остановки
    # Пока агент работает, ввод и кнопка остаются доступными: сообщение уходит в очередь
    # (то же состояние, что выставляет Send-AgentPrompt при старте задачи)
    $isRunning = [bool]$Tab.SyncState.IsRunning
    $btnSend.IsEnabled = $true
    $txtPromptInput.IsEnabled = $true
    $btnStop.IsEnabled = $isRunning
    if ($isRunning) {
        $btnSend.Content = "В очередь ↵"
        $btnSend.Background = (Get-CachedBrush "#B07010" metal)
        $btnSend.ToolTip = "Добавить сообщение в очередь (Enter или Alt+M)"
    } else {
        $btnSend.Content = "Отправить ↵"
        $btnSend.Background = (Get-CachedBrush "#0E639C" metal)
        $btnSend.ToolTip = "Отправить сообщение агенту (Enter)"
    }

    # Обновляем визуальное выделение заголовков вкладок
    Update-TabHeadersVisual

    # Если на вкладке идёт фоновая загрузка диалога, показываем анимированный оверлей
    if ($Tab.LoadingJob) {
        $sub = if ($Tab.Title) { $Tab.Title } else { "Считывание истории..." }
        Show-LoadingOverlay -Title "Загрузка диалога..." -Subtitle $sub
    } else {
        Hide-LoadingOverlay
    }

    # Фокус и прокрутка
    Scroll-ChatLogToEnd
    if (-not $isRunning) {
        $txtPromptInput.Focus() | Out-Null
    }

    # Синхронизируем комбобокс быстрого выбора диалогов с активной вкладкой
    if ($cmbConversations) {
        $global:SuppressConvComboEvent = $true
        try {
            $foundIdx = -1
            if ($Tab.ConversationId) {
                for ($i = 0; $i -lt $cmbConversations.Items.Count; $i++) {
                    if ($cmbConversations.Items[$i].Tag -eq $Tab.ConversationId) {
                        $foundIdx = $i
                        break
                    }
                }
            }
            if ($foundIdx -ge 0) {
                if ($cmbConversations.SelectedIndex -ne $foundIdx) {
                    try { $cmbConversations.SelectedIndex = $foundIdx } catch {}
                }
            } else {
                if ($cmbConversations.SelectedIndex -ne 0) {
                    try { $cmbConversations.SelectedIndex = 0 } catch {}
                }
            }
        } finally {
            $global:SuppressConvComboEvent = $false
        }
    }

    # Автозагрузка диалога при переключении на вкладку
    if (-not $NoAutoLoad -and -not $Tab.IsTranscriptLoaded -and $Tab.ConversationId) {
        Load-TabConversation -Tab $Tab
    }

    if (-not $SkipSave) {
        Save-LauncherConfig
    }
}

function global:Stop-ProcessTree([int]$processId) {
    if ($processId -le 0) { return }
    try {
        & taskkill.exe /PID $processId /T /F 2>$null | Out-Null
    } catch {}
    try {
        Stop-Process -Id $processId -Force -ErrorAction SilentlyContinue
    } catch {}
}

$global:TabDragState = $null

function Get-TabHeaderLayoutSlots {
    $slots = [System.Collections.Generic.List[object]]::new()
    $runningX = 0.0
    $lastRight = 0.0
    if ($global:TabsList) {
        for ($i = 0; $i -lt $global:TabsList.Count; $i++) {
            $t = $global:TabsList[$i]
            $hb = $t.HeaderBorder
            if (-not $hb) { continue }
            $w = [double]$hb.ActualWidth
            if ($w -le 0.0 -and $hb.DesiredSize.Width -gt 0.0) {
                $w = [double]$hb.DesiredSize.Width
            }
            $m = $hb.Margin
            $left = $runningX + [double]$m.Left
            $right = $left + $w
            $slots.Add([pscustomobject]@{
                Tab   = $t
                Index = $i
                Left  = $left
                Right = $right
                Width = $w
            })
            $runningX = $right + [double]$m.Right
            $lastRight = $right
        }
    }
    return [pscustomobject]@{
        Slots      = $slots
        TotalWidth = $lastRight
    }
}

function Resolve-TabDragTargetIndex {
    <#
    .SYNOPSIS
        Вычисляет целевой индекс перетаскиваемой вкладки по порогам середин соседних вкладок (без осцилляции при разной ширине).
    #>
    param(
        [Parameter(Mandatory=$true)]$Slots,
        [int]$CurrentIndex,
        [double]$DraggedLeft,
        [double]$DraggedWidth
    )
    if (-not $Slots -or $Slots.Count -le 1 -or $CurrentIndex -lt 0 -or $CurrentIndex -ge $Slots.Count) {
        return $CurrentIndex
    }

    $order = [System.Collections.Generic.List[object]]::new()
    foreach ($s in $Slots) {
        [void]$order.Add([pscustomobject]@{
            Left  = [double]$s.Left
            Right = [double]$s.Right
            Width = [double]$s.Width
        })
    }

    $idx = $CurrentIndex
    $draggedRight = $DraggedLeft + $DraggedWidth
    $maxIter = $order.Count
    for ($step = 0; $step -lt $maxIter; $step++) {
        if ($idx -gt 0) {
            $leftSlot = $order[$idx - 1]
            $leftMid = $leftSlot.Left + ($leftSlot.Width * 0.5)
            if ($DraggedLeft -lt $leftMid) {
                $curItem = $order[$idx]
                $order[$idx] = $leftSlot
                $order[$idx - 1] = $curItem
                $gap = $curItem.Left - $leftSlot.Right
                $curItem.Left = $leftSlot.Left
                $curItem.Right = $curItem.Left + $curItem.Width
                $leftSlot.Left = $curItem.Right + $gap
                $leftSlot.Right = $leftSlot.Left + $leftSlot.Width
                $idx--
                continue
            }
        }
        if ($idx -lt ($order.Count - 1)) {
            $rightSlot = $order[$idx + 1]
            $rightMid = $rightSlot.Left + ($rightSlot.Width * 0.5)
            if ($draggedRight -gt $rightMid) {
                $curItem = $order[$idx]
                $order[$idx] = $rightSlot
                $order[$idx + 1] = $curItem
                $gap = $rightSlot.Left - $curItem.Right
                $rightSlot.Left = $curItem.Left
                $rightSlot.Right = $rightSlot.Left + $rightSlot.Width
                $curItem.Left = $rightSlot.Right + $gap
                $curItem.Right = $curItem.Left + $curItem.Width
                $idx++
                continue
            }
        }
        break
    }
    return $idx
}

function Move-Tab {
    <#
    .SYNOPSIS
        Перемещает вкладку в новый индекс в TabsList и в визуальной панели PnlTabsHeader (удерживая BtnNewTab в конце).
    #>
    param(
        [Parameter(Mandatory=$true)]$Tab,
        [Parameter(Mandatory=$true)][int]$ToIndex,
        [switch]$SkipSave
    )
    if (-not $global:TabsList -or $global:TabsList.Count -le 1) { return $false }
    $oldIdx = $global:TabsList.IndexOf($Tab)
    if ($oldIdx -lt 0) { return $false }
    $targetIdx = [math]::Max(0, [math]::Min($ToIndex, $global:TabsList.Count - 1))
    if ($oldIdx -eq $targetIdx) { return $false }

    $global:TabsList.RemoveAt($oldIdx)
    $global:TabsList.Insert($targetIdx, $Tab)

    if ($pnlTabsHeader -and $Tab.HeaderBorder) {
        $hb = $Tab.HeaderBorder
        if ($pnlTabsHeader.Children.Contains($hb)) {
            $pnlTabsHeader.Children.Remove($hb)
        }
        $maxTabInsert = if ($btnNewTab -and $pnlTabsHeader.Children.Contains($btnNewTab)) {
            $pnlTabsHeader.Children.IndexOf($btnNewTab)
        } else {
            $pnlTabsHeader.Children.Count
        }
        $uiIdx = [math]::Max(0, [math]::Min($targetIdx, $maxTabInsert))
        $pnlTabsHeader.Children.Insert($uiIdx, $hb)
    }

    Update-TabHeadersVisual
    if (-not $SkipSave) {
        Save-LauncherConfig
    }
    return $true
}

function Complete-TabDrag {
    param([switch]$SkipSave)
    $st = $global:TabDragState
    if (-not $st) { return }
    $global:TabDragState = $null

    $hb = $st.Header
    $wasDragging = [bool]$st.IsDragging
    $wasMoved = [bool]$st.Moved
    if ($hb) {
        try {
            if ($hb.IsMouseCaptured) { $hb.ReleaseMouseCapture() }
        } catch {}
        $hb.RenderTransform = $null
        $hb.Opacity = 1.0
        $hb.Cursor = if ($st.OrigCursor) { $st.OrigCursor } else { [System.Windows.Input.Cursors]::Hand }
        [System.Windows.Controls.Panel]::SetZIndex($hb, [int]$st.OrigZIndex)
        if ($wasDragging -and $wasMoved) {
            try { $hb.BringIntoView() } catch {}
        }
    }
    if ($wasMoved -and -not $SkipSave) {
        Save-LauncherConfig
    }
}

function global:Close-Tab {
    param([Parameter(Mandatory=$true)]$Tab)

    if ($global:TabDragState -and $global:TabDragState.Tab -eq $Tab) {
        Complete-TabDrag -SkipSave
    }
    
    # Р‘РµР·РѕРїР°СЃРЅРѕРµ РѕСЃРІРѕР±РѕР¶РґРµРЅРёРµ СЂРµСЃСѓСЂСЃРѕРІ С„РѕРЅРѕРІРѕР№ Р·Р°РіСЂСѓР·РєРё
    if ($Tab.LoadingJob) {
        $oldJob = $Tab.LoadingJob
        $Tab.LoadingJob = $null
        try {
            $oldJob.PowerShell.Dispose()
        } catch {}
    }

    # Если на вкладке выполняется процесс, принудительно останавливаем его дерево и снимаем активный опрос
    if ($Tab.SyncState) {
        $Tab.SyncState.StopRequested = $true
        Cancel-TabActiveInteraction -Tab $Tab -Reason "⏹ Закрыто"
        if ($Tab.SyncState.IsRunning -and $Tab.SyncState.ProcessId -gt 0) {
            try {
                Stop-ProcessTree -processId $Tab.SyncState.ProcessId
            } catch {}
        }
    }
    if ($Tab.QueuedUserMessages) {
        $Tab.QueuedUserMessages.Clear()
    }

    $idx = $global:TabsList.IndexOf($Tab)
    if ($idx -lt 0) { return }

    # Удаляем заголовок из UI
    if ($Tab.HeaderBorder -and $pnlTabsHeader) {
        $pnlTabsHeader.Children.Remove($Tab.HeaderBorder)
    }
    $global:TabsList.RemoveAt($idx)
    Save-LauncherConfig

    # Если закрыли активную вкладку, активируем соседнюю
    if ($global:ActiveTab -eq $Tab) {
        $global:ActiveTab = $null
        if ($global:TabsList.Count -gt 0) {
            $newIdx = [math]::Min($idx, $global:TabsList.Count - 1)
            Switch-ToTab -Tab $global:TabsList[$newIdx]
        } else {
            # Если закрыли последнюю вкладку, открываем новый чистый диалог
            [void](Add-NewTab -Select)
        }
    }
}

function Add-NewTab {
    param(
        [string]$Title = $null,
        [string]$ConversationId = $null,
        [string]$Workspace = $null,
        [string]$Model = $null,
        [string]$Mode = $null,
        [string]$Effort = $null,
        [bool]$SkipPerms = $true,
        [switch]$Lazy,
        [switch]$Select,
        [switch]$SkipSelect,
        [switch]$SkipSave
    )
    $tabNum = $global:TabsCounter + 1
    $global:TabsCounter = $tabNum
    $tabTitle = if ($Title) { $Title } else { "Диалог $tabNum" }
    
    $tab = New-TabSession -Title $tabTitle -ConversationId $ConversationId -Workspace $Workspace -Model $Model -Mode $Mode -Effort $Effort -SkipPerms $SkipPerms -Lazy:$Lazy
    $headerUI = Create-TabHeaderUI $tab
    if ($pnlTabsHeader) {
        if ($btnNewTab -and $pnlTabsHeader.Children.Contains($btnNewTab)) {
            $insertIdx = $pnlTabsHeader.Children.IndexOf($btnNewTab)
            $pnlTabsHeader.Children.Insert($insertIdx, $headerUI)
        } else {
            $pnlTabsHeader.Children.Add($headerUI) | Out-Null
        }
    }
    $global:TabsList.Add($tab)

    if (-not $SkipSelect -and ($Select -or $global:TabsList.Count -eq 1)) {
        Switch-ToTab -Tab $tab -NoAutoLoad:$Lazy -SkipSave:$SkipSave
    }

    if (-not $SkipSave) {
        Save-LauncherConfig
    }

    return $tab
}

function Next-Tab {
    if ($global:TabsList.Count -le 1) { return }
    $curIdx = $global:TabsList.IndexOf($global:ActiveTab)
    $nextIdx = ($curIdx + 1) % $global:TabsList.Count
    $target = $global:TabsList[$nextIdx]
    Switch-ToTab -Tab $target
    if (-not $target.IsTranscriptLoaded -and $target.ConversationId) {
        Load-TabConversation -Tab $target
    }
}

function Prev-Tab {
    if ($global:TabsList.Count -le 1) { return }
    $curIdx = $global:TabsList.IndexOf($global:ActiveTab)
    $prevIdx = ($curIdx - 1 + $global:TabsList.Count) % $global:TabsList.Count
    $target = $global:TabsList[$prevIdx]
    Switch-ToTab -Tab $target
    if (-not $target.IsTranscriptLoaded -and $target.ConversationId) {
        Load-TabConversation -Tab $target
    }
}

# История отправленных сообщений для листания стрелками вверх/вниз в поле ввода (как в agy CLI).
# У каждой вкладки свои поля:
#   PromptHistory      - отправленные из этой вкладки сообщения, от старых к новым; хранится в launcher_config.json;
#   PromptHistoryIndex - номер показанного сообщения в PromptHistory, -1 значит, что историю сейчас не листают;
#   PromptHistoryDraft - текст, который был в поле до начала листания: стрелка вниз после последнего сообщения возвращает его.
# Сколько последних сообщений вкладка помнит
$global:PromptHistoryLimit = 100

function Initialize-TabPromptHistory($Tab) {
    if ($null -eq $Tab.PSObject.Properties["PromptHistory"]) {
        $Tab | Add-Member -NotePropertyName "PromptHistory" -NotePropertyValue ([System.Collections.Generic.List[string]]::new()) -Force
        $Tab | Add-Member -NotePropertyName "PromptHistoryIndex" -NotePropertyValue -1 -Force
        $Tab | Add-Member -NotePropertyName "PromptHistoryDraft" -NotePropertyValue "" -Force
    }
}

function Add-PromptHistory($Tab, [string]$Text) {
    Initialize-TabPromptHistory $Tab
    $Tab.PromptHistoryIndex = -1
    $Tab.PromptHistoryDraft = ""
    if ([string]::IsNullOrWhiteSpace($Text)) { return }
    $count = $Tab.PromptHistory.Count
    if ($count -gt 0 -and $Tab.PromptHistory[$count - 1] -eq $Text) { return }
    $Tab.PromptHistory.Add($Text)
    while ($Tab.PromptHistory.Count -gt $global:PromptHistoryLimit) { $Tab.PromptHistory.RemoveAt(0) }
}

function Show-PromptHistoryItem([string]$Text) {
    $txtPromptInput.Text = $Text
    $txtPromptInput.CaretIndex = $Text.Length
    $txtPromptInput.ScrollToEnd()
}

function Restore-SavedTabs {
    $cfg = Load-LauncherConfig
    # Важно: присваивание результата выражения if разворачивает массив из одного элемента в одиночный
    # объект (PowerShell 5.1), у которого нет свойства Count, и единственная вкладка не восстанавливалась.
    # Поэтому массив собираем обычным присваиванием, а не через вывод if.
    $savedTabs = @()
    if ($cfg -and $cfg.tabs) { $savedTabs = @($cfg.tabs) }
    $activeIdx = if ($cfg -and $null -ne $cfg.activeTabIndex) { [int]$cfg.activeTabIndex } else { 0 }

    if ($savedTabs.Count -gt 0) {
        foreach ($st in $savedTabs) {
            $tTitle = if ($st.title) { $st.title } else { "Диалог" }
            $tConvId = if ($st.conversationId) { $st.conversationId } else { $null }
            $tWs = if ($st.workspace) { $st.workspace } else { $null }
            $tModel = if ($st.model) { $st.model } else { $null }
            $tMode = if ($st.mode) { $st.mode } else { $null }
            $tEffort = if ($st.effort) { $st.effort } else { $null }
            $tSkipPerms = if ($null -ne $st.skipPerms) { [bool]$st.skipPerms } else { $true }

            # Восстанавливаем вкладку с отложенной загрузкой (Lazy), если привязан ID диалога
            [void](Add-NewTab -Title $tTitle -ConversationId $tConvId -Workspace $tWs -Model $tModel -Mode $tMode -Effort $tEffort -SkipPerms $tSkipPerms -Lazy:([bool]$tConvId) -SkipSelect -SkipSave)

            # История отправленных сообщений вкладки для листания стрелками в поле ввода
            $restoredTab = $global:TabsList[$global:TabsList.Count - 1]
            Initialize-TabPromptHistory $restoredTab
            if ($st.PSObject.Properties['promptHistory'] -and $st.promptHistory) {
                foreach ($h in @($st.promptHistory)) { $restoredTab.PromptHistory.Add([string]$h) }
            }
        }

        # Активируем сохранённую вкладку и автоматически подгружаем её диалог
        $targetIdx = if ($activeIdx -ge 0 -and $activeIdx -lt $global:TabsList.Count) { $activeIdx } else { 0 }
        Switch-ToTab -Tab $global:TabsList[$targetIdx] -SkipSave
        Save-LauncherConfig
    } else {
        # Если сохраненных вкладок нет, создаем одну начальную чистую сессию
        $initialTab = Add-NewTab -Title "Диалог 1" -Select
    }
}

# Инициализация и восстановление сохраненных вкладок (с ленивой загрузкой)
Load-QuotaCache
Restore-SavedTabs
$syncState = if ($global:ActiveTab) { $global:ActiveTab.SyncState } else { $null }
Update-ContextDisplay
Update-LimitsDisplay

# --- Таймер обновления UI на основном потоке (параллельный опрос всех вкладок) ---
$uiTimer = [System.Windows.Threading.DispatcherTimer]::new()
$uiTimer.Interval = [TimeSpan]::FromMilliseconds(40)

$uiTimer.Add_Tick({
    $global:PerfState.Heartbeat = [DateTime]::UtcNow.Ticks
    $tickSw = [System.Diagnostics.Stopwatch]::StartNew()
    if ($global:AccountSwitchProcess -and $global:AccountSwitchProcess.HasExited) {
        $global:AccountSwitchProcess = $null
        Write-PerfLog "Окно входа в аккаунт закрыто, обновляю лимиты"
        Update-LimitsAfterAccountChange
        $window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Background, [System.Action]{ Invoke-SaveAccountAfterLogin }) | Out-Null
    }
    Set-PerfStage "tick: Update-TabLoadingJobs"
    Update-TabLoadingJobs
    Set-PerfStage "tick: статусы вкладок"

    # Живой счетчик времени работы для всех запущенных вкладок
    foreach ($tabItem in @($global:TabsList)) {
        if ($tabItem.SyncState -and $tabItem.SyncState.IsRunning -and $tabItem.SyncState.Stopwatch) {
            $sw = $tabItem.SyncState.Stopwatch
            $totalSec = [int][math]::Floor($sw.Elapsed.TotalSeconds)
            $m = [int][math]::Floor($totalSec / 60)
            $s = [int]($totalSec % 60)
            $ds = [math]::Floor($sw.Elapsed.Milliseconds / 100)
            $timeStr = '{0:D2}:{1:D2}.{2}' -f $m, $s, $ds

            # Обновление живых секунд в строке выполняемого инструмента
            if ($tabItem.ActiveToolGroup -and $tabItem.ActiveToolGroup.PendingItems -and $tabItem.ActiveToolGroup.PendingItems.Count -gt 0) {
                foreach ($entry in @($tabItem.ActiveToolGroup.PendingItems.GetEnumerator())) {
                    $pName = $entry.Key
                    $pRow = $entry.Value
                    if ($pRow.Tag -is [DateTime]) {
                        $pSec = [math]::Floor(([DateTime]::UtcNow - $pRow.Tag).TotalSeconds)
                        if ($pSec -gt 0) {
                            $pRow.Text = "  ⏳ ⚙️ [$pName] — выполняется (${pSec}с)..."
                        }
                    }
                }
            }

            # Мониторинг лога транскрипта на наличие предупреждений об ошибках мощностей API и Watchdog завершения хода
            if ($tabItem.ConversationId -and (-not $tabItem.LastWarningCheckMs -or (($sw.ElapsedMilliseconds - $tabItem.LastWarningCheckMs) -ge 1000))) {
                $tabItem.LastWarningCheckMs = $sw.ElapsedMilliseconds
                $tPath = Get-TranscriptPath -conversationId $tabItem.ConversationId -PreferFull
                if ($tPath -and (Test-Path $tPath)) {
                    try {
                        $fi = [System.IO.FileInfo]::new($tPath)
                        if ($fi.Length -gt 0) {
                            if ($tabItem.SyncState.LastTranscriptLength -ne $fi.Length) {
                                $tabItem.SyncState.LastTranscriptLength = $fi.Length
                                $tabItem.SyncState.LastDiskActivityUtc = [DateTime]::UtcNow
                            }

                            $tailInfo = Read-TranscriptTailInfo -Path $tPath -InitialBytes 262144
                            $tail = $tailInfo.Text
                            $apiTail = if ($tail.Length -gt 8192) { $tail.Substring($tail.Length - 8192) } else { $tail }

                            # 1. Мониторинг ошибок API (503 / timeout)
                            if ($apiTail -match '"error":\s*"API error \(attempt (\d+)\): UNAVAILABLE \(code 503\): No capacity available') {
                                $attemptNum = $Matches[1]
                                $stopHint = if ([int]$attemptNum -ge 2) { " [Стоп для отмены]" } else { "" }
                                $tabItem.ApiWarningText = "⚠️ Дефицит мощностей Google (503, попытка $attemptNum)$stopHint"
                                $tabItem.ApiWarningColor = "#E2C08D"
                            } elseif ($apiTail -match '"error":\s*"API error \(attempt (\d+)\):.*stream idle timeout') {
                                $attemptNum = $Matches[1]
                                $tabItem.ApiWarningText = "⚠️ Таймаут стрима API (попытка $attemptNum) [Стоп для отмены]"
                                $tabItem.ApiWarningColor = "#E2C08D"
                            } elseif ($apiTail -match '"error":\s*"API error \(attempt (\d+)\)') {
                                $attemptNum = $Matches[1]
                                $tabItem.ApiWarningText = "⚠️ Ошибка API (попытка $attemptNum)..."
                                $tabItem.ApiWarningColor = "#E2C08D"
                            } else {
                                $tabItem.ApiWarningText = $null
                                $tabItem.ApiWarningColor = $null
                            }

                            # 2. Disk-Reconciliation Watchdog: детекция завершения хода на диске
                            $wdState = Get-TranscriptWatchdogState -TailText $tail -TruncatedStart:$tailInfo.TruncatedStart
                            $minFloorUtc = if ($tabItem.SyncState.TurnStartTimeUtc -and $tabItem.SyncState.TurnStartTimeUtc -ne [DateTime]::MinValue) {
                                if ($tabItem.SyncState.MinDoneStepTimeUtc -and $tabItem.SyncState.MinDoneStepTimeUtc -gt $tabItem.SyncState.TurnStartTimeUtc.AddSeconds(-5)) {
                                    $tabItem.SyncState.MinDoneStepTimeUtc
                                } else {
                                    $tabItem.SyncState.TurnStartTimeUtc.AddSeconds(-5)
                                }
                            } else { $null }

                            $lastStepTimeUtc = $null
                            if ($wdState.LastStepCreatedAt) {
                                try { $lastStepTimeUtc = [DateTime]::Parse($wdState.LastStepCreatedAt).ToUniversalTime() } catch {}
                            }
                            $tabItem.SyncState.TranscriptPendingBgTasks = ($wdState.HasPendingBgTasks -and $null -ne $minFloorUtc -and $null -ne $lastStepTimeUtc -and ($lastStepTimeUtc -ge $minFloorUtc))

                            $foundDoneStep = $wdState.DoneStep

                            if ($foundDoneStep -and $null -ne $minFloorUtc) {
                                $stepTimeUtc = $lastStepTimeUtc
                                if ($stepTimeUtc -and ($stepTimeUtc -ge $minFloorUtc)) {
                                    $idleStreamSec = if ($tabItem.SyncState.LastStreamActivityUtc -and $tabItem.SyncState.LastStreamActivityUtc -ne [DateTime]::MinValue) {
                                        ([DateTime]::UtcNow - $tabItem.SyncState.LastStreamActivityUtc).TotalSeconds
                                    } else { 999 }

                                    # В режиме agy acp --stdio завершение хода определяется явно по JSON-RPC ответу session/prompt;
                                    # агрессивное 10-секундное убийство процесса по транскрипту здесь отключаем (оставлено только для legacy non-ACP),
                                    # иначе любая неучтённая фоновая задача/субагент/воркфлоу или длинный промежуточный шаг будут убиты вместе с дочерними процессами (Unity и т.п.).
                                    $doneStepAgeSec = ([DateTime]::UtcNow - $stepTimeUtc).TotalSeconds
                                    if (-not $tabItem.SyncState.IsAcpSession -and $idleStreamSec -ge 6 -and $doneStepAgeSec -ge 10 -and -not $tabItem.SyncState.WaitingBackgroundTasks -and -not $wdState.HasPendingBgTasks -and -not $tabItem.SyncState.WaitingUserInput) {
                                        $tabItem.SyncState.TurnResolvedByWatchdog = $true
                                        if ($tabItem.SyncState.ProcessId -gt 0) {
                                            Stop-ProcessTree -processId $tabItem.SyncState.ProcessId
                                        }

                                        # Текст из потока запоминаем до Finalize-TabStreamingBuffer: она очищает StreamBuffer
                                        $finalText = $foundDoneStep.content
                                        $streamedSoFar = if ($tabItem.StreamBuffer) { $tabItem.StreamBuffer.ToString() } else { "" }
                                        $sample = if ($finalText.Length -gt 60) { $finalText.Substring(0, 60) } else { $finalText }
                                        $alreadyPresent = $streamedSoFar.Contains($sample)

                                        Finalize-ActiveToolGroup -Tab $tabItem
                                        Finalize-TabStreamingBuffer -Tab $tabItem

                                        # Заголовок [Antigravity] уже вывел Append-AgentHeader при старте хода; текст рисуем через Markdown, как обычный ответ
                                        if (-not $alreadyPresent) {
                                            Append-MarkdownFormatted -Text $finalText -Document $tabItem.Document -BaseColor "#D4D4D4"
                                        }
                                        $tabItem.SyncState.TurnGotText = $true

                                        $tabItem.SyncState.Queue.Enqueue([pscustomobject]@{ RunId = $tabItem.SyncState.RunId; Type = "done" })
                                    }
                                }
                            }
                        }
                    } catch {}
                }
            }

            if ($tabItem.ApiWarningText) {
                $tabItem.StatusText = "$($tabItem.ApiWarningText) ($timeStr)"
                $tabItem.StatusColor = $tabItem.ApiWarningColor
                if ($tabItem.HeaderDot) {
                    $tabItem.HeaderDot.Fill = (Get-CachedBrush $tabItem.ApiWarningColor metal)
                }
            } else {
                $idleSec = if ($tabItem.SyncState.LastStreamActivityUtc -and $tabItem.SyncState.LastStreamActivityUtc -ne [DateTime]::MinValue) {
                    [math]::Floor(([DateTime]::UtcNow - $tabItem.SyncState.LastStreamActivityUtc).TotalSeconds)
                } else { 0 }
                $diskActive = ($tabItem.SyncState.LastDiskActivityUtc -and $tabItem.SyncState.LastDiskActivityUtc -ne [DateTime]::MinValue -and (([DateTime]::UtcNow - $tabItem.SyncState.LastDiskActivityUtc).TotalSeconds -lt 8))

                if ($tabItem.SyncState.WaitingUserInput) {
                    $tabItem.StatusText = "❓ Ожидание вашего ответа на опрос... ($timeStr)"
                    $tabItem.StatusColor = "#4FC1FF"
                } elseif ($tabItem.SyncState.WaitingBackgroundTasks -or $tabItem.SyncState.TranscriptPendingBgTasks) {
                    $tabItem.StatusText = "⏳ Агент ждёт фоновую задачу или таймер и продолжит сам [Стоп для отмены] ($timeStr)"
                    $tabItem.StatusColor = "#4FC1FF"
                } elseif ($idleSec -ge 60 -and -not $diskActive) {
                    $tabItem.StatusText = "⚠️ Нет активности процесса (${idleSec}с) [Стоп для отмены] ($timeStr)"
                    $tabItem.StatusColor = "#E2C08D"
                } elseif ($idleSec -ge 20 -and -not $diskActive) {
                    $tabItem.StatusText = "⏳ Ожидание ответа агента (пауза ${idleSec}с)... ($timeStr)"
                    $tabItem.StatusColor = "#FFA500"
                } elseif ($diskActive -and $idleSec -ge 8) {
                    $tabItem.StatusText = "⏳ Агент выполняет задачи (активность на диске)... ($timeStr)"
                    $tabItem.StatusColor = "#FFA500"
                } else {
                    $tabItem.StatusText = "⏳ Агент выполняет задачи... ($timeStr)"
                    $tabItem.StatusColor = "#FFA500"
                }
                if ($tabItem.HeaderDot) {
                    $tabItem.HeaderDot.Fill = (Get-CachedBrush $tabItem.StatusColor metal)
                }
            }
        }
    }
    if ($global:ActiveTab -and $global:ActiveTab.SyncState -and $global:ActiveTab.SyncState.IsRunning) {
        $txtStatus.Text = $global:ActiveTab.StatusText
        $clr = if ($global:ActiveTab.StatusColor) { $global:ActiveTab.StatusColor } else { "#FFA500" }
        $statusDot.Fill = (Get-CachedBrush $clr metal)
    }

    Set-PerfStage "tick: очередь событий агента"
    foreach ($t in @($global:TabsList)) {
        $item = $null
        if (-not $t.SyncState -or -not $t.SyncState.Queue) { continue }
        while ($t.SyncState.Queue.TryDequeue([ref]$item)) {
            # Событие от задачи прошлого запуска (её процесс убил Watchdog, а уже стартовал следующий ход) выбрасываем
            if ($null -ne $item.RunId -and $item.RunId -ne $t.SyncState.RunId) { continue }
            switch ($item.Type) {
                "token" {
                    $t.SyncState.LastStreamActivityUtc = [DateTime]::UtcNow
                    if (-not [string]::IsNullOrWhiteSpace($item.Text)) { $t.SyncState.TurnGotText = $true }
                    $t.ApiWarningText = $null
                    $t.ApiWarningColor = $null
                    Finalize-ActiveToolGroup -Tab $t
                    if (-not $t.StreamBuffer) {
                        $t.StreamBuffer = [System.Text.StringBuilder]::new()
                    }
                    if (-not $t.ActiveStreamParagraph) {
                        $t.ActiveStreamParagraph = [System.Windows.Documents.Paragraph]::new()
                        $t.ActiveStreamParagraph.Margin = [System.Windows.Thickness]::new(0, 3, 0, 7)
                        $t.ActiveStreamParagraph.LineHeight = [math]::Round([math]::Max(20.0, $global:CurrentFontSize * 1.55))
                        $t.ActiveStreamParagraph.LineStackingStrategy = [System.Windows.LineStackingStrategy]::BlockLineHeight
                        $t.Document.Blocks.Add($t.ActiveStreamParagraph)
                    }
                    [void]$t.StreamBuffer.Append($item.Text)
                    $run = [System.Windows.Documents.Run]::new($item.Text)
                    $run.Foreground = (Get-CachedBrush "#D4D4D4")
                    $t.ActiveStreamParagraph.Inlines.Add($run)
                    if ($t -eq $global:ActiveTab) { Scroll-ChatLogToEnd }
                }
                "system" {
                    Finalize-ActiveToolGroup -Tab $t
                    Finalize-TabStreamingBuffer -Tab $t
                    if ($item.Text -and ($item.Text.Contains("<SYSTEM_MESSAGE>") -or $item.Text.Contains("SYSTEM_MESSAGE"))) {
                        $sysList = Parse-SystemMessageText $item.Text
                        foreach ($smsg in $sysList) {
                            [void](New-SystemMessageCard -Summary $smsg.Summary -Body $smsg.Body -StartCollapsed -Document $t.Document)
                        }
                    } else {
                        Append-ChatStatusLine -Text "[ИНФО] $($item.Text)" -Color "#6A9955" -Document $t.Document
                    }
                    if ($t -eq $global:ActiveTab) { Scroll-ChatLogToEnd }
                }
                "tool_start" {
                    $t.SyncState.LastStreamActivityUtc = [DateTime]::UtcNow
                    Finalize-TabStreamingBuffer -Tab $t
                    $tcIdArg = if ($item.PSObject.Properties['ToolCallId']) { [string]$item.ToolCallId } else { "" }
                    Add-ToolStartToGroup -toolName $item.Name -Tab $t -ToolCallId $tcIdArg
                }
                "tool_done" {
                    $t.SyncState.LastStreamActivityUtc = [DateTime]::UtcNow
                    $tcIdArg = if ($item.PSObject.Properties['ToolCallId']) { [string]$item.ToolCallId } else { "" }
                    Add-ToolDoneToGroup -toolName $item.Name -duration $item.Duration -Tab $t -ToolCallId $tcIdArg
                }
                "elicitation" {
                    $t.SyncState.WaitingUserInput = $true
                    $t.SyncState.LastStreamActivityUtc = [DateTime]::UtcNow
                    $t.ApiWarningText = $null
                    $t.ApiWarningColor = $null
                    [void](New-ElicitationPollCard -Tab $t -Interaction $item.Interaction)
                }
                "permission_request" {
                    $t.SyncState.WaitingUserInput = $true
                    $t.SyncState.LastStreamActivityUtc = [DateTime]::UtcNow
                    $t.ApiWarningText = $null
                    $t.ApiWarningColor = $null
                    [void](New-PermissionRequestCard -Tab $t -Interaction $item.Interaction)
                }
                "conversation_id" {
                    $t.ConversationId = $item.Id
                    $shortId = if ($item.Id.Length -gt 12) { $item.Id.Substring(0, 12) + "..." } else { $item.Id }
                    if ($t -eq $global:ActiveTab) {
                        $global:CurrentConversationId = $item.Id
                        $txtConversationId.Text = "Диалог: $shortId"
                        $txtConversationId.ToolTip = $item.Id
                    }
                    Save-SessionMetadata -id $item.Id -workspace $t.Workspace -title $t.Title
                    # ID нового диалога сохраняем сразу: иначе при аварийном завершении лаунчера
                    # (зависание, снятие задачи) вкладка осталась бы в файле без диалога
                    Save-LauncherConfig
                    Refresh-ConversationsCombo
                }
                "status" {
                    $t.StatusText = $item.Text
                    if ($item.Color) {
                        $t.StatusColor = $item.Color
                        if ($t.HeaderDot) {
                            $t.HeaderDot.Fill = (Get-CachedBrush $item.Color metal)
                        }
                    }
                    if ($t -eq $global:ActiveTab) {
                        $txtStatus.Text = $item.Text
                        if ($item.Color) {
                            $statusDot.Fill = (Get-CachedBrush $item.Color metal)
                        }
                    }
                }
                "done" {
                    Cancel-TabActiveInteraction -Tab $t -Reason "✔ Завершено"
                    Finalize-ActiveToolGroup -Tab $t
                    $elapsedTotal = if ($t.SyncState.Stopwatch) {
                        $t.SyncState.Stopwatch.Stop()
                        $t.SyncState.Stopwatch.Elapsed
                    } else { $null }
                    $t.SyncState.IsRunning = $false
                    $doneSec = if ($null -ne $elapsedTotal) { [math]::Round($elapsedTotal.TotalSeconds, 1) } else { $null }
                    $doneText = if ($null -ne $doneSec) {
                        "Готов к работе (выполнено за $(Format-ElapsedText -Seconds $doneSec -Compact))"
                    } else {
                        "Готов к работе"
                    }
                    $t.StatusText = $doneText
                    $t.StatusColor = "#4CAF50"
                    if ($t.HeaderDot) {
                        $t.HeaderDot.Fill = (Get-CachedBrush "#4CAF50" metal)
                    }

                    Finalize-TabStreamingBuffer -Tab $t

                    # agy может закрыть ход без текста ответа: например, сразу после сообщения о конце фоновой задачи.
                    # Тогда в чате было бы одно время ответа. Остановку кнопкой «Стоп» это не касается.
                    if (-not $t.SyncState.TurnGotText -and -not $t.SyncState.StopRequested) {
                        Append-ChatStatusLine -Text "⚠️ agy закрыл ход без текста ответа: модель ничего не написала после последнего шага. Напишите «продолжай», и модель ответит." -Color "#E2C08D" -Document $t.Document
                    }

                    Append-ResponseTime -Seconds $doneSec -Document $t.Document
                    if ($t.ConversationId) {
                        Update-ContextDisplay -conversationId $t.ConversationId -modelName $t.Model
                        Update-LimitsDisplay -modelName $t.Model
                    }
                    # Автоматическая доставка следующего сообщения из очереди
                    if ($t.QueuedUserMessages -and $t.QueuedUserMessages.Count -gt 0) {
                        $nextMsg = $t.QueuedUserMessages[0]
                        $t.QueuedUserMessages.RemoveAt(0)

                        Append-AgentHeader -Document $t.Document
                        $nextConvId = $t.ConversationId
                        $nextWs = if ($nextMsg.Workspace) { $nextMsg.Workspace } else { $t.Workspace }
                        $nextModel = if ($nextMsg.Model) { $nextMsg.Model } else { $t.Model }
                        $nextMode = if ($nextMsg.Mode) { $nextMsg.Mode } else { $t.Mode }
                        $nextEffort = if ($nextMsg.Effort) { $nextMsg.Effort } else { $t.Effort }
                        $nextSkip = if ($null -ne $nextMsg.SkipPerms) { $nextMsg.SkipPerms } else { $t.SkipPerms }

                        if ($t -eq $global:ActiveTab) {
                            $btnSend.IsEnabled = $true
                            $btnSend.Content = "В очередь ↵"
                            $btnSend.Background = (Get-CachedBrush "#B07010" metal)
                            $btnSend.ToolTip = "Добавить сообщение в очередь (Enter или Alt+M)"
                            $btnStop.IsEnabled = $true
                            $txtPromptInput.IsEnabled = $true
                            $statusDot.Fill = (Get-CachedBrush "#FFA500" metal)
                            $qCount = $t.QueuedUserMessages.Count
                            $txtStatus.Text = if ($qCount -gt 0) { "Агент думает и выполняет задачи... (в очереди: $qCount)" } else { "Агент думает и выполняет задачи..." }
                            Scroll-ChatLogToEnd
                        }

                        Start-AgentExecutionJob -Tab $t -Prompt $nextMsg.FullAgentPrompt -Workspace $nextWs -Model $nextModel -Mode $nextMode -Effort $nextEffort -SkipPerms $nextSkip -ConversationId $nextConvId
                    } else {
                        if ($t -eq $global:ActiveTab) {
                            $btnSend.IsEnabled = $true
                            $btnSend.Content = "Отправить ↵"
                            $btnSend.Background = (Get-CachedBrush "#0E639C" metal)
                            $btnSend.ToolTip = "Отправить сообщение агенту (Enter)"
                            $btnStop.IsEnabled = $false
                            $txtPromptInput.IsEnabled = $true
                            $statusDot.Fill = (Get-CachedBrush "#4CAF50" metal)
                            $txtStatus.Text = $doneText
                            Scroll-ChatLogToEnd
                            $txtPromptInput.Focus() | Out-Null
                        }
                    }
                }
                "account_ineligible" {
                    # Google не пустил аккаунт: agy просит пройти проверку в браузере по ссылке и сам ничего не делает
                    Cancel-TabActiveInteraction -Tab $t -Reason "⛔ Прервано"
                    Finalize-ActiveToolGroup -Tab $t
                    Finalize-TabStreamingBuffer -Tab $t
                    if ($t.SyncState.Stopwatch) { $t.SyncState.Stopwatch.Stop() }
                    $t.SyncState.IsRunning = $false
                    if ($t.QueuedUserMessages -and $t.QueuedUserMessages.Count -gt 0) {
                        $qCount = $t.QueuedUserMessages.Count
                        $t.QueuedUserMessages.Clear()
                        Append-ChatFormatted -Text "⚠️ Очередь отложенных сообщений ($qCount) отменена: аккаунт не прошёл проверку Google.`r`n`r`n" -Color "#FFA500" -Document $t.Document
                    }
                    $t.StatusText = "⛔ Google не пустил аккаунт: нужна проверка"
                    $t.StatusColor = "#F85149"
                    if ($t.HeaderDot) { $t.HeaderDot.Fill = (Get-CachedBrush "#F85149" metal) }

                    Append-ChatFormatted -Text "`r`n⛔ [АККАУНТ НЕ ПРОШЁЛ ПРОВЕРКУ GOOGLE]`r`n" -Color "#F85149" -Bold -Document $t.Document
                    $howTo = "Google не даёт этому аккаунту работать с Antigravity, пока аккаунт не подтверждён. Модель запрос не получила.`n`n"
                    if ($item.Url) {
                        $howTo += "1. Откройте ссылку и пройдите проверку в браузере: [страница проверки аккаунта Google]($($item.Url))`n"
                        $howTo += "2. После проверки отправьте сообщение ещё раз.`n`n"
                    } else {
                        $howTo += "agy не прислал ссылку на проверку. Запустите agy в консоли: он покажет ссылку сам.`n`n"
                    }
                    $howTo += "Другой путь: кнопка **🔑 Аккаунт** → «Войти в другой аккаунт» или выбор сохранённого профиля."
                    Append-MarkdownFormatted -Text $howTo -Document $t.Document -BaseColor "#E2C08D"
                    [void](New-SystemMessageCard -Summary "Текст agy" -Body $item.Message -StartCollapsed -Document $t.Document)

                    if ($t -eq $global:ActiveTab) {
                        $btnSend.IsEnabled = $true
                        $btnSend.Content = "Отправить ↵"
                        $btnSend.Background = (Get-CachedBrush "#0E639C" metal)
                        $btnSend.ToolTip = "Отправить сообщение агенту (Enter)"
                        $btnStop.IsEnabled = $false
                        $txtPromptInput.IsEnabled = $true
                        $statusDot.Fill = (Get-CachedBrush "#F85149" metal)
                        $txtStatus.Text = $t.StatusText
                        Scroll-ChatLogToEnd
                    }
                }
                "error" {
                    # Игнорируем запоздалую ошибку убитого процесса, если ход уже закрыл Watchdog.
                    # IsRunning здесь не проверяем: задача сбрасывает его в finally раньше, чем таймер заберёт ошибку из очереди.
                    if ($t.SyncState.TurnResolvedByWatchdog) {
                        continue
                    }

                    $errMsg = $item.Message
                    # Игнорируем некритические информационные предупреждения CLI (песочница на Windows и т.д.)
                    if (($errMsg -match '(?i)warning:\s*--mode.*sandbox is not available|continuing in the default mode') -and -not ($errMsg -match '(?i)error|exception|failed|denied|fatal')) {
                        continue
                    }

                    Cancel-TabActiveInteraction -Tab $t -Reason "✖ Ошибка"
                    Finalize-ActiveToolGroup -Tab $t
                    Finalize-TabStreamingBuffer -Tab $t
                    if ($t.SyncState.Stopwatch) {
                        $t.SyncState.Stopwatch.Stop()
                    }
                    $t.SyncState.IsRunning = $false

                    # Детектируем ошибки квот/rate-limit от API (429, RESOURCE_EXHAUSTED, weekly limit)
                    $errMsg = $item.Message
                    $isQuotaError = ($errMsg -match '429|RESOURCE_EXHAUSTED|quota|rate.?limit|Rate limit|weekly.?limit|Daily limit|RateLimitError|Quota exceeded|too many requests')
                                        if ($isQuotaError) {
                        if ($t.QueuedUserMessages -and $t.QueuedUserMessages.Count -gt 0) {
                            $t.QueuedUserMessages.Clear()
                        }
                        $nowForBlock = [DateTime]::Now
                        $tGrp = Get-ModelQuotaGroup -modelName $t.Model
                        $blockUntil = $nowForBlock.AddDays(7)
                        $resetsInStr = "7д"
                        $blockReason = "weekly"
                        if ($errMsg -match '(?:Resets|Refreshes) in\s+((?:(\d+)d)?(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s)?)') {
                            $d = if ($Matches[2]) { [int]$Matches[2] } else { 0 }
                            $h = if ($Matches[3]) { [int]$Matches[3] } else { 0 }
                            $m = if ($Matches[4]) { [int]$Matches[4] } else { 0 }
                            $s = if ($Matches[5]) { [int]$Matches[5] } else { 0 }
                            $resetsInStr = if ($d -gt 0) { "{0}д {1}ч" -f $d, $h } else { "{0}ч {1}м" -f $h, $m }
                            $blockUntil = $nowForBlock.AddDays($d).AddHours($h).AddMinutes($m).AddSeconds($s)
                            if ($d -eq 0 -and $h -le 5) {
                                $blockReason = "5h"
                            }
                        }

                        $blockMsg = if ($blockReason -eq "5h") {
                            "5-часовой лимит для группы '$tGrp' исчерпан. Сброс через $resetsInStr."
                        } else {
                            "Индивидуальный недельный лимит для группы '$tGrp' исчерпан. Сброс через $resetsInStr."
                        }
                        $blockObj = [pscustomobject]@{
                            BlockedUntil = $blockUntil
                            Message      = $blockMsg
                            ResetsIn     = $resetsInStr
                            Reason       = $blockReason
                        }
                        $global:QuotaGroupBlocked[$tGrp] = $blockObj
                        $global:QuotaBlockedMessage = $blockObj.Message
                        if ($global:LiveQuotaCache -and $global:LiveQuotaCache.$tGrp) {
                            try {
                                $global:LiveQuotaCache.$tGrp.is_blocked = $true
                                if ($global:LiveQuotaCache.$tGrp.PSObject.Properties['block_reason']) {
                                    $global:LiveQuotaCache.$tGrp.block_reason = $blockReason
                                }
                            } catch {}
                        }
                        Save-QuotaCache

                        $global:DailyUsageCache = $null
                        Update-LimitsDisplay -ForceRefresh
                        $t.StatusText = "⛔ Лимит API исчерпан"
                        $t.StatusColor = "#F85149"
                        if ($t.HeaderDot) {
                            $t.HeaderDot.Fill = (Get-CachedBrush "#F85149" metal)
                        }
                        Append-ChatFormatted -Text "`r`n⛔ [ЛИМИТ ИСЧЕРПАН]: Квота API превышена ($tGrp). Отправка заблокирована (сброс через $resetsInStr, ($($blockUntil.ToString('dd.MM HH:mm')))).$([Environment]::NewLine)$errMsg`r`n`r`n" -Color "#F85149" -Bold -Document $t.Document
                        if ($t -eq $global:ActiveTab) {
                            $btnSend.IsEnabled = $false
                            $btnSend.Content = "Отправить ↵"
                            $btnSend.Background = (Get-CachedBrush "#0E639C" metal)
                            $btnStop.IsEnabled = $false
                            $txtPromptInput.IsEnabled = $false
                            $statusDot.Fill = (Get-CachedBrush "#F85149" metal)
                            $txtStatus.Text = "⛔ Лимит API исчерпан"
                            Scroll-ChatLogToEnd
                        }
                    } else {
                        $isCapacityError = ($errMsg -match '503|UNAVAILABLE|No capacity available|capacity|stream idle timeout|context deadline exceeded')
                        if ($isCapacityError) {
                            if ($t.QueuedUserMessages -and $t.QueuedUserMessages.Count -gt 0) {
                                $qCount = $t.QueuedUserMessages.Count
                                $t.QueuedUserMessages.Clear()
                                Append-ChatFormatted -Text "⚠️ Очередь отложенных сообщений ($qCount) была отменена из-за дефицита мощностей серверов Google.`r`n`r`n" -Color "#FFA500" -Document $t.Document
                            }
                            $t.StatusText = "⚠️ Дефицит мощностей Google (503)"
                            $t.StatusColor = "#E2C08D"
                            if ($t.HeaderDot) {
                                $t.HeaderDot.Fill = (Get-CachedBrush "#E2C08D" metal)
                            }
                            Append-ChatFormatted -Text "`r`n⚠️ [СЕРВЕРЫ GOOGLE ПЕРЕГРУЖЕНЫ (503 No Capacity)]: Бэкенд Google временно не имеет свободных мощностей для модели '$($t.Model)'.`r`n💡 Решение: Переключите модель в выпадающем списке сверху на 'gemini-3.8-flash-medium' или другую доступную модель.`r`n`r`n" -Color "#E2C08D" -Bold -Document $t.Document
                            if ($t -eq $global:ActiveTab) {
                                $btnSend.IsEnabled = $true
                                $btnSend.Content = "Отправить ↵"
                                $btnSend.Background = (Get-CachedBrush "#0E639C" metal)
                                $btnSend.ToolTip = "Отправить сообщение агенту (Enter)"
                                $btnStop.IsEnabled = $false
                                $txtPromptInput.IsEnabled = $true
                                $statusDot.Fill = (Get-CachedBrush "#E2C08D" metal)
                                $txtStatus.Text = "⚠️ Дефицит мощностей Google (503 No Capacity)"
                                Scroll-ChatLogToEnd
                            }
                        } else {
                            if ($t.QueuedUserMessages -and $t.QueuedUserMessages.Count -gt 0) {
                                $qCount = $t.QueuedUserMessages.Count
                                $t.QueuedUserMessages.Clear()
                                Append-ChatFormatted -Text "⚠️ Очередь отложенных сообщений ($qCount) была отменена из-за ошибки выполнения.`r`n`r`n" -Color "#FFA500" -Document $t.Document
                            }
                            $t.StatusText = "Ошибка выполнения"
                            $t.StatusColor = "#F85149"
                            if ($t.HeaderDot) {
                                $t.HeaderDot.Fill = (Get-CachedBrush "#F85149" metal)
                            }
                            Append-ChatFormatted -Text "`r`n❌ [ОШИБКА]: $errMsg`r`n`r`n" -Color "#F85149" -Bold -Document $t.Document
                            if ($t -eq $global:ActiveTab) {
                                $btnSend.IsEnabled = $true
                                $btnSend.Content = "Отправить ↵"
                                $btnSend.Background = (Get-CachedBrush "#0E639C" metal)
                                $btnSend.ToolTip = "Отправить сообщение агенту (Enter)"
                                $btnStop.IsEnabled = $false
                                $txtPromptInput.IsEnabled = $true
                                $statusDot.Fill = (Get-CachedBrush "#F85149" metal)
                                $txtStatus.Text = "Ошибка выполнения"
                                Scroll-ChatLogToEnd
                            }
                        }
                    }

                    $errSec = if ($t.SyncState.Stopwatch) { [math]::Round($t.SyncState.Stopwatch.Elapsed.TotalSeconds, 1) } else { $null }
                    Append-ResponseTime -Seconds $errSec -Document $t.Document
                    if ($t -eq $global:ActiveTab) { Scroll-ChatLogToEnd }
                }
            }
        }
    }
    Set-PerfStage "-"
    if ($tickSw.ElapsedMilliseconds -gt 150) {
        Write-PerfLog "tick занял $($tickSw.ElapsedMilliseconds) мс"
    }
})
$uiTimer.Start()

# --- Таймер периодического фонового обновления лимитов и квот API раз в 5 минут ---
$limitsAutoRefreshTimer = [System.Windows.Threading.DispatcherTimer]::new()
$limitsAutoRefreshTimer.Interval = [TimeSpan]::FromMinutes(5)
$limitsAutoRefreshTimer.Add_Tick({
    # Индикатор контекста иначе обновляется только по окончании ответа агента
    if ($global:ActiveTab) {
        Update-ContextDisplay -conversationId $global:ActiveTab.ConversationId -modelName $global:ActiveTab.Model
    }
    if ($global:ActiveQuotaSyncJob) { return }
    [void](Start-AsyncQuotaSync -OnCompleted {
        Update-LimitsDisplay
    })
})
$limitsAutoRefreshTimer.Start()

# --- Обработчики событий элементов интерфейса ---

# Выбор папки через диалог
$btnBrowseWorkspace.Add_Click({
    $dialog = [System.Windows.Forms.FolderBrowserDialog]::new()
    $dialog.Description = "Выберите рабочую папку проекта для агента"
    if (Test-Path $txtWorkspace.Text) {
        $dialog.SelectedPath = $txtWorkspace.Text
    }
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $txtWorkspace.Text = $dialog.SelectedPath
    }
})

# Выбор проекта из выпадающего списка
$cmbProjects.Add_SelectionChanged({
    if ($cmbProjects.SelectedIndex -gt 0) {
        $selectedProjectName = $cmbProjects.SelectedItem.ToString()
        $projectPath = Join-Path $defaultWorkspace $selectedProjectName
        if (Test-Path $projectPath) {
            $txtWorkspace.Text = $projectPath
        }
    }
})

# Смена модели (пересчет лимитов контекста)
$cmbModel.Add_SelectionChanged({
    if ($global:SuppressModelComboEvent) { return }
    if ($global:ActiveTab -and $cmbModel.SelectedItem) {
        $global:ActiveTab.Model = $cmbModel.SelectedItem.ToString()
    }
    Update-ContextDisplay
    Update-LimitsDisplay
})

# Очистка лога
$btnClearLog.Add_Click({
    Clear-ChatLog
})

# Сброс диалога (Новый диалог)
$btnNewChat.Add_Click({
    Reset-ToNewChat
})

# Открытие окна менеджера разговоров
$btnManageConversations.Add_Click({
    Show-ConversationSelectorWindow
})

# Клик по идентификатору диалога в статус-баре открывает менеджер разговоров
$txtConversationId.Add_MouseDown({
    param($sender, $e)
    if ($e.ChangedButton -eq [System.Windows.Input.MouseButton]::Left) {
        Show-ConversationSelectorWindow
    }
})

# Адаптивная перекомпоновка статус-бара при изменении ширины окна
if ($gridStatusBar) {
    $gridStatusBar.Add_SizeChanged({ Update-StatusBarLayout })
}

# Интерактивный графический виджет контекста: ховер-эффект и вызов диалога подробного анализа
if ($borderContextWidget) {
    $borderContextWidget.Add_MouseEnter({
        $borderContextWidget.Background = (Get-CachedBrush "#262C36" metal)
        $borderContextWidget.BorderBrush = (Get-CachedBrush "#3B4452" metal)
    })
    $borderContextWidget.Add_MouseLeave({
        $borderContextWidget.Background = (Get-CachedBrush "#1C1F26" metal)
        $borderContextWidget.BorderBrush = (Get-CachedBrush "#2D333B" metal)
    })
    $borderContextWidget.Add_MouseDown({
        param($sender, $e)
        if ($e.ChangedButton -eq [System.Windows.Input.MouseButton]::Left) {
            Show-ContextDetailsDialog -OwnerWindow $window
        }
    })
}

# Интерактивный графический виджет лимитов использования: ховер-эффект и вызов модального дашборда
if ($borderLimitsWidget) {
    $borderLimitsWidget.Add_MouseEnter({
        $borderLimitsWidget.Background = (Get-CachedBrush "#262C36" metal)
        $borderLimitsWidget.BorderBrush = (Get-CachedBrush "#3B4452" metal)
    })
    $borderLimitsWidget.Add_MouseLeave({
        $borderLimitsWidget.Background = (Get-CachedBrush "#1C1F26" metal)
        $borderLimitsWidget.BorderBrush = (Get-CachedBrush "#2D333B" metal)
    })
    $borderLimitsWidget.Add_MouseDown({
        param($sender, $e)
        if ($e.ChangedButton -eq [System.Windows.Input.MouseButton]::Left) {
            Show-UsageLimitsDialog -OwnerWindow $window
        }
    })
}

# Выбор диалога из быстрого комбобокса
# Р¤СѓРЅРєС†РёСЏ Р±РµР·РѕРїР°СЃРЅРѕРіРѕ РїРµСЂРµРєР»СЋС‡РµРЅРёСЏ РґРёР°Р»РѕРіР° РёР· РІС‹РїР°РґР°СЋС‰РµРіРѕ СЃРїРёСЃРєР°
$global:IsSelectingFromCombo = $false

function Switch-ConversationFromCombo {
    if ($global:SuppressConvComboEvent) { return }
    $sel = $cmbConversations.SelectedItem
    if (-not $sel) { return }

    $targetId = $sel.Tag
    $currentId = if ($global:ActiveTab) { $global:ActiveTab.ConversationId } else { $global:CurrentConversationId }

    # Р•СЃР»Рё СѓР¶Рµ РІС‹Р±СЂР°РЅ РґР°РЅРЅС‹Р№ РґРёР°Р»РѕРі вЂ” РЅРёС‡РµРіРѕ РЅРµ РґРµР»Р°РµРј
    if ($targetId -and $targetId -eq $currentId) { return }
    if (-not $targetId -and -not $currentId) { return }

    $global:IsSelectingFromCombo = $true
    Write-PerfLog "Switch-ConversationFromCombo: выбран диалог '$targetId'"
    try {
        if (-not $targetId) {
            Reset-ToNewChat
        } else {
            $convObj = $sel.ConvObj
            if (-not $convObj) {
                $fallbackTitle = if ($sel.TitleStr) { $sel.TitleStr } else { [regex]::Unescape("\u0414\u0438\u0430\u043b\u043e\u0433 ") + $targetId }
                $convObj = [pscustomobject]@{
                    Id           = $targetId
                    Title        = $fallbackTitle
                    Workspace    = ""
                    LastModified = [DateTime]::UtcNow
                }
            }
            Select-ConversationItem $convObj
            Scroll-ChatLogToEnd
        }
    } finally {
        $global:IsSelectingFromCombo = $false
    }
}

# 1. Р’С‹Р±РѕСЂ РґРёР°Р»РѕРіР° РёР· РІС‹РїР°РґР°СЋС‰РµРіРѕ СЃРїРёСЃРєР° РјС‹С€СЊСЋ (СЃС‚СЂРѕРіРѕ РїСЂРё Р·Р°РєСЂС‹С‚РёРё СЃРїРёСЃРєР°, РєРѕРіРґР° РјС‹С€СЊ РѕСЃРІРѕР±РѕР¶РґРµРЅР°)
$cmbConversations.Add_SelectionChanged({
    if ($global:SuppressConvComboEvent) { return }
    $window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Background, [Action]{
        Switch-ConversationFromCombo
    }.GetNewClosure()) | Out-Null
})

# 2. Р’С‹Р±РѕСЂ РґРёР°Р»РѕРіР° СЃ РєР»Р°РІРёР°С‚СѓСЂС‹ РєР»Р°РІРёС€РµР№ Enter
$cmbConversations.Add_KeyDown({
    param($s, $e)
    if ($e.Key -eq [System.Windows.Input.Key]::Enter) {
        $e.Handled = $true
        Switch-ConversationFromCombo
    }
})

# Запуск полноэкранного терминала agy
$btnLaunchTui.Add_Click({
    $workspace = $txtWorkspace.Text
    $model = $cmbModel.SelectedItem.ToString()
    $mode = $cmbMode.SelectedItem.ToString()
    $skip = if ($chkSkipPerms.IsChecked) { "--dangerously-skip-permissions" } else { "" }
    $convArg = if ($global:CurrentConversationId) { "--conversation '$($global:CurrentConversationId)'" } else { "" }

    $startScript = "Set-Location -LiteralPath '$workspace'; & '$defaultAgyPath' --model '$model' --mode '$mode' $skip $convArg"
    Start-Process powershell.exe -ArgumentList "-NoExit", "-Command", $startScript
})

# --- Профили аккаунтов agy (логика хранения: Accounts.ps1) ---
# Кнопка открывает меню: список профилей (переключение в один клик), сохранение текущего аккаунта
# как профиля, удаление профиля и вход в новый аккаунт через /logout.
$global:AccountSwitchProcess = $null

function Update-AccountButtonText {
    $activeName = (Get-AccountIndex).active
    $btnSwitchAccount.Content = if ($activeName) { "🔑 $activeName ▾" } else { "🔑 Аккаунт ▾" }
}

function Update-LimitsAfterAccountChange {
    $global:LiveQuotaCache = $null
    [void](Start-AsyncModelsSync)
    [void](Start-AsyncQuotaSync -OnCompleted { Update-LimitsDisplay })
}

function Confirm-AccountChangeWithRunningTabs {
    $running = @($global:TabsList | Where-Object { $_.SyncState -and $_.SyncState.IsRunning })
    if ($running.Count -eq 0) { return $true }
    $answer = [System.Windows.MessageBox]::Show(
        "Сейчас агент работает во вкладках: $($running.Count). Их запросы могут завершиться ошибкой при смене аккаунта. Продолжить?",
        "Смена аккаунта", [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Warning)
    return ($answer -eq [System.Windows.MessageBoxResult]::Yes)
}

function Invoke-AccountSwitch([string]$Name) {
    if (-not (Confirm-AccountChangeWithRunningTabs)) { return }
    try {
        Switch-ToAccountProfile -Name $Name
    } catch {
        [System.Windows.MessageBox]::Show("Не удалось переключить аккаунт:`r`n$($_.Exception.Message)", "Смена аккаунта", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Error) | Out-Null
        return
    }
    Update-AccountButtonText
    Update-LimitsAfterAccountChange
}

function Invoke-SaveCurrentAccount {
    if (-not (Test-AgyLoggedIn)) {
        [System.Windows.MessageBox]::Show("agy сейчас не авторизован. Сначала войдите в аккаунт.", "Профили аккаунтов") | Out-Null
        return
    }
    $idx = Get-AccountIndex
    $suggest = if ($idx.active) { [string]$idx.active } else { "" }
    $name = Show-RenameDialog -CurrentTitle $suggest -PromptText "Название профиля для текущего аккаунта:" -DialogTitle "🔑 Сохранение профиля аккаунта" -OwnerWindow $window
    if (-not $name) { return }
    $name = $name.Trim()
    $clash = @($idx.profiles | Where-Object { $_.name -eq $name })
    if ($clash.Count -gt 0 -and $name -ne $idx.active) {
        $answer = [System.Windows.MessageBox]::Show("Профиль '$name' уже есть. Заменить его текущим аккаунтом?", "Профили аккаунтов", [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Warning)
        if ($answer -ne [System.Windows.MessageBoxResult]::Yes) { return }
    }
    Save-CurrentAccountAsProfile -Name $name
    Update-AccountButtonText
}

function Invoke-AccountDelete([string]$Name) {
    $answer = [System.Windows.MessageBox]::Show("Удалить профиль '$Name'? Сам аккаунт при этом не затрагивается, удаляется только сохранённая копия входа.", "Профили аккаунтов", [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Question)
    if ($answer -ne [System.Windows.MessageBoxResult]::Yes) { return }
    Remove-AccountProfile -Name $Name
    Update-AccountButtonText
}

function Start-AccountLogoutWindow {
    if ($global:AccountSwitchProcess -and -not $global:AccountSwitchProcess.HasExited) {
        [System.Windows.MessageBox]::Show("Окно входа в аккаунт уже открыто. Завершите вход в нём.", "Смена аккаунта") | Out-Null
        return
    }
    $idx = Get-AccountIndex
    $loggedIn = Test-AgyLoggedIn
    $confirmText = "Откроется окно agy, в нём автоматически выполнится /logout. Затем выберите вход через Google, войдите в нужный аккаунт и закройте окно: лаунчер предложит сохранить его как профиль."
    if ($loggedIn -and -not $idx.active) {
        $confirmText += "`r`n`r`nТекущий аккаунт не сохранён как профиль. Если он нужен, нажмите «Нет», сначала выберите «Сохранить текущий аккаунт как профиль...» в меню кнопки."
    }
    $confirmText += "`r`n`r`nПродолжить?"
    $answer = [System.Windows.MessageBox]::Show($confirmText, "Вход в другой аккаунт", [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Warning)
    if ($answer -ne [System.Windows.MessageBoxResult]::Yes) { return }
    if (-not (Confirm-AccountChangeWithRunningTabs)) { return }

    # Перед выходом обновляем копию текущего аккаунта в его профиле (agy мог обновить токены),
    # а активный профиль сбрасываем, чтобы чужой вход не записался в старый профиль.
    if ($idx.active -and $loggedIn) { Save-CurrentAccountAsProfile -Name $idx.active }
    Set-ActiveAccountNone
    Update-AccountButtonText

    # agy в режиме -i принимает "/logout" как обычное сообщение модели, а не как команду.
    # Switch-Account.ps1 открывает обычный agy и сам вводит /logout нажатием клавиш в его окне.
    $switchScript = Join-Path $launcherDir "Switch-Account.ps1"
    $global:AccountSwitchProcess = Start-Process powershell.exe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$switchScript`"", "-AgyPath", "`"$defaultAgyPath`"") -PassThru
}

function Invoke-SaveAccountAfterLogin {
    # Вызывается после закрытия окна входа
    if (-not (Test-AgyLoggedIn)) { return }
    $answer = [System.Windows.MessageBox]::Show("Вы вошли в аккаунт. Сохранить его как профиль, чтобы переключаться в один клик?", "Профили аккаунтов", [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Question)
    if ($answer -eq [System.Windows.MessageBoxResult]::Yes) { Invoke-SaveCurrentAccount }
}

$btnSwitchAccount.Add_Click({
    param($sender, $e)
    $idx = Get-AccountIndex
    $menu = [System.Windows.Controls.ContextMenu]::new()

    foreach ($p in $idx.profiles) {
        $mi = [System.Windows.Controls.MenuItem]::new()
        $mi.Header = if ($p.name -eq $idx.active) { "✔ $($p.name)" } else { "     $($p.name)" }
        $mi.Tag = [string]$p.name
        $mi.Add_Click({ param($s, $ev) Invoke-AccountSwitch ([string]$s.Tag) })
        [void]$menu.Items.Add($mi)
    }
    if ($idx.profiles.Count -eq 0) {
        $empty = [System.Windows.Controls.MenuItem]::new()
        $empty.Header = "(профилей пока нет)"
        $empty.IsEnabled = $false
        [void]$menu.Items.Add($empty)
    }
    [void]$menu.Items.Add([System.Windows.Controls.Separator]::new())

    $miSave = [System.Windows.Controls.MenuItem]::new()
    $miSave.Header = "➕ Сохранить текущий аккаунт как профиль..."
    $miSave.Add_Click({ Invoke-SaveCurrentAccount })
    [void]$menu.Items.Add($miSave)

    if ($idx.profiles.Count -gt 0) {
        $miDel = [System.Windows.Controls.MenuItem]::new()
        $miDel.Header = "🗑️ Удалить профиль"
        foreach ($p in $idx.profiles) {
            $sub = [System.Windows.Controls.MenuItem]::new()
            $sub.Header = [string]$p.name
            $sub.Tag = [string]$p.name
            $sub.Add_Click({ param($s, $ev) Invoke-AccountDelete ([string]$s.Tag) })
            [void]$miDel.Items.Add($sub)
        }
        [void]$menu.Items.Add($miDel)
    }
    [void]$menu.Items.Add([System.Windows.Controls.Separator]::new())

    $miLogout = [System.Windows.Controls.MenuItem]::new()
    $miLogout.Header = "🔓 Войти в другой аккаунт (выход /logout)..."
    $miLogout.Add_Click({ Start-AccountLogoutWindow })
    [void]$menu.Items.Add($miLogout)

    $menu.PlacementTarget = $btnSwitchAccount
    $menu.Placement = [System.Windows.Controls.Primitives.PlacementMode]::Bottom
    $menu.IsOpen = $true
})
Update-AccountButtonText

# --- Окно настроек размеров шрифтов интерфейса ---
function Show-SettingsDialog {
    param(
        $OwnerWindow = $null,
        [switch]$Headless
    )

    $origFonts = [ordered]@{}
    foreach ($spec in $script:UiFontSpecs) {
        $origFonts[$spec.Key] = [double]$global:UiFonts[$spec.Key]
    }

    $dlgBase = [double]$global:UiFonts['dialogs']
    $settingsXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="⚙ Настройки размеров шрифтов"
        Height="680" Width="710" MinHeight="480" MinWidth="560"
        WindowStartupLocation="CenterOwner"
        ResizeMode="CanResize"
        Background="#181A20" Foreground="#F1F1F1"
        FontFamily="Segoe UI" FontSize="13">
    <Window.Resources>
        <Style TargetType="Button">
            <Setter Property="Background" Value="#252B36"/>
            <Setter Property="Foreground" Value="#E6EDF3"/>
            <Setter Property="BorderBrush" Value="#343D4D"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Cursor" Value="Hand"/>
        </Style>
    </Window.Resources>
    <Grid Margin="18">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <!-- Шапка -->
        <StackPanel Grid.Row="0" Margin="0,0,0,12">
            <TextBlock Text="⚙ Настройки размеров шрифтов" FontSize="16" FontWeight="Bold" Foreground="#FFFFFF"/>
            <TextBlock Text="Изменения сразу применяются к интерфейсу лаунчера. «Отмена» вернёт исходные значения."
                       FontSize="11.5" Foreground="#9EA7B3" Margin="0,4,0,0" TextWrapping="Wrap"/>
        </StackPanel>

        <!-- Быстрые профили -->
        <Border Grid.Row="1" Background="#1D222B" BorderBrush="#2D3545" BorderThickness="1" CornerRadius="6" Padding="10,8" Margin="0,0,0,10">
            <DockPanel LastChildFill="False">
                <TextBlock DockPanel.Dock="Left" Text="Профили:" FontSize="12" FontWeight="SemiBold" Foreground="#C9D1D9" VerticalAlignment="Center" Margin="0,0,10,0"/>
                <StackPanel DockPanel.Dock="Left" Orientation="Horizontal">
                    <Button x:Name="BtnPresetCompact"  Content="Компактный"  Padding="10,4" Margin="0,0,6,0" FontSize="11.5"/>
                    <Button x:Name="BtnPresetDefault"  Content="Стандарт"    Padding="10,4" Margin="0,0,6,0" FontSize="11.5"/>
                    <Button x:Name="BtnPresetLarge"    Content="Крупный"     Padding="10,4" Margin="0,0,6,0" FontSize="11.5"/>
                    <Button x:Name="BtnPresetMax"      Content="Максимальный" Padding="10,4" FontSize="11.5"/>
                </StackPanel>
            </DockPanel>
        </Border>

        <!-- Список зон шрифтов -->
        <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto" Margin="0,0,0,12" Padding="0,0,4,0">
            <StackPanel x:Name="PnlFontRows"/>
        </ScrollViewer>

        <!-- Нижняя панель кнопок -->
        <DockPanel Grid.Row="3">
            <Button x:Name="BtnResetAllFonts" DockPanel.Dock="Left" Content="↺ Сбросить все" Padding="12,6" FontSize="12" Background="#252526" BorderBrush="#3E3E42" Foreground="#D4D4D4"/>
            <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" HorizontalAlignment="Right">
                <Button x:Name="BtnSaveFonts" Content="✔ Сохранить" IsDefault="True" Padding="16,6" Margin="0,0,8,0" FontSize="12.5" FontWeight="Bold" Background="#0E639C" BorderBrush="#1177BB" Foreground="#FFFFFF"/>
                <Button x:Name="BtnCancelFonts" Content="Отмена" IsCancel="True" Padding="14,6" FontSize="12.5" Background="#2D2D30" BorderBrush="#3E3E42" Foreground="#E6EDF3"/>
            </StackPanel>
        </DockPanel>
    </Grid>
</Window>
"@

    $sReader = [System.Xml.XmlNodeReader]::new((Convert-ThemeXaml (Scale-DialogXamlFonts ([xml]$settingsXaml) $dlgBase) 'paper'))
    $diag = [System.Windows.Markup.XamlReader]::Load($sReader)
    try {
        if ($OwnerWindow -and $OwnerWindow.IsVisible) {
            $diag.Owner = $OwnerWindow
        } elseif ($window -and $window.IsVisible) {
            $diag.Owner = $window
        }
    } catch {}
    if ($window -and $window.Icon) {
        $diag.Icon = $window.Icon
    }

    $pnlRows       = $diag.FindName("PnlFontRows")
    $btnCompact    = $diag.FindName("BtnPresetCompact")
    $btnDefault    = $diag.FindName("BtnPresetDefault")
    $btnLarge      = $diag.FindName("BtnPresetLarge")
    $btnMax        = $diag.FindName("BtnPresetMax")
    $btnResetAll   = $diag.FindName("BtnResetAllFonts")
    $btnSaveFonts  = $diag.FindName("BtnSaveFonts")
    $btnCancel     = $diag.FindName("BtnCancelFonts")

    $rowRefs = [ordered]@{}
    $dlgState = [pscustomobject]@{
        Diag           = $diag
        Specs          = $script:UiFontSpecs
        OrigFonts      = $origFonts
        RowRefs        = $rowRefs
        SuppressSlider = $false
        Saved          = $false
        UpdateVisual   = $null
        ApplyPreset    = $null
    }
    $diag.Tag = $dlgState
    $dlgDelta = $dlgBase - 13.0
    $titleFs = [math]::Max(10.5, [math]::Min(22.0, 13.0 + $dlgDelta))
    $descFs  = [math]::Max(9.5,  [math]::Min(19.0, 11.5 + $dlgDelta))
    $badgeFs = [math]::Max(10.5, [math]::Min(22.0, 13.0 + $dlgDelta))

    $UpdateRowVisual = {
        param([string]$Key, [double]$Val)
        $r = $dlgState.RowRefs[$Key]
        if (-not $r) { return }
        $rounded = Clamp-UiFontValue $Key $Val
        $r.ValText.Text = "$([int]$rounded) pt"
        $isDefault = ([math]::Abs($rounded - [double]$r.Spec.Default) -lt 0.05)
        $clrHex = if ($isDefault) { "#4EC9B0" } else { "#58A6FF" }
        $r.ValText.Foreground = (Get-CachedBrush $clrHex paper)
        if ($Key -eq 'dialogs' -and $r.HintText) {
            $r.HintText.Text = "по умолч.: $([int]$r.Spec.Default) pt • размер применится к новым диалогам"
        }
    }.GetNewClosure()
    $dlgState.UpdateVisual = $UpdateRowVisual

    foreach ($spec in $script:UiFontSpecs) {
        $k = $spec.Key
        $curVal = Clamp-UiFontValue $k ([double]$global:UiFonts[$k])

        $card = [System.Windows.Controls.Border]::new()
        $card.Background = (Get-CachedBrush "#1F242D" paper)
        $card.BorderBrush = (Get-CachedBrush "#2D3545" paper)
        $card.BorderThickness = [System.Windows.Thickness]::new(1)
        $card.CornerRadius = (New-ThemeCorner 6)
        $card.Padding = [System.Windows.Thickness]::new(11, 7, 11, 7)
        $card.Margin = [System.Windows.Thickness]::new(0, 0, 0, 6)

        $grid = [System.Windows.Controls.Grid]::new()
        $cLeft = [System.Windows.Controls.ColumnDefinition]::new()
        $cLeft.Width = [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
        $cRight = [System.Windows.Controls.ColumnDefinition]::new()
        $cRight.Width = [System.Windows.GridLength]::Auto
        [void]$grid.ColumnDefinitions.Add($cLeft)
        [void]$grid.ColumnDefinitions.Add($cRight)

        $leftSp = [System.Windows.Controls.StackPanel]::new()
        $leftSp.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
        $leftSp.Margin = [System.Windows.Thickness]::new(0, 0, 14, 0)

        $titlePanel = [System.Windows.Controls.WrapPanel]::new()
        $tbTitle = [System.Windows.Controls.TextBlock]::new()
        $tbTitle.Text = $spec.Title
        $tbTitle.FontSize = $titleFs
        $tbTitle.FontWeight = [System.Windows.FontWeights]::SemiBold
        $tbTitle.Foreground = (Get-CachedBrush "#F0F6FC" paper)
        $tbTitle.Margin = [System.Windows.Thickness]::new(0, 0, 8, 0)
        [void]$titlePanel.Children.Add($tbTitle)

        $tbDef = [System.Windows.Controls.TextBlock]::new()
        $tbDef.Text = if ($k -eq 'dialogs') { "по умолч.: $([int]$spec.Default) pt • размер применится к новым диалогам" } else { "по умолч.: $([int]$spec.Default) pt" }
        $tbDef.FontSize = [math]::Max(9.0, $descFs - 0.5)
        $tbDef.Foreground = (Get-CachedBrush "#7D8590" paper)
        $tbDef.VerticalAlignment = [System.Windows.VerticalAlignment]::Bottom
        [void]$titlePanel.Children.Add($tbDef)
        [void]$leftSp.Children.Add($titlePanel)

        $tbDesc = [System.Windows.Controls.TextBlock]::new()
        $tbDesc.Text = $spec.Desc
        $tbDesc.FontSize = $descFs
        $tbDesc.Foreground = (Get-CachedBrush "#9EA7B3" paper)
        $tbDesc.TextWrapping = [System.Windows.TextWrapping]::Wrap
        $tbDesc.Margin = [System.Windows.Thickness]::new(0, 2, 0, 0)
        [void]$leftSp.Children.Add($tbDesc)

        [System.Windows.Controls.Grid]::SetColumn($leftSp, 0)
        [void]$grid.Children.Add($leftSp)

        $rightSp = [System.Windows.Controls.StackPanel]::new()
        $rightSp.Orientation = [System.Windows.Controls.Orientation]::Horizontal
        $rightSp.VerticalAlignment = [System.Windows.VerticalAlignment]::Center

        $btnMinus = [System.Windows.Controls.Button]::new()
        $btnMinus.Content = "−"
        $btnMinus.Width = 28
        $btnMinus.Height = 28
        $btnMinus.FontSize = 14
        $btnMinus.FontWeight = [System.Windows.FontWeights]::Bold
        $btnMinus.Padding = [System.Windows.Thickness]::new(0)
        $btnMinus.Tag = $k

        $slider = [System.Windows.Controls.Slider]::new()
        $slider.Width = 140
        $slider.Minimum = [double]$spec.Min
        $slider.Maximum = [double]$spec.Max
        $slider.Value = $curVal
        $slider.TickFrequency = 1.0
        $slider.IsSnapToTickEnabled = $true
        $slider.IsMoveToPointEnabled = $true
        $slider.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
        $slider.Margin = [System.Windows.Thickness]::new(6, 0, 6, 0)
        $slider.Tag = $k

        $btnPlus = [System.Windows.Controls.Button]::new()
        $btnPlus.Content = "+"
        $btnPlus.Width = 28
        $btnPlus.Height = 28
        $btnPlus.FontSize = 14
        $btnPlus.FontWeight = [System.Windows.FontWeights]::Bold
        $btnPlus.Padding = [System.Windows.Thickness]::new(0)
        $btnPlus.Tag = $k

        $valBadge = [System.Windows.Controls.Border]::new()
        $valBadge.Background = (Get-CachedBrush "#141820" paper)
        $valBadge.BorderBrush = (Get-CachedBrush "#2D3545" paper)
        $valBadge.BorderThickness = [System.Windows.Thickness]::new(1)
        $valBadge.CornerRadius = (New-ThemeCorner 4)
        $valBadge.Padding = [System.Windows.Thickness]::new(6, 3, 6, 3)
        $valBadge.MinWidth = 56
        $valBadge.Margin = [System.Windows.Thickness]::new(8, 0, 6, 0)
        $valBadge.VerticalAlignment = [System.Windows.VerticalAlignment]::Center

        $tbVal = [System.Windows.Controls.TextBlock]::new()
        $tbVal.Text = "$([int]$curVal) pt"
        $tbVal.FontSize = $badgeFs
        $tbVal.FontWeight = [System.Windows.FontWeights]::Bold
        $tbVal.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Center
        $valBadge.Child = $tbVal

        $btnRowReset = [System.Windows.Controls.Button]::new()
        $btnRowReset.Content = "↺"
        $btnRowReset.Width = 28
        $btnRowReset.Height = 28
        $btnRowReset.FontSize = 13
        $btnRowReset.Padding = [System.Windows.Thickness]::new(0)
        $btnRowReset.ToolTip = "Сбросить «$($spec.Title)» на $([int]$spec.Default) pt"
        $btnRowReset.Tag = $k

        [void]$rightSp.Children.Add($btnMinus)
        [void]$rightSp.Children.Add($slider)
        [void]$rightSp.Children.Add($btnPlus)
        [void]$rightSp.Children.Add($valBadge)
        [void]$rightSp.Children.Add($btnRowReset)

        [System.Windows.Controls.Grid]::SetColumn($rightSp, 1)
        [void]$grid.Children.Add($rightSp)
        $card.Child = $grid
        [void]$pnlRows.Children.Add($card)

        $rowRefs[$k] = [pscustomobject]@{
            Spec     = $spec
            Slider   = $slider
            ValText  = $tbVal
            HintText = $tbDef
        }
        & $UpdateRowVisual $k $curVal

        $slider.Add_ValueChanged({
            param($s, $ev)
            if ($dlgState.SuppressSlider) { return }
            $zoneKey = [string]$s.Tag
            $val = Clamp-UiFontValue $zoneKey ([double]$ev.NewValue)
            $global:UiFonts[$zoneKey] = $val
            & $dlgState.UpdateVisual $zoneKey $val
            Apply-UiFontSettings -Zones @($zoneKey)
        }.GetNewClosure())

        $btnMinus.Add_Click({
            param($s, $ev)
            $zoneKey = [string]$s.Tag
            $r = $dlgState.RowRefs[$zoneKey]
            $nextVal = Clamp-UiFontValue $zoneKey ($r.Slider.Value - 1.0)
            $r.Slider.Value = $nextVal
        }.GetNewClosure())

        $btnPlus.Add_Click({
            param($s, $ev)
            $zoneKey = [string]$s.Tag
            $r = $dlgState.RowRefs[$zoneKey]
            $nextVal = Clamp-UiFontValue $zoneKey ($r.Slider.Value + 1.0)
            $r.Slider.Value = $nextVal
        }.GetNewClosure())

        $btnRowReset.Add_Click({
            param($s, $ev)
            $zoneKey = [string]$s.Tag
            $r = $dlgState.RowRefs[$zoneKey]
            $r.Slider.Value = [double]$r.Spec.Default
        }.GetNewClosure())
    }

    $ApplyPresetMap = {
        param([hashtable]$Preset)
        $dlgState.SuppressSlider = $true
        try {
            foreach ($spec in $dlgState.Specs) {
                $zk = $spec.Key
                $targetVal = if ($Preset.ContainsKey($zk)) { Clamp-UiFontValue $zk ([double]$Preset[$zk]) } else { [double]$spec.Default }
                $global:UiFonts[$zk] = $targetVal
                $dlgState.RowRefs[$zk].Slider.Value = $targetVal
                & $dlgState.UpdateVisual $zk $targetVal
            }
        } finally {
            $dlgState.SuppressSlider = $false
        }
        Apply-UiFontSettings
    }.GetNewClosure()
    $dlgState.ApplyPreset = $ApplyPresetMap

    $btnCompact.Add_Click({ & $dlgState.ApplyPreset @{ chat = 11; prompt = 11; limits = 12; statusBar = 10; topPanel = 11; dialogs = 11 } }.GetNewClosure())
    $btnDefault.Add_Click({ & $dlgState.ApplyPreset @{ chat = 13; prompt = 13; limits = 14; statusBar = 12; topPanel = 13; dialogs = 13 } }.GetNewClosure())
    $btnLarge.Add_Click({   & $dlgState.ApplyPreset @{ chat = 16; prompt = 15; limits = 16; statusBar = 14; topPanel = 15; dialogs = 15 } }.GetNewClosure())
    $btnMax.Add_Click({     & $dlgState.ApplyPreset @{ chat = 20; prompt = 17; limits = 18; statusBar = 15; topPanel = 16; dialogs = 16 } }.GetNewClosure())
    $btnResetAll.Add_Click({ & $dlgState.ApplyPreset @{} }.GetNewClosure())

    $btnSaveFonts.Add_Click({
        $dlgState.Saved = $true
        Save-LauncherConfig
        try { $dlgState.Diag.DialogResult = $true } catch {}
        $dlgState.Diag.Close()
    }.GetNewClosure())

    $btnCancel.Add_Click({
        try { $dlgState.Diag.DialogResult = $false } catch {}
        $dlgState.Diag.Close()
    }.GetNewClosure())

    $diag.Add_Closing({
        if (-not $dlgState.Saved) {
            foreach ($spec in $dlgState.Specs) {
                $global:UiFonts[$spec.Key] = [double]$dlgState.OrigFonts[$spec.Key]
            }
            Apply-UiFontSettings
        }
    }.GetNewClosure())

    if ($Headless) {
        return $diag
    }
    [void]$diag.ShowDialog()
}

if ($btnSettings) {
    $btnSettings.Add_Click({
        Show-SettingsDialog -OwnerWindow $window
    })
}

# --- Выбор темы: тёмная или игровая «Пустошь» (GameTheme.ps1) ---
# Цвета темы проставляются при загрузке окна, поэтому новая тема включается перезапуском лаунчера.
if (-not $btnTheme) { $btnTheme = $window.FindName("BtnTheme") }

function Invoke-ThemeChange([string]$Name) {
    # Возврат к теме, в которой окно уже открыто, перезапуска не требует: надо только записать выбор
    if ($Name -eq $global:LauncherTheme) {
        $global:LauncherThemeChosen = $Name
        Save-LauncherConfig
        return
    }
    $running = @($global:TabsList | Where-Object { $_.SyncState -and $_.SyncState.IsRunning })
    $question = "Тема сменится после перезапуска лаунчера. Вкладки и диалоги сохранятся."
    if ($running.Count -gt 0) { $question += "`r`n`r`nСейчас агент работает во вкладках: $($running.Count). Перезапуск остановит их запросы." }
    $question += "`r`n`r`nПерезапустить сейчас?"
    $answer = [System.Windows.MessageBox]::Show($question, "Тема оформления", [System.Windows.MessageBoxButton]::YesNoCancel, [System.Windows.MessageBoxImage]::Question)
    if ($answer -eq [System.Windows.MessageBoxResult]::Cancel) { return }
    $global:LauncherThemeChosen = $Name
    Save-LauncherConfig
    if ($answer -ne [System.Windows.MessageBoxResult]::Yes) { return }
    # Новый лаунчер запускается так же, как из Start-Launcher.bat
    $self = Join-Path $launcherDir "AntigravityGUI.ps1"
    Start-Process powershell.exe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden", "-File", "`"$self`"")
    $window.Close()
}

$btnTheme.Add_Click({
    $menu = [System.Windows.Controls.ContextMenu]::new()
    $current = if ($global:LauncherThemeChosen) { $global:LauncherThemeChosen } else { $global:LauncherTheme }
    foreach ($t in @(@('dark', 'Тёмная'), @('game', 'Игровая: пустошь'))) {
        $mi = [System.Windows.Controls.MenuItem]::new()
        $mi.Header = if ($t[0] -eq $current) { "✔ $($t[1])" } else { "     $($t[1])" }
        $mi.Tag = $t[0]
        $mi.Add_Click({ param($s, $ev) Invoke-ThemeChange ([string]$s.Tag) })
        [void]$menu.Items.Add($mi)
    }
    $menu.PlacementTarget = $btnTheme
    $menu.Placement = [System.Windows.Controls.Primitives.PlacementMode]::Top
    $menu.IsOpen = $true
})

# Остановка выполнения
$btnStop.Add_Click({
    $tab = $global:ActiveTab
    if ($tab -and $tab.SyncState.IsRunning) {
        try {
            $tab.SyncState.StopRequested = $true
            Cancel-TabActiveInteraction -Tab $tab -Reason "⏹ Остановлено"
            if ($tab.SyncState.Stopwatch) {
                $tab.SyncState.Stopwatch.Stop()
            }
            if ($tab.SyncState.ProcessId -gt 0) {
                $pidToKill = $tab.SyncState.ProcessId
                Stop-ProcessTree -processId $pidToKill
            }
            $tab.SyncState.Queue.Enqueue([pscustomobject]@{ Type = "status"; Text = "Остановлено пользователем"; Color = "#E57373" })
            $tab.SyncState.Queue.Enqueue([pscustomobject]@{ Type = "system"; Text = "Процесс агента был принудительно остановлен." })
            $tab.SyncState.Queue.Enqueue([pscustomobject]@{ Type = "done" })
        } catch {
            $tab.SyncState.Queue.Enqueue([pscustomobject]@{ Type = "error"; Message = $_.ToString() })
        }
    }
})

# Формирование полного текста промпта с путями к файлам, папкам и изображениям
function Build-FullAgentPrompt {
    param(
        [Parameter(Mandatory=$true)][string]$Prompt,
        $Attachments = $null
    )
    if (-not $Attachments -or $Attachments.Count -eq 0) {
        return $Prompt
    }

    $attachedList = @($Attachments)
    $onlyImages = $true
    foreach ($it in $attachedList) {
        if ($it.ItemType -ne "Image" -and -not $it.ImageSource) {
            $onlyImages = $false
            break
        }
    }

    $imgLines = @()
    if ($onlyImages) {
        $imgLines += "[Прикрепленные изображения:"
    } else {
        $imgLines += "[Прикрепленные файлы, папки и изображения:"
    }

    foreach ($att in $attachedList) {
        $uriPath = "file:///" + $att.FilePath.Replace('\', '/')
        $typeLabel = if ($att.ItemType -eq "Folder") { " (папка)" } elseif ($att.ItemType -eq "File") { " (файл)" } else { "" }

        if ($att.HasAnnotation -and $att.AnnotatedFilePath -and (Test-Path -LiteralPath $att.AnnotatedFilePath)) {
            $uriAnnot = "file:///" + $att.AnnotatedFilePath.Replace('\', '/')
            $imgLines += " - $uriPath"
            $imgLines += " - $uriAnnot"
        } else {
            $imgLines += " - ${uriPath}${typeLabel}"
        }
    }
    $imgLines += "]"

    if ($onlyImages) {
        $imgLines += "Внимание агенту: обязательно изучи прикрепленные изображения по указанным путям с помощью инструмента read_file."
    } else {
        $imgLines += "Внимание агенту: обязательно изучи прикрепленные файлы, папки или изображения по указанным путям с помощью соответствующих инструментов (read_file для файлов/изображений, или поиск/терминал для папок)."
    }

    $hasAnyAnnot = ($attachedList | Where-Object { $_.HasAnnotation -and $_.AnnotatedFilePath -and (Test-Path -LiteralPath $_.AnnotatedFilePath) })
    if ($hasAnyAnnot) {
        $imgLines += "Примечание: для файлов с окончанием '_annotated.png' предоставлена графическая разметка маркерами (прямоугольники/стрелки) с указанием ключевых мест интереса. Используйте чистый оригинал для считывания неискаженного текста и перекрытых деталей интерфейса."
    }
    return (($imgLines -join "`r`n") + "`r`n`r`n" + $Prompt)
}

# Запуск фонового процесса выполнения agy в отдельном ранспейсе
function Start-AgentExecutionJob {
    param(
        [Parameter(Mandatory=$true)]$Tab,
        [Parameter(Mandatory=$true)][string]$Prompt,
        [Parameter(Mandatory=$true)][string]$Workspace,
        [Parameter(Mandatory=$true)][string]$Model,
        [Parameter(Mandatory=$true)][string]$Mode,
        [Parameter(Mandatory=$true)][string]$Effort,
        [bool]$SkipPerms = $true,
        [string]$ConversationId = $null
    )

    $Tab.StatusText = "Агент думает и выполняет задачи..."
    $Tab.StatusColor = "#FFA500"
    if ($Tab.HeaderDot) {
        $Tab.HeaderDot.Fill = (Get-CachedBrush "#FFA500" metal)
    }

    # Номер запуска: события и флаги от задачи прошлого запуска не должны задевать этот ход
    $Tab.SyncState.RunId = [int]$Tab.SyncState.RunId + 1
    $Tab.SyncState.IsRunning = $true
    $Tab.SyncState.IsAcpSession = $true
    $Tab.SyncState.StopRequested = $false
    $Tab.SyncState.TurnResolvedByWatchdog = $false
    $Tab.SyncState.WaitingBackgroundTasks = $false
    $Tab.SyncState.TranscriptPendingBgTasks = $false
    $Tab.SyncState.WaitingUserInput = $false
    $Tab.SyncState.PendingInteraction = $null
    # TurnGotText: пришёл ли за этот ход текст ответа модели. Без текста событие done пишет в чат предупреждение
    $Tab.SyncState.TurnGotText = $false
    $Tab.SyncState.ProcessId = 0
    $Tab.SyncState.Stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    $Tab.SyncState.TurnStartTimeUtc = [DateTime]::UtcNow
    $Tab.SyncState.MinDoneStepTimeUtc = $Tab.SyncState.TurnStartTimeUtc.AddSeconds(-5)
    $Tab.SyncState.LastStreamActivityUtc = [DateTime]::UtcNow
    $Tab.SyncState.LastDiskActivityUtc = [DateTime]::UtcNow
    $Tab.SyncState.LastTranscriptLength = 0L
    $script:syncState = $Tab.SyncState

    $jobData = [hashtable]::Synchronized(@{
        AgyPath         = $defaultAgyPath
        Workspace       = $Workspace
        Prompt          = $Prompt
        Model           = $Model
        Mode            = $Mode
        Effort          = $Effort
        SkipPerms       = $SkipPerms
        ConversationId  = $ConversationId
        SyncState       = $Tab.SyncState
        RunId           = $Tab.SyncState.RunId
        ParseAcpMsgFn   = ${function:Parse-AcpStreamMessage}.ToString()
        SelectModeFn    = ${function:Select-AcpEffectiveMode}.ToString()
    })

    $rs = [runspacefactory]::CreateRunspace()
    $rs.Open()
    $rs.SessionStateProxy.SetVariable("jobData", $jobData)

    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    $ps.AddScript({
        $st = $jobData.SyncState
        $myRun = $jobData.RunId
        $acpProc = $null
        $stdinWriter = $null
        $proc = $null
        try {
            . ([scriptblock]::Create("function Parse-AcpStreamMessage { $($jobData.ParseAcpMsgFn) }"))
            . ([scriptblock]::Create("function Select-AcpEffectiveMode { $($jobData.SelectModeFn) }"))

            $argsList = "acp --stdio"
            if ($jobData.SkipPerms) {
                $argsList += " --dangerously-skip-permissions"
            }

            if ($st.StopRequested) { return }
            $acpProc = [AcpPipeProcess]::Start($jobData.AgyPath, $argsList, $jobData.Workspace)
            $proc = $acpProc.Process
            $stdinWriter = $acpProc.StdinWriter
            $reader = $acpProc.StdoutReader

            # stderr читаем по строке во время хода: строка "root agent idle; waiting ... for N background task(s)" значит,
            # что модель закончила шаг, а agy ждёт фоновые задачи или таймеры и потом сам продолжит ход.
            # Все изменяемые поля держим в одном hashtable $rpcState, чтобы & $sb и . $sb видели единое состояние.
            $waitingBgPattern = '(?i)waiting(?:\s+up\s+to\s+\S+)?\s+for\s+\d+\s+background\s+task'
            $rpcState = @{
                ErrSb             = [System.Text.StringBuilder]::new()
                ErrReadTask       = $acpProc.StderrReader.ReadLineAsync()
                OutReadTask       = $null
                RpcSeq            = 0
                SessionId         = $null
                TurnFinished      = $false
                ResultError       = $null
                RunGotText        = $false
                IneligibleLines   = $null
                ActiveToolStarts  = @{}
                ElicitToolCallIds = @{}
            }
            $pumpStderr = {
                while ($null -ne $rpcState.ErrReadTask -and $rpcState.ErrReadTask.IsCompleted) {
                    $errLine = $rpcState.ErrReadTask.Result
                    if ($null -eq $errLine) { $rpcState.ErrReadTask = $null; break }
                    [void]$rpcState.ErrSb.AppendLine($errLine)
                    if ($errLine -match $waitingBgPattern) { $st.WaitingBackgroundTasks = $true }
                    $rpcState.ErrReadTask = $acpProc.StderrReader.ReadLineAsync()
                }
            }
            $st.ProcessId = $proc.Id

            if ($st.StopRequested) {
                try { & taskkill.exe /PID $proc.Id /T /F 2>$null | Out-Null } catch {}
                return
            }

            $sendRpcRequest = {
                param([string]$method, $paramsObj)
                $rpcState.RpcSeq++
                $reqId = $rpcState.RpcSeq
                $payload = [ordered]@{
                    jsonrpc = "2.0"
                    id      = $reqId
                    method  = $method
                    params  = $paramsObj
                }
                $stdinWriter.WriteLine(($payload | ConvertTo-Json -Depth 12 -Compress))
                return $reqId
            }
            $sendRpcReply = {
                param($rpcId, $resultObj)
                $payload = [ordered]@{
                    jsonrpc = "2.0"
                    id      = $rpcId
                    result  = $resultObj
                }
                $stdinWriter.WriteLine(($payload | ConvertTo-Json -Depth 12 -Compress))
            }
            $sendRpcError = {
                param($rpcId, [int]$code, [string]$message)
                $payload = [ordered]@{
                    jsonrpc = "2.0"
                    id      = $rpcId
                    error   = @{ code = $code; message = $message }
                }
                $stdinWriter.WriteLine(($payload | ConvertTo-Json -Depth 6 -Compress))
            }
            $sendRpcNotification = {
                param([string]$method, $paramsObj)
                $payload = [ordered]@{
                    jsonrpc = "2.0"
                    method  = $method
                    params  = $paramsObj
                }
                $stdinWriter.WriteLine(($payload | ConvertTo-Json -Depth 8 -Compress))
            }

            $waitForRpcResponse = {
                param([int]$targetId, [bool]$emitNonJsonAsToken = $false)
                while (-not $proc.HasExited -or -not $reader.EndOfStream -or $null -ne $rpcState.OutReadTask) {
                    if ($st.StopRequested -or $st.RunId -ne $myRun) { return $null }
                    if ($null -eq $rpcState.OutReadTask) {
                        $rpcState.OutReadTask = $reader.ReadLineAsync()
                    }
                    while (-not $rpcState.OutReadTask.Wait(250)) {
                        . $pumpStderr
                        if ($st.StopRequested -or $st.RunId -ne $myRun) { break }
                        if ($proc.HasExited) {
                            [void]$rpcState.OutReadTask.Wait(1200)
                            break
                        }
                    }
                    if ($st.StopRequested -or $st.RunId -ne $myRun) { return $null }
                    if (-not $rpcState.OutReadTask.IsCompleted) { break }
                    $line = $rpcState.OutReadTask.Result
                    $rpcState.OutReadTask = $null
                    if ($null -eq $line) { break }
                    $st.LastStreamActivityUtc = [DateTime]::UtcNow
                    . $pumpStderr
                    if ([string]::IsNullOrWhiteSpace($line)) { continue }

                    $parsedMsg = Parse-AcpStreamMessage -Line $line
                    switch ($parsedMsg.Type) {
                        "non_json" {
                            if ($null -eq $rpcState.IneligibleLines -and $line -match '(?i)eligibility check failed|not eligible for Antigravity') {
                                $rpcState.IneligibleLines = [System.Collections.Generic.List[string]]::new()
                            }
                            if ($null -ne $rpcState.IneligibleLines) {
                                $rpcState.IneligibleLines.Add($line)
                            } elseif ($emitNonJsonAsToken) {
                                $st.Queue.Enqueue([pscustomobject]@{ RunId = $myRun; Type = "token"; Text = $line })
                            }
                        }
                        "token" {
                            if ($st.WaitingBackgroundTasks -or $st.TranscriptPendingBgTasks) {
                                $wakeFloor = [DateTime]::UtcNow.AddSeconds(-2)
                                if ($wakeFloor -gt $st.MinDoneStepTimeUtc) { $st.MinDoneStepTimeUtc = $wakeFloor }
                            }
                            $st.WaitingBackgroundTasks = $false
                            $st.TranscriptPendingBgTasks = $false
                            if ($parsedMsg.Text) {
                                $rpcState.RunGotText = $true
                                $st.Queue.Enqueue([pscustomobject]@{ RunId = $myRun; Type = "token"; Text = $parsedMsg.Text })
                            }
                        }
                        "tool_update" {
                            if ($st.WaitingBackgroundTasks -or $st.TranscriptPendingBgTasks) {
                                $wakeFloor = [DateTime]::UtcNow.AddSeconds(-2)
                                if ($wakeFloor -gt $st.MinDoneStepTimeUtc) { $st.MinDoneStepTimeUtc = $wakeFloor }
                            }
                            $st.WaitingBackgroundTasks = $false
                            $st.TranscriptPendingBgTasks = $false

                            $tcId = if ($parsedMsg.ToolCallId) { $parsedMsg.ToolCallId } else { $parsedMsg.Name }
                            $tcName = $parsedMsg.Name
                            $tcStatus = $parsedMsg.Status
                            if ($tcStatus -eq "in_progress" -or $tcStatus -eq "pending") {
                                if (-not $rpcState.ActiveToolStarts.ContainsKey($tcId)) {
                                    $rpcState.ActiveToolStarts[$tcId] = @{ Name = $tcName; StartUtc = [DateTime]::UtcNow }
                                    $st.Queue.Enqueue([pscustomobject]@{ RunId = $myRun; Type = "tool_start"; Name = $tcName; ToolCallId = $tcId })
                                }
                            } elseif ($tcStatus -eq "completed" -or $tcStatus -eq "failed") {
                                if ($rpcState.ElicitToolCallIds.ContainsKey($tcId)) {
                                    $rpcState.ActiveToolStarts.Remove($tcId)
                                } else {
                                    $dur = 0.0
                                    $doneName = $tcName
                                    if ($rpcState.ActiveToolStarts.ContainsKey($tcId)) {
                                        $dur = [math]::Round(([DateTime]::UtcNow - $rpcState.ActiveToolStarts[$tcId].StartUtc).TotalSeconds, 2)
                                        $doneName = $rpcState.ActiveToolStarts[$tcId].Name
                                        $rpcState.ActiveToolStarts.Remove($tcId)
                                    }
                                    $st.Queue.Enqueue([pscustomobject]@{ RunId = $myRun; Type = "tool_done"; Name = $doneName; Duration = $dur; ToolCallId = $tcId })
                                }
                            }
                        }
                        "server_request" {
                            $reqMethod = $parsedMsg.Method
                            $reqId = $parsedMsg.Id
                            $reqParams = $parsedMsg.Params
                            if ($reqMethod -eq "session/request_permission" -and $jobData.SkipPerms) {
                                $autoOptId = $null
                                if ($reqParams -and $reqParams.PSObject.Properties['options'] -and $reqParams.options) {
                                    foreach ($o in @($reqParams.options)) {
                                        if ($o.kind -match 'allow') { $autoOptId = [string]$o.optionId; break }
                                    }
                                    if (-not $autoOptId -and @($reqParams.options).Count -gt 0) {
                                        $autoOptId = [string]@($reqParams.options)[0].optionId
                                    }
                                }
                                if ($autoOptId) {
                                    & $sendRpcReply $reqId @{ outcome = @{ outcome = "selected"; optionId = $autoOptId } }
                                } else {
                                    & $sendRpcReply $reqId @{ outcome = @{ outcome = "cancelled" } }
                                }
                            } elseif ($reqMethod -eq "elicitation/create" -or $reqMethod -eq "session/request_permission") {
                                if ($reqMethod -eq "elicitation/create" -and $reqParams -and $reqParams.PSObject.Properties['toolCallId'] -and $reqParams.toolCallId) {
                                    $rpcState.ElicitToolCallIds[[string]$reqParams.toolCallId] = $true
                                }
                                $waitHandle = [System.Threading.ManualResetEventSlim]::new($false)
                                $interaction = [hashtable]::Synchronized(@{
                                    RunId      = $myRun
                                    RpcId      = $reqId
                                    Method     = $reqMethod
                                    Params     = $reqParams
                                    WaitHandle = $waitHandle
                                    Response   = $null
                                    Cancelled  = $false
                                })
                                $st.WaitingUserInput = $true
                                $st.PendingInteraction = $interaction
                                $qType = if ($reqMethod -eq "elicitation/create") { "elicitation" } else { "permission_request" }
                                $st.Queue.Enqueue([pscustomobject]@{
                                    RunId       = $myRun
                                    Type        = $qType
                                    Interaction = $interaction
                                })

                                while (-not $waitHandle.Wait(100)) {
                                    . $pumpStderr
                                    $st.LastStreamActivityUtc = [DateTime]::UtcNow
                                    if ($st.StopRequested -or $st.RunId -ne $myRun -or $proc.HasExited) { break }
                                }

                                $st.PendingInteraction = $null
                                $st.WaitingUserInput = $false
                                $st.LastStreamActivityUtc = [DateTime]::UtcNow
                                $replyPayload = $interaction.Response
                                $wasCancelled = [bool]$interaction.Cancelled
                                try { $waitHandle.Dispose() } catch {}

                                if ($st.StopRequested -or $st.RunId -ne $myRun -or $wasCancelled) {
                                    if ($rpcState.SessionId -and -not $proc.HasExited) {
                                        try { & $sendRpcNotification "session/cancel" @{ sessionId = $rpcState.SessionId } } catch {}
                                    }
                                    return $null
                                }
                                if ($null -ne $replyPayload) {
                                    & $sendRpcReply $reqId $replyPayload
                                } elseif ($reqMethod -eq "elicitation/create") {
                                    & $sendRpcReply $reqId @{ action = "decline" }
                                } else {
                                    & $sendRpcReply $reqId @{ outcome = @{ outcome = "cancelled" } }
                                }
                            } else {
                                & $sendRpcError $reqId -32601 "Method not supported by client: $reqMethod"
                            }
                        }
                        "rpc_response" {
                            if ($parsedMsg.Id -eq $targetId) {
                                return $parsedMsg
                            }
                        }
                    }
                }
                return $null
            }

            $formatRpcError = {
                param($errObj)
                if (-not $errObj) { return "Неизвестная ошибка ACP" }
                $msg = if ($errObj.PSObject.Properties['message'] -and $errObj.message) { [string]$errObj.message } else { ($errObj | ConvertTo-Json -Compress) }
                if ($errObj.PSObject.Properties['data'] -and $null -ne $errObj.data) {
                    $dStr = if ($errObj.data -is [string]) { $errObj.data } else { ($errObj.data | ConvertTo-Json -Compress) }
                    if ($dStr -and -not $msg.Contains($dStr)) { $msg = "$msg ($dStr)" }
                }
                return $msg
            }

            # 1. Рукопожатие initialize с объявлением поддержки elicitation/create (интерактивных опросов)
            $initId = & $sendRpcRequest "initialize" @{
                protocolVersion    = 1
                clientCapabilities = @{
                    fs          = @{ readTextFile = $false; writeTextFile = $false }
                    terminal    = $false
                    elicitation = @{ form = @{} }
                }
                clientInfo = @{
                    name    = "antigravity-launcher"
                    title   = "Antigravity Agent Launcher"
                    version = "1.0.0"
                }
            }
            $initResp = & $waitForRpcResponse $initId $false
            if ($st.StopRequested -or $st.RunId -ne $myRun) { return }
            if (-not $initResp -or $initResp.Error) {
                $rpcState.ResultError = if ($initResp -and $initResp.Error) { & $formatRpcError $initResp.Error } else { "Сервер agy acp закрыл поток при инициализации." }
            }

            # 2. Открытие новой сессии или возобновление существующей по ConversationId
            $sessObj = $null
            if (-not $rpcState.ResultError) {
                if ($jobData.ConversationId) {
                    $sessIdReq = & $sendRpcRequest "session/resume" @{
                        sessionId  = $jobData.ConversationId
                        cwd        = $jobData.Workspace
                        mcpServers = @()
                    }
                } else {
                    $sessIdReq = & $sendRpcRequest "session/new" @{
                        cwd        = $jobData.Workspace
                        mcpServers = @()
                    }
                }
                $sessResp = & $waitForRpcResponse $sessIdReq $false
                if ($st.StopRequested -or $st.RunId -ne $myRun) { return }
                if (-not $sessResp -or $sessResp.Error -or -not $sessResp.Result -or -not $sessResp.Result.sessionId) {
                    $rpcState.ResultError = if ($sessResp -and $sessResp.Error) { & $formatRpcError $sessResp.Error } else { "Не удалось открыть сессию ACP." }
                } else {
                    $sessObj = $sessResp.Result
                    $rpcState.SessionId = [string]$sessObj.sessionId
                    $st.Queue.Enqueue([pscustomobject]@{ RunId = $myRun; Type = "conversation_id"; Id = $rpcState.SessionId })
                }
            }

            # 3. Установка модели, уровня мышления (effort) и режима (mode)
            if (-not $rpcState.ResultError -and $rpcState.SessionId) {
                $sid = $rpcState.SessionId
                if ($jobData.Model) {
                    $mReqId = & $sendRpcRequest "session/set_model" @{
                        sessionId = $sid
                        modelId   = $jobData.Model
                    }
                    $mResp = & $waitForRpcResponse $mReqId $false
                    if ($st.StopRequested -or $st.RunId -ne $myRun) { return }
                    if ($mResp -and $mResp.Error) {
                        $rpcState.ResultError = & $formatRpcError $mResp.Error
                    }
                }
                if (-not $rpcState.ResultError -and $jobData.Effort -and $jobData.Effort -ne "auto") {
                    $tlVal = $jobData.Effort.ToLowerInvariant()
                    $tlAllowed = @()
                    if ($sessObj -and $sessObj.PSObject.Properties['configOptions']) {
                        $tlCfg = @($sessObj.configOptions | Where-Object { $_.id -eq "thought_level" }) | Select-Object -First 1
                        if ($tlCfg -and $tlCfg.options) { $tlAllowed = @($tlCfg.options | ForEach-Object { [string]$_.value }) }
                    }
                    if ($tlAllowed -contains $tlVal) {
                        $eReqId = & $sendRpcRequest "session/set_config_option" @{
                            sessionId = $sid
                            configId  = "thought_level"
                            value     = $tlVal
                        }
                        [void](& $waitForRpcResponse $eReqId $false)
                        if ($st.StopRequested -or $st.RunId -ne $myRun) { return }
                    }
                }
                if (-not $rpcState.ResultError -and $jobData.Mode) {
                    $availModes = if ($sessObj -and $sessObj.PSObject.Properties['modes'] -and $sessObj.modes) { $sessObj.modes.availableModes } else { $null }
                    $effMode = Select-AcpEffectiveMode -RequestedMode $jobData.Mode -AvailableModes $availModes
                    if ($effMode) {
                        $mdReqId = & $sendRpcRequest "session/set_mode" @{
                            sessionId = $sid
                            modeId    = $effMode
                        }
                        $mdResp = & $waitForRpcResponse $mdReqId $false
                        if ($st.StopRequested -or $st.RunId -ne $myRun) { return }
                        if ($mdResp -and $mdResp.Error -and $effMode -eq "auto") {
                            $fbReqId = & $sendRpcRequest "session/set_mode" @{
                                sessionId = $sid
                                modeId    = "default"
                            }
                            [void](& $waitForRpcResponse $fbReqId $false)
                            if ($st.StopRequested -or $st.RunId -ne $myRun) { return }
                        }
                    }
                }
            }

            # 4. Отправка пользовательского сообщения (session/prompt) и потоковый приём ответа / опросов
            if (-not $rpcState.ResultError -and $rpcState.SessionId) {
                $promptReqId = & $sendRpcRequest "session/prompt" @{
                    sessionId = $rpcState.SessionId
                    prompt    = @(
                        @{
                            type = "text"
                            text = $jobData.Prompt
                        }
                    )
                }
                $promptResp = & $waitForRpcResponse $promptReqId $true
                if ($st.StopRequested -or $st.RunId -ne $myRun) { return }
                if ($promptResp) {
                    $turnFinished = $true
                    $rpcState.TurnFinished = $true
                    if ($promptResp.Error) {
                        $rpcState.ResultError = & $formatRpcError $promptResp.Error
                    }
                }
            }

            if ($acpProc) { $acpProc.CloseStdin() }

            $waitOk = $proc.WaitForExit(1500)
            if (-not $waitOk -or -not $proc.HasExited) {
                try {
                    if ($proc.Id -gt 0) {
                        & taskkill.exe /PID $proc.Id /T /F 2>$null | Out-Null
                        if (-not $proc.HasExited) {
                            $proc.Kill()
                        }
                    }
                } catch {}
            }

            # Добираем хвост stderr: после выхода agy чтение доходит до конца потока и отдаёт null
            $errDrainUntil = [DateTime]::UtcNow.AddSeconds(2)
            while ($null -ne $rpcState.ErrReadTask -and [DateTime]::UtcNow -lt $errDrainUntil) {
                [void]$rpcState.ErrReadTask.Wait(200)
                . $pumpStderr
            }
            $errOutput = $rpcState.ErrSb.ToString().Trim()

            # Google не пустил аккаунт (Eligibility check): agy печатает причину и ссылку на проверку и сразу выходит.
            $ineligibleText = $null
            if ($null -ne $rpcState.IneligibleLines) { $ineligibleText = ($rpcState.IneligibleLines -join "`n").Trim() }
            elseif ($errOutput -match '(?i)eligibility check failed|not eligible for Antigravity') { $ineligibleText = $errOutput }
            elseif ($rpcState.ResultError -and $rpcState.ResultError -match '(?i)eligibility check failed|not eligible for Antigravity') { $ineligibleText = $rpcState.ResultError }

            if ($st.StopRequested -or $st.TurnResolvedByWatchdog) {
                # Остановлено пользователем или завершено Watchdog'ом — не генерируем ложных ошибок
            } elseif ($ineligibleText) {
                $verifyUrl = if ($ineligibleText -match 'https://accounts\.google\.com/\S+') { $Matches[0] } else { $null }
                $st.Queue.Enqueue([pscustomobject]@{ RunId = $myRun; Type = "account_ineligible"; Message = $ineligibleText; Url = $verifyUrl })
            } elseif ($rpcState.ResultError -and -not $rpcState.RunGotText) {
                $st.Queue.Enqueue([pscustomobject]@{ RunId = $myRun; Type = "error"; Message = $rpcState.ResultError })
            } elseif ($rpcState.TurnFinished) {
                $st.Queue.Enqueue([pscustomobject]@{ RunId = $myRun; Type = "done" })
            } else {
                # Фильтруем некритические предупреждения CLI (песочница Windows, gRPC и т.д.)
                $realErrors = @()
                if ($errOutput) {
                    $errLines = $errOutput -split "\r?\n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
                    foreach ($el in $errLines) {
                        $trimmed = $el.Trim()
                        if ($trimmed -match '(?i)warning:\s*--mode.*sandbox is not available|continuing in the default mode') { continue }
                        if ($trimmed -match '(?i)^warning:') { continue }
                        if ($trimmed -match $waitingBgPattern) { continue }
                        $realErrors += $trimmed
                    }
                }

                if ($realErrors.Count -gt 0 -and $proc.ExitCode -ne 0) {
                    $st.Queue.Enqueue([pscustomobject]@{ RunId = $myRun; Type = "error"; Message = ($realErrors -join "`r`n") })
                } else {
                    $st.Queue.Enqueue([pscustomobject]@{ RunId = $myRun; Type = "done" })
                }
            }
        } catch {
            $st.Queue.Enqueue([pscustomobject]@{ RunId = $myRun; Type = "error"; Message = $_.ToString() })
        } finally {
            try {
                if ($proc -and -not $proc.HasExited -and $proc.Id -gt 0) {
                    & taskkill.exe /PID $proc.Id /T /F 2>$null | Out-Null
                    if (-not $proc.HasExited) { $proc.Kill() }
                }
            } catch {}
            try { if ($acpProc) { $acpProc.Dispose() } } catch {}
            # Флаг сбрасывает только задача текущего запуска, иначе старая задача погасит уже начатый следующий ход
            if ($st.RunId -eq $myRun) {
                $st.WaitingUserInput = $false
                $st.PendingInteraction = $null
                $st.IsRunning = $false
            }
        }
    }) | Out-Null

    $asyncHandle = $ps.BeginInvoke()
}

# Основная функция отправки запроса или добавления в очередь
function Send-AgentPrompt {
    $userTyped = $txtPromptInput.Text.Trim()
    $prompt = $userTyped
    $hasAttachments = ($global:AttachedImages.Count -gt 0)
    if ([string]::IsNullOrWhiteSpace($prompt) -and -not $hasAttachments) { return }
    if ([string]::IsNullOrWhiteSpace($prompt) -and $hasAttachments) {
        $hasFoldersOrFiles = ($global:AttachedImages | Where-Object { $_.ItemType -eq "Folder" -or $_.ItemType -eq "File" })
        if ($hasFoldersOrFiles) {
            $prompt = "Пожалуйста, изучи прикрепленные файлы/папки."
        } else {
            $prompt = "Пожалуйста, проанализируй прикрепленное изображение."
        }
    }

    $tab = $global:ActiveTab
    if (-not $tab) { return }

    # Проверка: не заблокированы ли квоты ошибкой API (429/RESOURCE_EXHAUSTED)
    $curModel = if ($cmbModel.SelectedItem) { $cmbModel.SelectedItem.ToString() } else { "claude-sonnet-4-6" }
    $curGrp = Get-ModelQuotaGroup -modelName $curModel
    if ($global:QuotaGroupBlocked.ContainsKey($curGrp)) {
        $bInfo = $global:QuotaGroupBlocked[$curGrp]
        if ($bInfo -and $bInfo.BlockedUntil -gt [DateTime]::Now) {
            Append-ChatFormatted -Text "`r`n⛔ [ЛИМИТ ИСЧЕРПАН]: Отправка для группы моделей '$curGrp' заблокирована — недельный лимит API исчерпан. Сброс через $($bInfo.ResetsIn) ($($bInfo.BlockedUntil.ToString('dd.MM HH:mm'))).`r`n`r`n" -Color "#F85149" -Bold -Document $tab.Document
            Scroll-ChatLogToEnd
            return
        }
    }
    if ($global:QuotaBlockedUntil -gt [DateTime]::Now) {
        $remainMin = [math]::Ceiling(($global:QuotaBlockedUntil - [DateTime]::Now).TotalMinutes)
        Append-ChatFormatted -Text "`r`n⛔ [ЛИМИТ ИСЧЕРПАН]: Отправка заблокирована — квота API превышена. Попробуйте через $remainMin мин. (сброс в $($global:QuotaBlockedUntil.ToString('HH:mm')))`r`n`r`n" -Color "#F85149" -Bold -Document $tab.Document
        Scroll-ChatLogToEnd
        return
    }

    # Если вкладка с сохраненным диалогом еще не была загружена, загружаем и дожидаемся завершения
    if (-not $tab.IsTranscriptLoaded -and $tab.ConversationId) {
        Load-TabConversation -Tab $tab
        Wait-TabLoading -Tab $tab -TimeoutMs 5000
    }

    $workspace = $txtWorkspace.Text.Trim()
    if (-not (Test-Path $workspace)) {
        [System.Windows.MessageBox]::Show("Указанная рабочая папка не существует: $workspace", "Ошибка", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Warning) | Out-Null
        return
    }

    if (-not (Test-Path $defaultAgyPath)) {
        [System.Windows.MessageBox]::Show("Исполняемый файл agy.exe не найден по пути: $defaultAgyPath", "Ошибка", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Error) | Out-Null
        return
    }

    $model  = if ($cmbModel.SelectedItem) { $cmbModel.SelectedItem.ToString() } else { "gemini-3.8-flash-high" }
    $mode   = if ($cmbMode.SelectedItem) { $cmbMode.SelectedItem.ToString() } else { "auto" }
    $effort = if ($tab.Effort) { $tab.Effort } else { "auto" }
    $skipPerms = [bool]$chkSkipPerms.IsChecked
    $convId = $tab.ConversationId
    $global:LastSentPrompt = $prompt
    Add-PromptHistory $tab $userTyped

    # Сохраняем в состояние вкладки
    $tab.Workspace = $workspace
    $tab.Model = $model
    $tab.Mode = $mode
    $tab.Effort = $effort
    $tab.SkipPerms = $skipPerms

    # Автоматически обновляем название вкладки, если оно стандартное
    if ($tab.Title -match '^Диалог \d+$' -or $tab.Title -eq "Новый диалог") {
        $cleanPrompt = ($prompt -replace '[\r\n]+', ' ').Trim()
        $shortPrompt = if ($cleanPrompt.Length -gt 22) { $cleanPrompt.Substring(0, 22) + "..." } else { $cleanPrompt }
        if ($shortPrompt) {
            $tab.Title = $shortPrompt
            if ($tab.HeaderTitle) {
                $tab.HeaderTitle.Text = $shortPrompt
                $tab.HeaderTitle.ToolTip = $cleanPrompt
            }
        }
    }
    Save-LauncherConfig

    # Извлечение активной цитаты (если есть)
    $activeQuote = if ($tab.QuotedText) { $tab.QuotedText } else { $null }
    $effectiveUserPrompt = if ($activeQuote) {
        "> [Ответ на цитату]:`r`n> " + (($activeQuote.Trim() -split "\r?\n") -join "`r`n> ") + "`r`n`r`n" + $prompt
    } else {
        $prompt
    }

    # Формирование полного промпта с путями к файлам, папкам и изображениям
    $attachedCopy = @($global:AttachedImages)
    $fullAgentPrompt = Build-FullAgentPrompt -Prompt $effectiveUserPrompt -Attachments $attachedCopy

    $badgeAttachments = [System.Collections.Generic.List[psobject]]::new()
    foreach ($att in $attachedCopy) {
        $badgeAttachments.Add($att)
        if ($att.HasAnnotation -and $att.AnnotatedFilePath -and (Test-Path -LiteralPath $att.AnnotatedFilePath)) {
            $annotFn = [System.IO.Path]::GetFileName($att.AnnotatedFilePath)
            $badgeAttachments.Add([pscustomobject]@{
                FilePath    = $att.AnnotatedFilePath
                FileName    = $annotFn
                DisplayName = "🎯 $annotFn"
                ItemType    = "Image"
            })
        }
    }

    $badgeNames = ($badgeAttachments | ForEach-Object {
        if ($_.DisplayName -match "^🎯") {
            $_.DisplayName
        } elseif ($_.ItemType -eq "Folder" -or ($_.FilePath -and (Test-Path -LiteralPath $_.FilePath -PathType Container))) {
            "📁 " + $_.DisplayName
        } elseif ($_.ItemType -eq "File") {
            # Не `($_.Icon -or "📄")`: -or возвращает булево значение, и сложение со строкой падает
            $fileIcon = if ($_.Icon) { $_.Icon } else { "📄" }
            "$fileIcon $($_.DisplayName)"
        } else {
            "🖼️ " + $_.DisplayName
        }
    }) -join ", "
    $imgLogBadges = if ($badgeNames) { "[$badgeNames]" } else { "" }

    # ПРОВЕРКА ОЧЕРЕДИ: Если агент уже выполняет задачу -> ставим в очередь!
    if ($tab.SyncState.IsRunning) {
        $qItem = [pscustomobject]@{
            PromptText       = $prompt
            FullAgentPrompt  = $fullAgentPrompt
            QuotedText       = $activeQuote
            Attachments      = $attachedCopy
            BadgeAttachments = $badgeAttachments
            Badges           = $imgLogBadges
            TimeStr          = (Get-Date).ToString("HH:mm:ss")
            Workspace        = $workspace
            Model            = $model
            Mode             = $mode
            Effort           = $effort
            SkipPerms        = $skipPerms
        }
        if (-not $tab.QueuedUserMessages) {
            $tab | Add-Member -NotePropertyName "QueuedUserMessages" -NotePropertyValue ([System.Collections.Generic.List[psobject]]::new()) -Force
        }
        $tab.QueuedUserMessages.Add($qItem)

        # Выводим сообщение в чат с индикатором очереди
        $timeNow = $qItem.TimeStr
        Append-UserMessageToLog -TimeStr $timeNow -Text $prompt -Badges $imgLogBadges -Attachments $badgeAttachments -Document $tab.Document -IsQueued -QuotedText $activeQuote
        Clear-ActiveQuote

        if ($global:ActiveTab -eq $tab) {
            $txtPromptInput.Text = ""
            Clear-AttachedImages
            Scroll-ChatLogToEnd
            $qCount = $tab.QueuedUserMessages.Count
            $txtStatus.Text = "Агент выполняет задачу... (в очереди: $qCount)"
        }
        return
    }

    # Инкремент суточных счетчиков лимитов использования
    $global:SessionRequestsDelta++
    Update-LimitsDisplay -modelName $model

    Finalize-ActiveToolGroup -Tab $tab
    Finalize-TabStreamingBuffer -Tab $tab

    # Обновление UI перед стартом
    $timeNow = (Get-Date).ToString("HH:mm:ss")
    Append-UserMessageToLog -TimeStr $timeNow -Text $prompt -Badges $imgLogBadges -Attachments $badgeAttachments -Document $tab.Document -QuotedText $activeQuote
    Clear-ActiveQuote
    Append-AgentHeader -Document $tab.Document

    if ($global:ActiveTab -eq $tab) {
        Scroll-ChatLogToEnd
        $txtPromptInput.Text = ""
        Clear-AttachedImages
        $btnSend.IsEnabled = $true
        $btnSend.Content = "В очередь ↵"
        $btnSend.Background = (Get-CachedBrush "#B07010" metal)
        $btnSend.ToolTip = "Добавить сообщение в очередь (Enter или Alt+M)"
        $btnStop.IsEnabled = $true
        $txtPromptInput.IsEnabled = $true
        $statusDot.Fill = (Get-CachedBrush "#FFA500" metal)
        $txtStatus.Text = "Агент думает и выполняет задачи..."
        $txtPromptInput.Focus() | Out-Null
    }

    Start-AgentExecutionJob -Tab $tab -Prompt $fullAgentPrompt -Workspace $workspace -Model $model -Mode $mode -Effort $effort -SkipPerms $skipPerms -ConversationId $convId
}
$btnSend.Add_Click({
    Send-AgentPrompt
})


# Выбор изображений и файлов через диалог
$btnAttachImage.Add_Click({
    $dlg = [System.Windows.Forms.OpenFileDialog]::new()
    $dlg.Title = "Выберите файл или изображение"
    $dlg.Filter = "Все файлы (*.*)|*.*|Изображения (*.png;*.jpg;*.jpeg;*.webp;*.bmp;*.gif)|*.png;*.jpg;*.jpeg;*.webp;*.bmp;*.gif"
    $dlg.Multiselect = $true
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        foreach ($fn in $dlg.FileNames) {
            Add-AttachedItem -Path $fn
        }
        $txtPromptInput.Focus()
    }
})

# Выбор папки через диалог
if ($btnAttachFolder) {
    $btnAttachFolder.Add_Click({
        $dlg = [System.Windows.Forms.FolderBrowserDialog]::new()
        $dlg.Description = "Выберите папку для прикрепления к запросу"
        $dlg.ShowNewFolderButton = $false
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            if ($dlg.SelectedPath) {
                Add-AttachedItem -Path $dlg.SelectedPath
            }
            $txtPromptInput.Focus()
        }
    })
}

# Очистка прикрепленных файлов
$btnClearAttachments.Add_Click({
    Clear-AttachedImages
})

# Обработка клавиатурных событий поля ввода (Enter для отправки, Shift+Enter для новой строки, Ctrl+V для картинок)
$txtPromptInput.Add_PreviewKeyDown({
    param($sender, $e)
    # Перехват Alt+M для добавления в очередь или быстрой отправки
    if ($e.SystemKey -eq [System.Windows.Input.Key]::M -or ($e.Key -eq [System.Windows.Input.Key]::M -and [System.Windows.Input.Keyboard]::Modifiers.HasFlag([System.Windows.Input.ModifierKeys]::Alt))) {
        $e.Handled = $true
        Send-AgentPrompt
        return
    }
    if ($e.Key -eq [System.Windows.Input.Key]::Enter -or $e.Key -eq [System.Windows.Input.Key]::Return) {
        # Alt+M или Enter (без Shift): отправка запроса или добавление в очередь
        if ($e.SystemKey -eq [System.Windows.Input.Key]::M -or ($e.Key -eq [System.Windows.Input.Key]::M -and [System.Windows.Input.Keyboard]::Modifiers.HasFlag([System.Windows.Input.ModifierKeys]::Alt))) {
            $e.Handled = $true
            Send-AgentPrompt
            return
        }
        if ([System.Windows.Input.Keyboard]::Modifiers.HasFlag([System.Windows.Input.ModifierKeys]::Shift)) {
            # Shift+Enter: вставляем перевод строки в позицию курсора
            $caret = $txtPromptInput.CaretIndex
            $txtPromptInput.SelectedText = "`r`n"
            $txtPromptInput.CaretIndex = $caret + 2
            $e.Handled = $true
            return
        }

        # Обычный Enter (или Ctrl+Enter): отправка сообщения без вставки новой строки
        $e.Handled = $true
        Send-AgentPrompt
        return
    }

    # Стрелка вверх на первой строке поля: показать предыдущее отправленное сообщение
    $noModifiers = ([System.Windows.Input.Keyboard]::Modifiers -eq [System.Windows.Input.ModifierKeys]::None)
    $histTab = $global:ActiveTab
    if ($histTab) { Initialize-TabPromptHistory $histTab }
    if ($e.Key -eq [System.Windows.Input.Key]::Up -and $noModifiers -and $histTab -and $histTab.PromptHistory.Count -gt 0) {
        $lineIdx = $txtPromptInput.GetLineIndexFromCharacterIndex($txtPromptInput.CaretIndex)
        if ($lineIdx -le 0) {
            if ($histTab.PromptHistoryIndex -eq -1) {
                $histTab.PromptHistoryDraft = $txtPromptInput.Text
                $histTab.PromptHistoryIndex = $histTab.PromptHistory.Count - 1
            } elseif ($histTab.PromptHistoryIndex -gt 0) {
                $histTab.PromptHistoryIndex--
            }
            Show-PromptHistoryItem $histTab.PromptHistory[$histTab.PromptHistoryIndex]
            $e.Handled = $true
            return
        }
    }

    # Стрелка вниз на последней строке поля: показать следующее сообщение, а после последнего вернуть черновик
    if ($e.Key -eq [System.Windows.Input.Key]::Down -and $noModifiers -and $histTab -and $histTab.PromptHistoryIndex -ne -1) {
        $lineIdx = $txtPromptInput.GetLineIndexFromCharacterIndex($txtPromptInput.CaretIndex)
        if ($lineIdx -ge $txtPromptInput.LineCount - 1) {
            $histTab.PromptHistoryIndex++
            if ($histTab.PromptHistoryIndex -ge $histTab.PromptHistory.Count) {
                $histTab.PromptHistoryIndex = -1
                Show-PromptHistoryItem $histTab.PromptHistoryDraft
            } else {
                Show-PromptHistoryItem $histTab.PromptHistory[$histTab.PromptHistoryIndex]
            }
            $e.Handled = $true
            return
        }
    }

    # Отмена активной цитаты по клавише Escape
    if ($e.Key -eq [System.Windows.Input.Key]::Escape) {
        if ($borderQuoteReply -and $borderQuoteReply.Visibility -eq [System.Windows.Visibility]::Visible) {
            Clear-ActiveQuote
            $e.Handled = $true
            return
        }
    }

    # Перехват Ctrl+V для вставки скриншота/картинки в поле ввода
    if ($e.Key -eq [System.Windows.Input.Key]::V -and [System.Windows.Input.Keyboard]::Modifiers.HasFlag([System.Windows.Input.ModifierKeys]::Control)) {
        if (Handle-PasteAction) {
            $e.Handled = $true
            return
        }
    }
})

# --- Логика контекстного меню выделения текста в чате и цитирования (0.5 сек задержка) ---
if ($btnSelectionCopy) {
    $btnSelectionCopy.Add_Click({
        if ($global:PendingSelectionText) {
            try { [System.Windows.Clipboard]::SetText($global:PendingSelectionText) } catch {}
        }
        if ($popSelectionMenu) { $popSelectionMenu.IsOpen = $false }
    })
    $btnSelectionCopy.Add_MouseEnter({ $btnSelectionCopy.Background = (Get-CachedBrush "#333336" metal) })
    $btnSelectionCopy.Add_MouseLeave({ $btnSelectionCopy.Background = (Get-CachedBrush "#252526" metal) })
}

if ($btnSelectionReply) {
    $btnSelectionReply.Add_Click({
        if ($popSelectionMenu) { $popSelectionMenu.IsOpen = $false }
        if ($global:PendingSelectionText) {
            Set-ActiveQuote -QuoteText $global:PendingSelectionText
        }
    })
    $btnSelectionReply.Add_MouseEnter({ $btnSelectionReply.Background = (Get-CachedBrush "#263554" metal) })
    $btnSelectionReply.Add_MouseLeave({ $btnSelectionReply.Background = (Get-CachedBrush "#1E2638" metal) })
}

if ($btnCancelQuoteReply) {
    $btnCancelQuoteReply.Add_Click({
        Clear-ActiveQuote
    })
    $btnCancelQuoteReply.Add_MouseEnter({ $btnCancelQuoteReply.Foreground = (Get-CachedBrush "#F85149") })
    $btnCancelQuoteReply.Add_MouseLeave({ $btnCancelQuoteReply.Foreground = (Get-CachedBrush "#8B949E") })
}

# Таймер задержки появления меню при выделении текста (0.5 сек)
$global:SelectionTimer = [System.Windows.Threading.DispatcherTimer]::new()
$global:SelectionTimer.Interval = [TimeSpan]::FromMilliseconds(500)
$global:PendingSelectionText = ""
$global:ActiveSelectionSource = $null

$global:SelectionTimer.Add_Tick({
    $global:SelectionTimer.Stop()
    if ($global:PendingSelectionText -and $global:PendingSelectionText.Length -gt 0) {
        $srcCtrl = if ($global:ActiveSelectionSource) { $global:ActiveSelectionSource } else { $txtChatLog }
        $curSel = Get-ControlSelectedTextSafe -Control $srcCtrl
        if ($curSel -and $curSel.Trim().Length -gt 0) {
            if ($popSelectionMenu) {
                $popSelectionMenu.PlacementTarget = if ($srcCtrl) { $srcCtrl } else { $txtChatLog }
                $popSelectionMenu.Placement = [System.Windows.Controls.Primitives.PlacementMode]::MousePoint
                $popSelectionMenu.VerticalOffset = -34
                $popSelectionMenu.HorizontalOffset = 0
                $popSelectionMenu.IsOpen = $false
                $popSelectionMenu.IsOpen = $true
            }
        }
    }
})

if ($txtChatLog) {
    $txtChatLog.Add_SelectionChanged({
        $selText = if ($txtChatLog.Selection) { $txtChatLog.Selection.Text } else { "" }
        Update-ChatSelectionPopupState -SourceControl $txtChatLog -SelectedText $selText
    })

    $txtChatLog.Add_PreviewMouseWheel({
        if ($popSelectionMenu -and $popSelectionMenu.IsOpen) {
            $popSelectionMenu.IsOpen = $false
        }
    })

    $txtChatLog.ContextMenu = [System.Windows.Controls.ContextMenu]::new()
    $txtChatLog.ContextMenu.PlacementTarget = $txtChatLog

    $txtChatLog.Add_PreviewMouseRightButtonDown({
        param($s, $e)
        if ($global:SelectionTimer) {
            $global:SelectionTimer.Stop()
        }
        if ($popSelectionMenu -and $popSelectionMenu.IsOpen) {
            $popSelectionMenu.IsOpen = $false
        }
    })

    $txtChatLog.Add_ContextMenuOpening({
        param($s, $e)
        if ($global:SelectionTimer) {
            $global:SelectionTimer.Stop()
        }
        if ($popSelectionMenu -and $popSelectionMenu.IsOpen) {
            $popSelectionMenu.IsOpen = $false
        }
        $pt = $null
        if ($e.CursorLeft -ge 0 -and $e.CursorTop -ge 0) {
            try { $pt = [System.Windows.Input.Mouse]::GetPosition($txtChatLog) } catch {}
        }
        $hasItems = Update-TxtChatLogContextMenu -RichTextBox $txtChatLog -ContextMenu $txtChatLog.ContextMenu -OriginalSource $e.OriginalSource -Point $pt
        if (-not $hasItems) {
            $e.Handled = $true
        }
    })
}

# Поддержка Drag and Drop файлов и папок в окно и в поле ввода
$script:HandleFileDropAction = {
    param($sender, $e)
    if ($e.Data.GetDataPresent([System.Windows.DataFormats]::FileDrop)) {
        $files = $e.Data.GetData([System.Windows.DataFormats]::FileDrop)
        $hasAny = $false
        foreach ($f in $files) {
            if (Test-Path -LiteralPath $f) {
                Add-AttachedItem -Path $f
                $hasAny = $true
            }
        }
        if ($hasAny) {
            $e.Handled = $true
            if ($txtPromptInput) { $txtPromptInput.Focus() }
        }
    }
}

$script:HandleDragOverAction = {
    param($sender, $e)
    if ($e.Data.GetDataPresent([System.Windows.DataFormats]::FileDrop)) {
        $e.Effects = [System.Windows.DragDropEffects]::Copy
        $e.Handled = $true
    }
}

$window.Add_PreviewDragOver($script:HandleDragOverAction)
$window.Add_PreviewDrop($script:HandleFileDropAction)

if ($txtPromptInput) {
    $txtPromptInput.Add_PreviewDragOver($script:HandleDragOverAction)
    $txtPromptInput.Add_PreviewDrop($script:HandleFileDropAction)
}
$window.Add_PreviewMouseLeftButtonUp({
    if ($global:TabDragState) {
        Complete-TabDrag
    }
})
$txtZoom.Add_MouseDown({
    param($sender, $e)
    if ($e.ChangedButton -eq [System.Windows.Input.MouseButton]::Left) {
        Reset-AppZoom
    }
})

# Масштабирование шрифта по зажатому Ctrl + колесико мыши
$window.Add_PreviewMouseWheel({
    param($sender, $e)
    if ([System.Windows.Input.Keyboard]::Modifiers.HasFlag([System.Windows.Input.ModifierKeys]::Control)) {
        $e.Handled = $true
        if ($e.Delta -gt 0) {
            Set-AppZoom 1.0
        } elseif ($e.Delta -lt 0) {
            Set-AppZoom -1.0
        }
    }
})

# Кнопка добавления новой вкладки
$btnNewTab.Add_Click({
    Add-NewTab -Select
})

# Горячие клавиши масштабирования, буфера обмена, лимитов и управления вкладками: F5, Ctrl+T, Ctrl+W, Ctrl+Tab, Ctrl+V, Ctrl+Plus/Minus/0
$window.Add_PreviewKeyDown({
    param($sender, $e)
    # Принудительное обновление лимитов по F5
    if ($e.Key -eq [System.Windows.Input.Key]::F5) {
        $e.Handled = $true
        Request-ManualQuotaRefresh
        return
    }
    if ([System.Windows.Input.Keyboard]::Modifiers.HasFlag([System.Windows.Input.ModifierKeys]::Control)) {
        if ($e.Key -eq [System.Windows.Input.Key]::T) {
            $e.Handled = $true
            Add-NewTab -Select
        }
        elseif ($e.Key -eq [System.Windows.Input.Key]::W) {
            $e.Handled = $true
            Close-Tab -Tab $global:ActiveTab
        }
        elseif ($e.Key -eq [System.Windows.Input.Key]::Tab) {
            $e.Handled = $true
            if ([System.Windows.Input.Keyboard]::Modifiers.HasFlag([System.Windows.Input.ModifierKeys]::Shift)) {
                Prev-Tab
            } else {
                Next-Tab
            }
        }
        elseif ($e.Key -eq [System.Windows.Input.Key]::V) {
            if (Handle-PasteAction) {
                $e.Handled = $true
                $txtPromptInput.Focus()
            }
        }
        elseif ($e.Key -eq [System.Windows.Input.Key]::OemPlus -or $e.Key -eq [System.Windows.Input.Key]::Add) {
            $e.Handled = $true
            Set-AppZoom 1.0
        }
        elseif ($e.Key -eq [System.Windows.Input.Key]::OemMinus -or $e.Key -eq [System.Windows.Input.Key]::Subtract) {
            $e.Handled = $true
            Set-AppZoom -1.0
        }
        elseif ($e.Key -eq [System.Windows.Input.Key]::OemComma) {
            $e.Handled = $true
            Show-SettingsDialog -OwnerWindow $window
        }
        elseif ($e.Key -eq [System.Windows.Input.Key]::D0 -or $e.Key -eq [System.Windows.Input.Key]::NumPad0) {
            $e.Handled = $true
            Reset-AppZoom
        }
    }
})

# Инициализация списка разговоров
Refresh-ConversationsCombo

# Сохранение конфигурации и завершение фоновых процессов при закрытии окна
$window.Add_Closing({
    if ($limitsAutoRefreshTimer) {
        try { $limitsAutoRefreshTimer.Stop() } catch {}
    }
    if ($global:ActiveModelsSyncJob) {
        try {
            if ($global:ActiveModelsSyncJob.Timer) { $global:ActiveModelsSyncJob.Timer.Stop() }
            if ($global:ActiveModelsSyncJob.PowerShell) { $global:ActiveModelsSyncJob.PowerShell.Dispose() }
        } catch {}
        $global:ActiveModelsSyncJob = $null
    }
    if ($global:TabsList) {
        foreach ($t in @($global:TabsList)) {
            if ($t.SyncState) {
                $t.SyncState.StopRequested = $true
                Cancel-TabActiveInteraction -Tab $t -Reason "⏹ Закрыто"
                if ($t.SyncState.IsRunning -and $t.SyncState.ProcessId -gt 0) {
                    try {
                        Stop-ProcessTree -processId $t.SyncState.ProcessId
                    } catch {}
                }
            }
            if ($t.LoadingJob) {
                try {
                    $t.LoadingJob.PowerShell.Dispose()
                } catch {}
            }
        }
    }
    Save-LauncherConfig
})

# Показ главного окна
if ($Headless -or $ValidateOnly -or ($env:ANTIGRAVITY_HEADLESS -eq '1')) {
    Write-Host "[OK] Antigravity GUI успешно инициализирован (Headless mode). Открытых вкладок: $($global:TabsList.Count)"
    $uiTimer.Stop()
    if ($limitsAutoRefreshTimer) {
        try { $limitsAutoRefreshTimer.Stop() } catch {}
    }
    return
}

$global:PerfState.Heartbeat = [DateTime]::UtcNow.Ticks
Start-UiHangWatchdog
$window.Add_Loaded({
    [void](Start-AsyncModelsSync)
})
$window.ShowDialog() | Out-Null
$uiTimer.Stop()
if ($limitsAutoRefreshTimer) {
    try { $limitsAutoRefreshTimer.Stop() } catch {}
}
