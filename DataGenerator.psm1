$script:Root = $PSScriptRoot
$OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding  = [System.Text.Encoding]::UTF8
if ($PSVersionTable.PSVersion.Major -lt 6) {
    chcp 65001 | Out-Null
}

function New-Files {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [ValidateRange(1, [int]::MaxValue)]
        [int]$Count,

        [ValidateRange(1, 1024)]
        [int]$MinSize = 1,

        [ValidateRange(1, 1024)]
        [int]$MaxSize = 1024,

        [string[]]$CustomNames
    )

    if ($MinSize -gt $MaxSize) {
        Write-Host "  Viga: MinSize ei tohi olla suurem kui MaxSize." -ForegroundColor Red
        return
    }

    Write-Log -Command "New-Files" -Arguments $PSBoundParameters

    $filesDir = Join-Path $script:Root "files"
    if (-not (Test-Path $filesDir)) {
        New-Item -ItemType Directory -Path $filesDir | Out-Null
    }
    Get-ChildItem -Path $filesDir | Remove-Item -Force -ErrorAction SilentlyContinue

    $extPath = Join-Path $script:Root "source\extensions.txt"
    $extensions = Get-Content $extPath -Encoding UTF8 | Where-Object { $_ -match '\S' } | ForEach-Object { $_.Trim() }

    if ($CustomNames -and $CustomNames.Count -gt 0) {
        $namePool = $CustomNames
    } else {
        $namePool = Get-Content (Join-Path $script:Root "source\filenames.txt") -Encoding UTF8 | Where-Object { $_ -match '\S' }
    }

    $badKinds = @("suurus", "laiend", "nimi")
    $badExtPool = @("exe", "bat", "cmd", "vbs", "scr", "pif")
    $namePollutants = @("$$$", "..tmp", "~lock", "###", " vigane")

    Write-Host ""

    for ($i = 1; $i -le $Count; $i++) {
        $pct = [int](($i / $Count) * 100)
        Show-Progress -Current $i -Total $Count -Activity "Faile genereeritakse"
        Start-Sleep -Milliseconds 25

        $chosenName = $namePool | Get-Random
        $chosenExt  = $extensions | Get-Random
        $fileSize   = Get-Random -Minimum $MinSize -Maximum ($MaxSize + 1)

        $introduceBug = (Get-Random -Minimum 1 -Maximum 101) -le 20
        if ($introduceBug) {
            $kind = $badKinds | Get-Random
            switch ($kind) {
                "suurus" {
                    $fileSize = Get-Random -Minimum 1025 -Maximum 3001
                }
                "laiend" {
                    $chosenExt = $badExtPool | Get-Random
                }
                "nimi" {
                    $chosenName = $chosenName + ($namePollutants | Get-Random)
                }
            }
        }

        $safeName = $chosenName -replace '[\\/:*?"<>|@#!$~]', '_'
        $safeName = $safeName.Trim()
        $destination = Join-Path $filesDir ("$safeName.$chosenExt")

        $buffer = [byte[]]::new($fileSize)
        [Security.Cryptography.RNGCryptoServiceProvider]::new().GetBytes($buffer)
        [IO.File]::WriteAllBytes($destination, $buffer)
    }

    Write-Host ""
    Write-Host "  Valmis! $Count faili loodud kausta 'files'." -ForegroundColor Green
}

function Test-Files {
    [CmdletBinding()]
    param(
        [ValidateRange(1, 1024)]
        [int]$MinSize = 1,

        [ValidateRange(1, 1024)]
        [int]$MaxSize = 1024
    )

    if ($MinSize -gt $MaxSize) {
        Write-Host "  Viga: MinSize ei tohi olla suurem kui MaxSize." -ForegroundColor Red
        return
    }

    Write-Log -Command "Test-Files" -Arguments $PSBoundParameters

    $allowed = Get-Content (Join-Path $script:Root "source\extensions.txt") -Encoding UTF8 |
               Where-Object { $_ -match '\S' } |
               ForEach-Object { $_.ToLower().Trim() }

    $allFiles = @(Get-ChildItem -Path (Join-Path $script:Root "files") -File)
    $total    = $allFiles.Count

    $cntOk      = 0
    $cntBad     = 0
    $cntBadSize = 0
    $cntBadExt  = 0
    $cntBadName = 0

    Write-Host ""

    for ($idx = 0; $idx -lt $total; $idx++) {
        $f = $allFiles[$idx]
        Show-Progress -Current ($idx + 1) -Total $total -Activity "Faile kontrollitakse"
        Start-Sleep -Milliseconds 12

        $okSize = ($f.Length -ge $MinSize) -and ($f.Length -le $MaxSize)
        $okExt  = $allowed -contains $f.Extension.TrimStart('.').ToLower()
        $okName = $f.BaseName -match '^[\p{L}0-9_-]+$'

        if ($okSize -and $okExt -and $okName) {
            $cntOk++
        } else {
            $cntBad++
            if (-not $okSize) { $cntBadSize++ }
            if (-not $okExt)  { $cntBadExt++  }
            if (-not $okName) { $cntBadName++ }
        }
    }

    $divider = "-" * 36
    Write-Host ""
    Write-Host "  $divider"
    Write-Host "  FAILIDE KONTROLLI TULEMUS"
    Write-Host "  $divider"
    Write-Host ("  {0,-22} {1}" -f "Faile kokku:", $total)
    Write-Host ("  {0,-22} {1}" -f "Korrektseid:", $cntOk)        -ForegroundColor Green
    Write-Host ("  {0,-22} {1}" -f "Vigaseid:", $cntBad)           -ForegroundColor Red
    Write-Host "  $divider"
    Write-Host ("  {0,-22} {1}" -f "Vale suurus:", $cntBadSize)
    Write-Host ("  {0,-22} {1}" -f "Keelatud laiend:", $cntBadExt)
    Write-Host ("  {0,-22} {1}" -f "Vigane nimi:", $cntBadName)
    Write-Host "  $divider"
    Write-Host ""
}

function Remove-Diacritics {
    param([string]$Text)
    $d = $Text.Normalize([Text.NormalizationForm]::FormD)
    $chars = $d.ToCharArray() | Where-Object {
        [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark'
    }
    return -join $chars
}

function New-RandomPassword {
    param(
        [ValidateSet("weak","good","strong")]
        [string]$Strength
    )

    switch ($Strength) {
        "weak" {
            $len   = Get-Random -Minimum 4 -Maximum 8
            $chars = (65..90) + (97..122)
            return -join ($chars | Get-Random -Count $len | ForEach-Object { [char]$_ })
        }
        "good" {
            $len   = Get-Random -Minimum 8 -Maximum 12
            $chars = (65..90) + (97..122) + (48..57)
            return -join ($chars | Get-Random -Count $len | ForEach-Object { [char]$_ })
        }
        "strong" {
            $len   = Get-Random -Minimum 12 -Maximum 16
            $chars = (33..126)
            return -join ($chars | Get-Random -Count $len | ForEach-Object { [char]$_ })
        }
    }
}

function New-Users {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [ValidateRange(1, [int]::MaxValue)]
        [int]$Count
    )

    Write-Log -Command "New-Users" -Arguments $PSBoundParameters

    $firstNames = Get-Content (Join-Path $script:Root "source\eesnimed.txt") -Encoding UTF8 | Where-Object { $_ -match '\S' }
    $lastNames  = Get-Content (Join-Path $script:Root "source\perenimed.txt") -Encoding UTF8 | Where-Object { $_ -match '\S' }

    $usersDir = Join-Path $script:Root "users"
    if (-not (Test-Path $usersDir)) {
        New-Item -ItemType Directory -Path $usersDir | Out-Null
    }

    $strengths       = @("weak","good","strong")
    $badUsernamePool = @("{fn}{ln}", "{fn}_{ln}_lower", "{fn}.{ln}_upper", "{fn}.{ln}123")
    $records         = [System.Collections.Generic.List[PSCustomObject]]::new()

    Write-Host ""

    for ($i = 1; $i -le $Count; $i++) {
        Show-Progress -Current $i -Total $Count -Activity "Kasutajaid genereeritakse"
        Start-Sleep -Milliseconds 15

        $fn = $firstNames | Get-Random
        $ln = $lastNames  | Get-Random

        $rawUsername = Remove-Diacritics ("$fn.$ln")
        $username    = ($rawUsername.ToLower() -replace '[^a-z.]', '')

        $strength = $strengths | Get-Random
        $password = New-RandomPassword -Strength $strength

        $corrupt = (Get-Random -Minimum 1 -Maximum 101) -le 20
        if ($corrupt) {
            $badField = @("kasutajanimi","parool") | Get-Random
            switch ($badField) {
                "kasutajanimi" {
                    $template = $badUsernamePool | Get-Random
                    $username = $template `
                        -replace '\{fn\}', $fn `
                        -replace '\{ln\}', $ln `
                        -replace '_lower', '' `
                        -replace '_upper', ''
                    if ($template -match 'upper') { $username = $username.ToUpper() }
                    if ($template -match 'lower') { $username = $username.ToLower() }
                }
                "parool" {
                    $password = New-RandomPassword -Strength "weak"
                }
            }
        }

        $records.Add([PSCustomObject]@{
            FirstName = $fn
            LastName  = $ln
            Username  = $username
            Password  = $password
        })
    }

    $csvPath = Join-Path $usersDir "users.csv"
    $records | Export-Csv -Path $csvPath -NoTypeInformation -Encoding UTF8

    Write-Host ""
    Write-Host "  Valmis! $Count kasutajat salvestatud faili 'users\users.csv'." -ForegroundColor Green
}

function Test-Users {
    [CmdletBinding()]
    param()

    Write-Log -Command "Test-Users" -Arguments @{}

    $csvPath = Join-Path $script:Root "users\users.csv"
    if (-not (Test-Path $csvPath)) {
        Write-Host "  Viga: kasutajate fail ei leitud ($csvPath)." -ForegroundColor Red
        return
    }

    $users = @(Import-Csv -Path $csvPath -Encoding UTF8)
    $total = $users.Count

    $cntWeak      = 0
    $cntGood      = 0
    $cntStrong    = 0
    $cntBadUser   = 0
    $problemLines = [System.Collections.Generic.List[string]]::new()

    Write-Host ""

    for ($i = 0; $i -lt $total; $i++) {
        $u = $users[$i]
        Show-Progress -Current ($i + 1) -Total $total -Activity "Kasutajaid kontrollitakse"
        Start-Sleep -Milliseconds 12

        $usernameOk = $u.Username -match '^[a-z]+\.[a-z]+$'
        if (-not $usernameOk) {
            $cntBadUser++
            $problemLines.Add("  [kasutajanimi] $($u.Username)")
        }

        $pw         = $u.Password
        $lenPw      = $pw.Length
        $hasUpper   = $pw -cmatch '[A-Z]'
        $hasLower   = $pw -cmatch '[a-z]'
        $hasDigit   = $pw -match '\d'
        $hasSpecial = $pw -match '[^a-zA-Z0-9]'
        $onlyLetters = $pw -match '^[a-zA-Z]+$'

        if ($lenPw -lt 8 -or ($onlyLetters -and $lenPw -lt 10)) {
            $cntWeak++
            $problemLines.Add("  [nõrk parool]  $($u.Username) => $pw")
        } elseif ($lenPw -ge 12 -and $hasUpper -and $hasLower -and $hasDigit -and $hasSpecial) {
            $cntStrong++
        } else {
            $cntGood++
        }
    }

    $divider = "-" * 40
    Write-Host ""
    Write-Host "  $divider"
    Write-Host "  KASUTAJATE KONTROLLI TULEMUS"
    Write-Host "  $divider"
    Write-Host ("  {0,-28} {1}" -f "Kasutajaid kokku:", $total)
    Write-Host ("  {0,-28} {1}" -f "Vigaseid kasutajanimesid:", $cntBadUser)  -ForegroundColor Red
    Write-Host ("  {0,-28} {1}" -f "Nõrku paroole:", $cntWeak)                -ForegroundColor Red
    Write-Host ("  {0,-28} {1}" -f "Häid paroole:", $cntGood)                 -ForegroundColor Yellow
    Write-Host ("  {0,-28} {1}" -f "Tugevaid paroole:", $cntStrong)            -ForegroundColor Green
    Write-Host "  $divider"

    if ($problemLines.Count -gt 0) {
        Write-Host ""
        Write-Host "  Probleemsed kirjed:" -ForegroundColor Yellow
        $problemLines | ForEach-Object { Write-Host $_ }
    }

    Write-Host ""
}

function Write-Log {
    param(
        [string]$Command,
        [hashtable]$Arguments
    )

    $logsDir = Join-Path $script:Root "logs"
    if (-not (Test-Path $logsDir)) {
        New-Item -ItemType Directory -Path $logsDir | Out-Null
    }

    $logFile = Join-Path $logsDir "log.json"

    $safeArgs = @{}
    foreach ($k in $Arguments.Keys) {
        $v = $Arguments[$k]
        if ($v -is [System.Security.SecureString]) {
            $safeArgs[$k] = "***"
        } else {
            $safeArgs[$k] = $v
        }
    }

    $entry = [PSCustomObject]@{
        Time      = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
        Command   = $Command
        Arguments = $safeArgs
    }

    $entry | ConvertTo-Json -Depth 4 -Compress | Out-File -FilePath $logFile -Encoding UTF8 -Append
}

function Show-Progress {
    param(
        [int]$Current,
        [int]$Total,
        [string]$Activity
    )

    if ($Total -le 0) { return }

    $pct      = [Math]::Min(100, [int](($Current / $Total) * 100))
    $barLen   = 40
    $filled   = [int](($pct / 100) * $barLen)
    $empty    = $barLen - $filled

    $blocks   = "=" * $filled
    $spaces   = " " * $empty
    $arrow    = if ($filled -lt $barLen) { ">" } else { "=" }

    $bar      = "[" + $blocks + $arrow + $spaces + "]"

    $spinner  = @("|", "/", "-", "\")
    $spin     = $spinner[$Current % 4]

    $cr       = [char]13
    $line     = "${cr}  $spin $Activity  $bar  $pct%  ($Current / $Total)"
    Write-Host $line -NoNewline

    if ($Current -ge $Total) {
        Write-Host ""
    }
}
