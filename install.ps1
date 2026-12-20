param([Parameter(Position=0)][string]$GamePath = '')
$ErrorActionPreference = 'Stop'
try {
    try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}
    $payload = Join-Path $PSScriptRoot 'payload'
    if (-not (Test-Path -LiteralPath (Join-Path $payload 'vodka-payload.txt') -PathType Leaf)) { throw 'Архив распакован не полностью: нет папки payload.' }
    Write-Host ''
    Write-Host '============================================' -ForegroundColor Cyan
    Write-Host '   ТРЕНЕР GTA VI — АВТОМАТИЧЕСКАЯ УСТАНОВКА' -ForegroundColor Cyan
    Write-Host '============================================' -ForegroundColor Cyan
    Write-Host ''

    function Resolve-VodkaDir([string]$Path) {
        if ([string]::IsNullOrWhiteSpace($Path)) { return $null }
        $p = $Path.Trim().Trim('"').Trim("'")
        try {
            if (Test-Path -LiteralPath $p -PathType Leaf) { $p = Split-Path -Parent $p }
            if (Test-Path -LiteralPath (Join-Path $p 'vodka.exe') -PathType Leaf) { return (Resolve-Path -LiteralPath $p).Path.TrimEnd('\') }
        } catch {}
        return $null
    }

    function Search-VodkaDir([string]$Dir, [int]$Depth) {
        if ($Depth -gt 3) { return $null }
        try {
            if (-not (Test-Path -LiteralPath $Dir -PathType Container)) { return $null }
            if (Test-Path -LiteralPath (Join-Path $Dir 'vodka.exe') -PathType Leaf) { return $Dir.TrimEnd('\') }
            if ($Depth -eq 3) { return $null }
            $kids = [IO.Directory]::GetDirectories($Dir)
        } catch { return $null }
        foreach ($kid in $kids) {
            $name = [IO.Path]::GetFileName($kid)
            if ($name -match '^(?i:\$Recycle\.Bin|System Volume Information|Windows|WinSxS|Program Files|Program Files \(x86\)|ProgramData|AppData|node_modules|\.git|Recovery|PerfLogs|MSOCache|Config\.Msi|\$WinREAgent)$') { continue }
            $found = Search-VodkaDir $kid ($Depth + 1)
            if ($found) { return $found }
        }
        return $null
    }

    $pf86 = [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
    $target = Resolve-VodkaDir $GamePath
    $launched = $null
    if (-not $target) {
        $procs = @(Get-CimInstance Win32_Process -Filter "Name='vodka.exe'" -ErrorAction SilentlyContinue)
        if ($procs.Count -gt 0 -and $procs[0].ExecutablePath) {
            $launched = $procs[0]
            $target = Resolve-VodkaDir $launched.ExecutablePath
            if ($target) {
                Write-Host ('Игра сейчас запущена. Найдена папка: ' + $target) -ForegroundColor Yellow
                Write-Host 'Сохранись в игре, закрой VODKA полностью и нажми Enter — установка продолжится сама.'
                [void](Read-Host 'Закрыл игру? Нажми Enter')
                for ($i = 0; $i -lt 35; $i++) {
                    Start-Sleep -Seconds 1
                    $alive = @(Get-CimInstance Win32_Process -Filter "Name='vodka.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.ExecutablePath -and ([IO.Path]::GetFullPath($_.ExecutablePath) -ieq [IO.Path]::GetFullPath($launched.ExecutablePath)) })
                    if ($alive.Count -eq 0) { break }
                }
                $alive = @(Get-CimInstance Win32_Process -Filter "Name='vodka.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.ExecutablePath -and ([IO.Path]::GetFullPath($_.ExecutablePath) -ieq [IO.Path]::GetFullPath($launched.ExecutablePath)) })
                if ($alive.Count -gt 0) { throw 'Игра всё ещё запущена. Закрой её и запусти установщик снова.' }
            }
        }
    }

    if (-not $target) {
        Write-Host 'Ищу установленную VODKA...' -ForegroundColor DarkGray
        $quick = @(
            (Join-Path (Split-Path -Parent $PSScriptRoot) 'VODKA'),
            (Join-Path $env:LOCALAPPDATA 'Programs\VODKA'),
            (Join-Path $env:LOCALAPPDATA 'Programs\Vodka'),
            (Join-Path $env:LOCALAPPDATA 'Programs\GTA6\VODKA'),
            (Join-Path $env:USERPROFILE 'VODKA'),
            (Join-Path $env:USERPROFILE 'Desktop\VODKA'),
            (Join-Path $env:USERPROFILE 'Downloads\VODKA'),
            'C:\GTA6X\VODKA',
            'C:\Games\VODKA',
            'D:\Games\VODKA',
            (Join-Path $env:ProgramFiles 'VODKA'),
            (Join-Path $pf86 'VODKA')
        )
        foreach ($cand in $quick) { if (-not $target) { $target = Resolve-VodkaDir $cand } }

        if (-not $target) {
            try {
                $ws = New-Object -ComObject WScript.Shell
                $dirs = @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('CommonDesktopDirectory'), [Environment]::GetFolderPath('StartMenu'), [Environment]::GetFolderPath('CommonStartMenu')) | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique
                foreach ($sd in $dirs) {
                    if ($target) { break }
                    foreach ($lnk in @(Get-ChildItem -LiteralPath $sd -Filter '*.lnk' -Recurse -ErrorAction SilentlyContinue)) {
                        try { $sc = $ws.CreateShortcut($lnk.FullName); if ($sc.TargetPath) { $target = Resolve-VodkaDir $sc.TargetPath; if ($target) { break } } } catch {}
                    }
                }
            } catch {}
        }

        if (-not $target) {
            foreach ($root in @('C:\', 'D:\', 'E:\', 'F:\')) {
                if ($root -and (Test-Path -LiteralPath $root -PathType Container)) {
                    $target = Search-VodkaDir $root 0
                    if ($target) { break }
                }
            }
        }
    }

    if (-not $target) {
        Write-Host 'VODKA не найдена автоматически.' -ForegroundColor Yellow
        Write-Host 'Перетащи файл vodka.exe на INSTALL.bat или вставь сюда путь к папке игры (например C:\Games\VODKA).'
        for ($attempt = 0; $attempt -lt 3 -and -not $target; $attempt++) {
            $entered = Read-Host 'Путь к игре'
            $target = Resolve-VodkaDir $entered
            if (-not $target) { Write-Host 'В этой папке нет vodka.exe. Попробуй ещё раз.' -ForegroundColor Yellow }
        }
    }
    if (-not $target) { throw 'Не найдена папка с vodka.exe. Установка отменена.' }

    $exePath = Join-Path $target 'vodka.exe'
    $runningTarget = @(Get-CimInstance Win32_Process -Filter "Name='vodka.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.ExecutablePath -and ([IO.Path]::GetFullPath($_.ExecutablePath) -ieq [IO.Path]::GetFullPath($exePath)) })
    if ($runningTarget.Count -gt 0) { throw 'Игра из выбранной папки запущена. Сохранись, закрой её и повтори установку.' }

    Write-Host ('Папка игры: ' + $target) -ForegroundColor Green
    if ($launched) { Write-Host 'Способ запуска: VODKA' }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backup = Join-Path $target ('Trainer-backup-' + $stamp)
    $files = @(Get-ChildItem -LiteralPath $payload -Recurse -File -Force | Where-Object { $_.Name -ne 'vodka-payload.txt' })
    if ($files.Count -lt 10) { throw 'Повреждён архив: в папке payload слишком мало файлов.' }
    $installed = 0
    $backed = 0
    foreach ($f in $files) {
        $rel = $f.FullName.Substring($payload.Length).TrimStart('\')
        $dst = Join-Path $target $rel
        if (Test-Path -LiteralPath $dst -PathType Container) { throw ('Конфликт: ожидался файл, но найдена папка ' + $dst) }
        if (Test-Path -LiteralPath $dst -PathType Leaf) {
            $bak = Join-Path $backup $rel
            $bd = Split-Path -Parent $bak
            if (-not (Test-Path -LiteralPath $bd)) { [void](New-Item -ItemType Directory -Path $bd -Force) }
            Copy-Item -LiteralPath $dst -Destination $bak -Force
            $backed++
        }
        $dd = Split-Path -Parent $dst
        if (-not (Test-Path -LiteralPath $dd)) { [void](New-Item -ItemType Directory -Path $dd -Force) }
        Copy-Item -LiteralPath $f.FullName -Destination $dst -Force
        $installed++
    }
    $check = Join-Path $target 'mods\Kerosene\settings.ini'
    if (-not (Test-Path -LiteralPath $check -PathType Leaf)) { throw 'Проверка после установки не пройдена: нет файла настроек.' }
    $lang = @(Get-Content -LiteralPath $check -Encoding UTF8 | Where-Object { $_ -match '^language=' })
    if (($lang -join '') -ne 'language=ru-RU') { throw 'Проверка после установки не пройдена: язык не сохранён.' }
    Write-Host ''
    Write-Host ('ГОТОВО. Установлено файлов: ' + $installed) -ForegroundColor Green
    if ($backed -gt 0) {
        Write-Host ('Сохранена резервная копия старых файлов: ' + $backup) -ForegroundColor DarkGray
        Write-Host ('Файлов в копии: ' + $backed)
    } else { Write-Host 'Старые файлы не затрагивались.' }
    Write-Host ''
    Write-Host 'Запусти игру своим обычным способом.' -ForegroundColor Cyan
    Write-Host 'Меню тренера: F4 на клавиатуре или R1 + крестовина влево на DualSense.' -ForegroundColor Cyan
    Write-Host 'Интерфейс уже на русском. Приятной игры!'
    Write-Host ''
    exit 0
} catch {
    Write-Host ''
    Write-Host ('ОШИБКА: ' + $_.Exception.Message) -ForegroundColor Red
    Write-Host 'Установка не завершена. Старые файлы сохранены рядом с игрой в папке Trainer-backup-...'
    exit 1
}