param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$TargetFiles
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$SettingsPath = Join-Path $ScriptDir "settings.txt"
$OutRoot = Join-Path $ScriptDir "output"

# ============================================================================
# Default Settings (Commercial Japanese Novel Style)
# ============================================================================
$cfg = @{
    DO_EPUB                    = "1"
    DO_AZW3                    = "1"
    DO_KFX                     = "1"
    DO_MOBI                    = "0"
    DO_HTML                    = "0"
    DO_PDF_6                   = "1"
    DO_PDF_7                   = "1"
    DO_PDF_8                   = "1"
    DO_PDF_10                  = "1"
    DO_PDF_PHONE               = "0"
    DO_PDF_BUNKO               = "0"
    DO_PDF_SHINSHO             = "0"
    DO_PDF_A5                  = "0"
    DO_PDF_CUSTOM              = "0"
    CUSTOM_PDF_LABEL           = "custom"
    CUSTOM_PDF_WIDTH           = "105"
    CUSTOM_PDF_HEIGHT          = "148"
    CUSTOM_PDF_MARGIN          = "10"
    CUSTOM_PDF_FONT            = "9"
    FONT_SIZE_OFFSET           = "0"
    MARGIN_OFFSET              = "0"
    FORCE_FONT_SIZE            = ""
    FORCE_MARGIN               = ""
    LINE_HEIGHT                = "1.75"
    RUBY_FONT_SIZE             = "0.5"
    FONT_PRESET                = "mincho"
    CUSTOM_FONT_FAMILY         = ""
    PDF_THEME                  = "white"
    PDF_PAGE_NUMBER            = "bottom-center"
    PDF_RUNNING_HEADER         = "0"
    UPRIGHT_EXCLAIM            = "1"
    TCY_EXCLAIM                = "1"
    TCY_NORMALIZE_EXCLAIM_HALF = "1"
    UPRIGHT_NUMBERS            = "1"
    TCY_NUMBER_DIGITS          = "2"
    TCY_FULLWIDTH_NUM          = "1"
    UPRIGHT_SINGLE_ALPHA       = "1"
    NAROU_PAREN_RUBY           = "1"
    BOUTEN_STYLE               = "sesame"
    MARKDOWN_BOLD              = "1"
    ENABLE_MANUAL_PAGE_BREAK   = "1"
    AUTO_INDENT                = "1"
    STRIP_DIALOGUE_SPACE       = "1"
    FIX_DOUBLE_MINUTE          = "1"
    FIX_ELLIPSIS               = "1"
    FIX_DASH                   = "1"
    CONNECT_DASH               = "1"
    FIX_EXCLAIM_SPACE          = "1"
    EMPTY_LINE_MODE            = "0"
    CHAPTER_PAGE_BREAK         = "1"
    AUTO_DETECT_CHAPTERS       = "0"
    COVER_IMAGE                = "AUTO"
    ADD_TITLE_PAGE             = "1"
    ADD_PDF_TOC                = "0"
    AUTHOR                     = ""
    ADD_COLOPHON               = "0"
    PUBLISHER                  = ""
    COLOPHON_DATE              = ""
    COLOPHON_NOTE              = ""
    MERGE_INTO_ONE_BOOK        = "0"
    MERGED_BOOK_TITLE          = ""
    INCLUDE_SUBFOLDERS         = "0"
}

function Read-TextAuto([string]$Path) {
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        return [System.Text.Encoding]::UTF8.GetString($bytes, 3, $bytes.Length - 3)
    }
    try {
        $strictUtf8 = New-Object System.Text.UTF8Encoding($false, $true)
        return $strictUtf8.GetString($bytes)
    } catch {
        return [System.Text.Encoding]::GetEncoding(932).GetString($bytes)
    }
}

if (Test-Path -LiteralPath $SettingsPath) {
    $lines = (Read-TextAuto $SettingsPath) -split "`r?`n"
    foreach ($line in $lines) {
        $t = $line.Trim()
        if ($t -eq "" -or $t.StartsWith("#") -or $t.StartsWith(";")) { continue }
        $idx = $t.IndexOf("=")
        if ($idx -gt 0) {
            $k = $t.Substring(0, $idx).Trim().ToUpperInvariant()
            $v = $t.Substring($idx + 1).Trim()
            if ($cfg.ContainsKey($k)) { $cfg[$k] = $v }
        }
    }
}

function To-Int([string]$Val, [int]$Default) {
    $n = 0
    if ([int]::TryParse($Val, [ref]$n)) { return $n }
    return $Default
}

function To-Bool([string]$Val) {
    return ($Val -eq "1" -or $Val -ieq "true" -or $Val -ieq "yes" -or $Val -ieq "on")
}

$doEpub         = To-Bool $cfg["DO_EPUB"]
$doAzw3         = To-Bool $cfg["DO_AZW3"]
$doKfx          = To-Bool $cfg["DO_KFX"]
$doMobi         = To-Bool $cfg["DO_MOBI"]
$doHtml         = To-Bool $cfg["DO_HTML"]

$doPdf6         = To-Bool $cfg["DO_PDF_6"]
$doPdf7         = To-Bool $cfg["DO_PDF_7"]
$doPdf8         = To-Bool $cfg["DO_PDF_8"]
$doPdf10        = To-Bool $cfg["DO_PDF_10"]
$doPdfPhone     = To-Bool $cfg["DO_PDF_PHONE"]
$doPdfBunko     = To-Bool $cfg["DO_PDF_BUNKO"]
$doPdfShinsho   = To-Bool $cfg["DO_PDF_SHINSHO"]
$doPdfA5        = To-Bool $cfg["DO_PDF_A5"]
$doPdfCustom    = To-Bool $cfg["DO_PDF_CUSTOM"]

$customLabel    = if ($cfg["CUSTOM_PDF_LABEL"] -ne "") { ($cfg["CUSTOM_PDF_LABEL"] -replace '[^0-9A-Za-z_\-]', '_') } else { "custom" }
$customW        = To-Int $cfg["CUSTOM_PDF_WIDTH"] 105
$customH        = To-Int $cfg["CUSTOM_PDF_HEIGHT"] 148
$customM        = To-Int $cfg["CUSTOM_PDF_MARGIN"] 10
$customF        = To-Int $cfg["CUSTOM_PDF_FONT"] 9

$fontOffset     = To-Int $cfg["FONT_SIZE_OFFSET"] 0
$marginOff      = To-Int $cfg["MARGIN_OFFSET"] 0
$forceFont      = $cfg["FORCE_FONT_SIZE"]
$forceMargin    = $cfg["FORCE_MARGIN"]
$lineHeight     = if ($cfg["LINE_HEIGHT"] -ne "") { $cfg["LINE_HEIGHT"] } else { "1.75" }
$rubySize       = if ($cfg["RUBY_FONT_SIZE"] -ne "") { $cfg["RUBY_FONT_SIZE"] } else { "0.5" }

$fontPreset     = $cfg["FONT_PRESET"].ToLowerInvariant()
$customFontFam  = $cfg["CUSTOM_FONT_FAMILY"]
$pdfTheme       = $cfg["PDF_THEME"].ToLowerInvariant()
$pdfPageNum     = $cfg["PDF_PAGE_NUMBER"].ToLowerInvariant()
$pdfRunHeader   = To-Bool $cfg["PDF_RUNNING_HEADER"]

$uprightExclaim = To-Bool $cfg["UPRIGHT_EXCLAIM"]
$tcyExclaim     = To-Bool $cfg["TCY_EXCLAIM"]
$tcyNormHalf    = To-Bool $cfg["TCY_NORMALIZE_EXCLAIM_HALF"]
$uprightNumbers = To-Bool $cfg["UPRIGHT_NUMBERS"]
$tcyNumDigits   = To-Int $cfg["TCY_NUMBER_DIGITS"] 2
$tcyFwNum       = To-Bool $cfg["TCY_FULLWIDTH_NUM"]
$uprightAlpha1  = To-Bool $cfg["UPRIGHT_SINGLE_ALPHA"]

$narouParenRuby = To-Bool $cfg["NAROU_PAREN_RUBY"]
$boutenStyleKey = $cfg["BOUTEN_STYLE"].ToLowerInvariant()
$mdBold         = To-Bool $cfg["MARKDOWN_BOLD"]
$manualPgBreak  = To-Bool $cfg["ENABLE_MANUAL_PAGE_BREAK"]

$autoIndent     = To-Bool $cfg["AUTO_INDENT"]
$stripDlgSpace  = To-Bool $cfg["STRIP_DIALOGUE_SPACE"]
$fixDoubleMin   = To-Bool $cfg["FIX_DOUBLE_MINUTE"]
$fixEllipsis    = To-Bool $cfg["FIX_ELLIPSIS"]
$fixDash        = To-Bool $cfg["FIX_DASH"]
$connectDash    = To-Bool $cfg["CONNECT_DASH"]
$fixExclaimSp   = To-Bool $cfg["FIX_EXCLAIM_SPACE"]
$emptyLineMode  = To-Int $cfg["EMPTY_LINE_MODE"] 0

$chapBreak      = To-Bool $cfg["CHAPTER_PAGE_BREAK"]
$autoDetectCh   = To-Bool $cfg["AUTO_DETECT_CHAPTERS"]
$coverSetting   = $cfg["COVER_IMAGE"]
$addTitlePg     = To-Bool $cfg["ADD_TITLE_PAGE"]
$addPdfToc      = To-Bool $cfg["ADD_PDF_TOC"]
$authorName     = $cfg["AUTHOR"]
$addColophon    = To-Bool $cfg["ADD_COLOPHON"]
$publisherName  = $cfg["PUBLISHER"]
$colophonDate   = $cfg["COLOPHON_DATE"]
$colophonNote   = $cfg["COLOPHON_NOTE"]

$mergeMode      = To-Bool $cfg["MERGE_INTO_ONE_BOOK"]
$mergedTitle    = $cfg["MERGED_BOOK_TITLE"]
$includeSubdir  = To-Bool $cfg["INCLUDE_SUBFOLDERS"]

# Resolve Font Family for PDF/HTML
$pdfFontFamily = '"BIZ UDMincho", "Yu Mincho", "MS Mincho", serif'
switch ($fontPreset) {
    "udmincho" { $pdfFontFamily = '"BIZ UDMincho", "Yu Mincho", serif' }
    "yumincho" { $pdfFontFamily = '"Yu Mincho", "BIZ UDMincho", "MS Mincho", serif' }
    "gothic"   { $pdfFontFamily = '"BIZ UDGothic", "Yu Gothic", "Meiryo", sans-serif' }
    "udgothic" { $pdfFontFamily = '"BIZ UDGothic", "Meiryo", sans-serif' }
    default    { $pdfFontFamily = '"BIZ UDMincho", "Yu Mincho", "MS Mincho", serif' }
}
if ($customFontFam -ne "") {
    $safeFam = $customFontFam.Replace('"', '')
    $pdfFontFamily = "`"$safeFam`", $pdfFontFamily"
}

# Resolve Bouten CSS Style
$boutenCssVal = "filled sesame"
switch ($boutenStyleKey) {
    "dot"           { $boutenCssVal = "filled dot" }
    "circle"        { $boutenCssVal = "open circle" }
    "double-circle" { $boutenCssVal = "filled double-circle" }
    "triangle"      { $boutenCssVal = "filled triangle" }
    default         { $boutenCssVal = "filled sesame" }
}

# Resolve PDF Theme Colors
$themeBg = "#ffffff"
$themeFg = "#000000"
$themeMuted = "#666666"
switch ($pdfTheme) {
    "sepia" { $themeBg = "#f6f1e3"; $themeFg = "#2b241c"; $themeMuted = "#6e6150" }
    "dark"  { $themeBg = "#141414"; $themeFg = "#e6e6e6"; $themeMuted = "#999999" }
    default { $themeBg = "#ffffff"; $themeFg = "#000000"; $themeMuted = "#666666" }
}

# ============================================================================
# Tool Detection
# ============================================================================
$edgeExe = $null
foreach ($c in @("C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe", "C:\Program Files\Microsoft\Edge\Application\msedge.exe")) {
    if (Test-Path -LiteralPath $c) { $edgeExe = $c; break }
}
if (-not $edgeExe) {
    $cmd = Get-Command "msedge.exe" -ErrorAction SilentlyContinue
    if ($cmd) { $edgeExe = $cmd.Source }
}

$calibreExe = $null
$cmdCal = Get-Command "ebook-convert.exe" -ErrorAction SilentlyContinue
if ($cmdCal) {
    $calibreExe = $cmdCal.Source
} else {
    foreach ($c in @("C:\Program Files\Calibre2\ebook-convert.exe", "C:\Program Files (x86)\Calibre2\ebook-convert.exe")) {
        if (Test-Path -LiteralPath $c) { $calibreExe = $c; break }
    }
}

$anyPdf = ($doPdf6 -or $doPdf7 -or $doPdf8 -or $doPdf10 -or $doPdfPhone -or $doPdfBunko -or $doPdfShinsho -or $doPdfA5 -or $doPdfCustom)

Write-Host "========================================================"
Write-Host " Vertical Novel Converter (Commercial Book Style)"
Write-Host "========================================================"
Write-Host "[OK] Built-in Vertical EPUB3 / HTML generator ready."

if ($anyPdf) {
    if ($edgeExe) {
        Write-Host "[OK] Microsoft Edge found -> Vertical PDF enabled."
    } else {
        Write-Host "[Warning] Microsoft Edge not found -> All PDFs will be skipped."
        $doPdf6 = $false; $doPdf7 = $false; $doPdf8 = $false; $doPdf10 = $false
        $doPdfPhone = $false; $doPdfBunko = $false; $doPdfShinsho = $false; $doPdfA5 = $false; $doPdfCustom = $false
    }
}

if ($doAzw3 -or $doKfx -or $doMobi) {
    if ($calibreExe) {
        Write-Host "[OK] Calibre (ebook-convert) found -> AZW3 / KFX / MOBI enabled."
    } else {
        Write-Host "[Warning] Calibre not found -> AZW3 / KFX / MOBI will be skipped."
        $doAzw3 = $false; $doKfx = $false; $doMobi = $false
    }
}

Write-Host "Layout  : Font=$fontPreset | Theme=$pdfTheme | PageNum=$pdfPageNum | Header=$pdfRunHeader"
Write-Host "Vertical: UprightNum=$uprightNumbers | UprightExcl=$uprightExclaim | TCY(Excl=$tcyExclaim, Dig=$tcyNumDigits, FW=$tcyFwNum)"
Write-Host "BookFix : Indent=$autoIndent | DoubleMin=$fixDoubleMin | DashConnect=$connectDash | Ellipsis=$fixEllipsis"
Write-Host "--------------------------------------------------------"

# ============================================================================
# Collect Input Files (.txt / .md)
# ============================================================================
$excludeNames = @("settings.txt", "readme.txt", "readme.md", "license.txt", "license.md")
$inputs = New-Object System.Collections.Generic.List[System.IO.FileInfo]

if ($TargetFiles -and $TargetFiles.Count -gt 0) {
    foreach ($p in $TargetFiles) {
        if (Test-Path -LiteralPath $p -PathType Leaf) {
            $fi = Get-Item -LiteralPath $p
            if ($fi.Extension -match '^\.(txt|md)$') {
                $inputs.Add($fi)
            }
        } elseif (Test-Path -LiteralPath $p -PathType Container) {
            $subFound = Get-ChildItem -LiteralPath $p -File -Recurse:$includeSubdir |
                Where-Object { ($_.Extension -match '^\.(txt|md)$') -and ($excludeNames -notcontains $_.Name.ToLowerInvariant()) } |
                Sort-Object FullName
            foreach ($fi in $subFound) { $inputs.Add($fi) }
        }
    }
} else {
    $found = Get-ChildItem -LiteralPath $ScriptDir -File -Recurse:$includeSubdir |
        Where-Object {
            ($_.Extension -match '^\.(txt|md)$') -and
            ($excludeNames -notcontains $_.Name.ToLowerInvariant()) -and
            (-not $_.FullName.StartsWith($OutRoot, [System.StringComparison]::OrdinalIgnoreCase))
        } |
        Sort-Object FullName
    foreach ($fi in $found) {
        $inputs.Add($fi)
    }
}

if ($inputs.Count -eq 0) {
    Write-Host "[Warning] No .txt or .md novel files found."
    Write-Host "Put your .txt / .md files in this folder or drag-and-drop them onto the .bat file."
    exit 0
}

# ============================================================================
# Cover Image Finder
# ============================================================================
function Find-CoverImage([string]$searchDir, [string]$baseName) {
    if ($coverSetting -ieq "NONE" -or $coverSetting -eq "") { return $null }

    if ($coverSetting -ine "AUTO") {
        if (Test-Path -LiteralPath $coverSetting -PathType Leaf) { return (Get-Item -LiteralPath $coverSetting).FullName }
        $rel1 = Join-Path $searchDir $coverSetting
        if (Test-Path -LiteralPath $rel1 -PathType Leaf) { return (Get-Item -LiteralPath $rel1).FullName }
        $rel2 = Join-Path $ScriptDir $coverSetting
        if (Test-Path -LiteralPath $rel2 -PathType Leaf) { return (Get-Item -LiteralPath $rel2).FullName }
        return $null
    }

    $exts = @(".jpg", ".jpeg", ".png", ".webp")
    foreach ($ext in $exts) {
        $p1 = Join-Path $searchDir ($baseName + $ext)
        if (Test-Path -LiteralPath $p1 -PathType Leaf) { return $p1 }
    }
    foreach ($ext in $exts) {
        $p2 = Join-Path $searchDir ("cover" + $ext)
        if (Test-Path -LiteralPath $p2 -PathType Leaf) { return $p2 }
    }
    if ($searchDir -ne $ScriptDir) {
        foreach ($ext in $exts) {
            $p3 = Join-Path $ScriptDir ("cover" + $ext)
            if (Test-Path -LiteralPath $p3 -PathType Leaf) { return $p3 }
        }
    }
    return $null
}

function Get-ImageMime([string]$path) {
    $ext = [System.IO.Path]::GetExtension($path).ToLowerInvariant()
    switch ($ext) {
        ".png"  { return "image/png" }
        ".webp" { return "image/webp" }
        default { return "image/jpeg" }
    }
}

# ============================================================================
# Typography & Vertical Character Normalizers
# ============================================================================
function Xml-Escape([string]$s) {
    if ($null -eq $s) { return "" }
    return [System.Security.SecurityElement]::Escape($s)
}

function Convert-FullwidthDigitsToHalf([string]$s) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $s.ToCharArray()) {
        $code = [int]$ch
        if ($code -ge 0xFF10 -and $code -le 0xFF19) {
            [void]$sb.Append([char]($code - 0xFEE0))
        } else {
            [void]$sb.Append($ch)
        }
    }
    return $sb.ToString()
}

function Convert-AsciiToFullwidth([string]$s) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $s.ToCharArray()) {
        $code = [int]$ch
        if ($code -ge 0x21 -and $code -le 0x7E) {
            [void]$sb.Append([char]($code + 0xFEE0))
        } else {
            [void]$sb.Append($ch)
        }
    }
    return $sb.ToString()
}

function Normalize-Typography([string]$line) {
    $s = $line

    if ($stripDlgSpace) {
        # Remove leading fullwidth/halfwidth space right before opening Japanese quotes
        $s = [regex]::Replace($s, '^[\u3000\u0020]+(?=[\u300C\u300E])', '')
    }

    if ($fixDoubleMin) {
        # Convert curly/fullwidth/straight double quotes to vertical double-minute quotes: 〝 (U+301D) and 〟 (U+301F)
        $dmOpen  = [string][char]0x301D
        $dmClose = [string][char]0x301F

        # Curly pairs: “...” / ”...” / “...“
        $s = [regex]::Replace($s, '\u201C([^\u201C\u201D\r\n]+?)\u201D', ($dmOpen + '$1' + $dmClose))
        $s = [regex]::Replace($s, '\u201D([^\u201C\u201D\r\n]+?)\u201D', ($dmOpen + '$1' + $dmClose))
        $s = [regex]::Replace($s, '\u201C([^\u201C\u201D\r\n]+?)\u201C', ($dmOpen + '$1' + $dmClose))

        # Fullwidth straight double quotes: ＂...＂
        $s = [regex]::Replace($s, '\uFF02([^\uFF02\r\n]+?)\uFF02', ($dmOpen + '$1' + $dmClose))

        # ASCII straight double quotes: "..." (safe here because HTML tags are not generated yet)
        $s = [regex]::Replace($s, '"([^"\r\n]+?)"', ($dmOpen + '$1' + $dmClose))

        # Normalize standalone curly quotes (e.g. multi-line quotes) and deprecated closing 〞(U+301E) -> 〟(U+301F)
        $s = $s.Replace([string][char]0x201C, $dmOpen)
        $s = $s.Replace([string][char]0x201D, $dmClose)
        $s = $s.Replace([string][char]0x301E, $dmClose)
    }

    if ($fixEllipsis) {
        # Convert ..., ......, ・・・, or single … into paired …… (U+2026 U+2026)
        $s = [regex]::Replace($s, '\.{3,}', ([string][char]0x2026 + [string][char]0x2026))
        $s = [regex]::Replace($s, '\u30FB{3,}', ([string][char]0x2026 + [string][char]0x2026))
        $s = [regex]::Replace($s, '(?<!\u2026)\u2026(?!\u2026)', ([string][char]0x2026 + [string][char]0x2026))
    }

    if ($fixDash) {
        # Unify EM DASH (U+2014) to HORIZONTAL BAR (U+2015) first
        $s = $s.Replace([string][char]0x2014, [string][char]0x2015)
        # Convert -- or ── (U+2500) or single ― (U+2015) into paired ―― (U+2015 U+2015)
        $s = [regex]::Replace($s, '(?<!-)--(?!-)', ([string][char]0x2015 + [string][char]0x2015))
        $s = [regex]::Replace($s, '\u2500{2,}', ([string][char]0x2015 + [string][char]0x2015))
        $s = [regex]::Replace($s, '(?<!\u2015)\u2015(?!\u2015)', ([string][char]0x2015 + [string][char]0x2015))
    }

    if ($fixExclaimSp) {
        # Insert fullwidth space after !/?/‼/⁉/⁈/⁇ unless followed by space, closing bracket, or another !/?
        $exChars = '!\?\uFF01\uFF1F\u203C\u2047\u2048\u2049'
        $noSpaceAfter = $exChars + '\u3000\u0020\u300D\u300F\uFF09\u3011\u3015\u3009\u300B\u301E\u301F\u201D"\)\r\n'
        $s = [regex]::Replace($s, "([$exChars])(?![$noSpaceAfter]|`$)", ('$1' + [string][char]0x3000))
    }

    return $s
}

function Apply-VerticalCharFormatting([string]$s, $tokens) {
    $res = $s

    # A. Connect continuous dashes (―― / ——) seamlessly via CSS and prevent line break split
    if ($connectDash) {
        $res = [regex]::Replace($res, '[\u2015\u2014]{2,}', {
            param($m)
            $idx = $tokens.Count
            $tokens.Add('<span class="dash">' + $m.Value + '</span>')
            return "___NTOK_${idx}___"
        })
    }

    # A2. Prevent line break split on continuous ellipsis (……)
    if ($fixEllipsis) {
        $res = [regex]::Replace($res, '\u2026{2,}', {
            param($m)
            $idx = $tokens.Count
            $tokens.Add('<span class="ellipsis">' + $m.Value + '</span>')
            return "___NTOK_${idx}___"
        })
    }

    # B. Exclamation & Question pairs + Unicode double marks (‼ U+203C, ⁇ U+2047, ⁈ U+2048, ⁉ U+2049)
    $exAdj = '!\?\uFF01\uFF1F\u203C\u2047\u2048\u2049'
    if ($tcyExclaim) {
        $res = [regex]::Replace($res, '[\u203C\u2047\u2048\u2049]', {
            param($m)
            $ch = $m.Value
            $pairHalf = "!!"
            $pairFull = [string][char]0xFF01 + [string][char]0xFF01
            if ($ch -eq [string][char]0x2049) {
                $pairHalf = "!?"
                $pairFull = [string][char]0xFF01 + [string][char]0xFF1F
            } elseif ($ch -eq [string][char]0x2048) {
                $pairHalf = "?!"
                $pairFull = [string][char]0xFF1F + [string][char]0xFF01
            } elseif ($ch -eq [string][char]0x2047) {
                $pairHalf = "??"
                $pairFull = [string][char]0xFF1F + [string][char]0xFF1F
            }
            $val = if ($tcyNormHalf) { $pairHalf } else { $pairFull }
            $idx = $tokens.Count
            $tokens.Add('<span class="tcy">' + $val + '</span>')
            return "___NTOK_${idx}___"
        })

        $exPattern = "(?<![$exAdj])(!!|!\?|\?!|\?\?|\uFF01\uFF01|\uFF01\uFF1F|\uFF1F\uFF01|\uFF1F\uFF1F)(?![$exAdj])"
        $res = [regex]::Replace($res, $exPattern, {
            param($m)
            $val = $m.Groups[1].Value
            if ($tcyNormHalf) {
                $val = $val.Replace([string][char]0xFF01, "!").Replace([string][char]0xFF1F, "?")
            }
            $idx = $tokens.Count
            $tokens.Add('<span class="tcy">' + $val + '</span>')
            return "___NTOK_${idx}___"
        })
    } elseif ($uprightExclaim) {
        $res = $res.Replace([string][char]0x203C, ([string][char]0xFF01 + [string][char]0xFF01))
        $res = $res.Replace([string][char]0x2049, ([string][char]0xFF01 + [string][char]0xFF1F))
        $res = $res.Replace([string][char]0x2048, ([string][char]0xFF1F + [string][char]0xFF01))
        $res = $res.Replace([string][char]0x2047, ([string][char]0xFF1F + [string][char]0xFF1F))
    }

    # C. Remaining standalone or 3+ halfwidth ! and ? -> fullwidth upright ！ and ？
    if ($uprightExclaim) {
        $res = $res.Replace("!", [string][char]0xFF01).Replace("?", [string][char]0xFF1F)
    }

    # D. Tate-chu-yoko for numbers (2 digits or 2-3 digits)
    if ($tcyNumDigits -eq 2 -or $tcyNumDigits -eq 3) {
        $q = if ($tcyNumDigits -eq 3) { "2,3" } else { "2" }
        $numPat = "(?<![0-9A-Za-z_.\uFF10-\uFF19])([0-9]{$q})(?![0-9A-Za-z_.\uFF10-\uFF19])"
        $res = [regex]::Replace($res, $numPat, {
            param($m)
            $idx = $tokens.Count
            $tokens.Add('<span class="tcy">' + $m.Groups[1].Value + '</span>')
            return "___NTOK_${idx}___"
        })

        if ($tcyFwNum) {
            $fwPat = "(?<![0-9A-Za-z_.\uFF10-\uFF19\uFF0E])([\uFF10-\uFF19]{$q})(?![0-9A-Za-z_.\uFF10-\uFF19\uFF0E])"
            $res = [regex]::Replace($res, $fwPat, {
                param($m)
                $half = Convert-FullwidthDigitsToHalf $m.Groups[1].Value
                $idx = $tokens.Count
                $tokens.Add('<span class="tcy">' + $half + '</span>')
                return "___NTOK_${idx}___"
            })
        }
    }

    # E. Upright remaining halfwidth numbers (e.g. single digit 7 -> ７, 2026 -> ２０２６, 3.5 -> ３．５)
    if ($uprightNumbers) {
        $res = [regex]::Replace($res, '(?<![A-Za-z_&#])([0-9]+)\.([0-9]+)(?![A-Za-z_;])', {
            param($m)
            return (Convert-AsciiToFullwidth $m.Groups[1].Value) + [string][char]0xFF0E + (Convert-AsciiToFullwidth $m.Groups[2].Value)
        })
        $res = [regex]::Replace($res, '(?<![A-Za-z_&#])([0-9]+)(?![A-Za-z_;])', {
            param($m)
            return (Convert-AsciiToFullwidth $m.Groups[1].Value)
        })
    }

    # F. Upright isolated single ASCII letter (e.g. Sランク -> Ｓランク, A組 -> Ａ組)
    if ($uprightAlpha1) {
        $res = [regex]::Replace($res, '(?<![A-Za-z0-9_&])([A-Za-z])(?![A-Za-z0-9_;])', {
            param($m)
            return (Convert-AsciiToFullwidth $m.Groups[1].Value)
        })
    }

    return $res
}

function Convert-NovelInline([string]$line) {
    $tokens = New-Object System.Collections.Generic.List[string]

    # 0a. Protect URLs from typography / fullwidth conversion
    $work = [regex]::Replace($line, 'https?://[^\s\u3000<>"]+', {
        param($m)
        $idx = $tokens.Count
        $tokens.Add((Xml-Escape $m.Value))
        return "___NTOK_${idx}___"
    })

    # 0b. Preserve existing HTML <ruby>base<rt>ruby</rt></ruby> tags before XML escaping
    $work = [regex]::Replace($work, '<ruby>([^<>]+?)(?:<rp>[^<>]*</rp>)?<rt>([^<>]+?)</rt>(?:<rp>[^<>]*</rp>)?</ruby>', {
        param($m)
        $idx = $tokens.Count
        $b = Xml-Escape $m.Groups[1].Value
        $r = Xml-Escape $m.Groups[2].Value
        $tokens.Add("<ruby>$b<rt>$r</rt></ruby>")
        return "___NTOK_${idx}___"
    }, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)

    # 0c. Apply Japanese typography normalizations (double-minute, ellipsis, dash, exclaim space, dialogue space)
    $work = Normalize-Typography $work

    # 0d. Escape XML special characters
    $s = Xml-Escape $work

    # 1. Bouten (Kakuyomu emphasis dots): <<text>>
    $s = [regex]::Replace($s, '\u300A\u300A([^\r\n]+?)\u300B\u300B', {
        param($m)
        $inner = Apply-VerticalCharFormatting $m.Groups[1].Value $tokens
        $idx = $tokens.Count
        $tokens.Add('<span class="em-dot">' + $inner + '</span>')
        return "___NTOK_${idx}___"
    })

    # 2. Ruby escape: |<< -> literal <<
    $s = [regex]::Replace($s, '[\|\uFF5C]\u300A', {
        param($m)
        $idx = $tokens.Count
        $tokens.Add([string][char]0x300A)
        return "___NTOK_${idx}___"
    })

    if ($narouParenRuby) {
        $s = [regex]::Replace($s, '[\|\uFF5C]\uFF08', {
            param($m)
            $idx = $tokens.Count
            $tokens.Add([string][char]0xFF08)
            return "___NTOK_${idx}___"
        })
        $s = [regex]::Replace($s, '[\|\uFF5C]\(', {
            param($m)
            $idx = $tokens.Count
            $tokens.Add("(")
            return "___NTOK_${idx}___"
        })
    }

    # 3. Explicit ruby with <<>>: |base<<ruby>>
    $s = [regex]::Replace($s, '[\|\uFF5C]([^\r\n\|\uFF5C\u300A\u300B]{1,30}?)\u300A([^\r\n\u300A\u300B]{1,40}?)\u300B', {
        param($m)
        $baseFmt = Apply-VerticalCharFormatting $m.Groups[1].Value $tokens
        $idx = $tokens.Count
        $tokens.Add('<ruby>' + $baseFmt + '<rt>' + $m.Groups[2].Value + '</rt></ruby>')
        return "___NTOK_${idx}___"
    })

    # 4. Explicit ruby with Narou parentheses: |base(kana)
    $kanaClass = '[\u3041-\u3096\u309D\u309E\u30A1-\u30FA\u30FB-\u30FE\u0020\u3000]{1,20}'
    if ($narouParenRuby) {
        $s = [regex]::Replace($s, "[\|\uFF5C]([^\r\n\|\uFF5C\uFF08\uFF09\(\)]{1,30}?)\uFF08($kanaClass)\uFF09", {
            param($m)
            $baseFmt = Apply-VerticalCharFormatting $m.Groups[1].Value $tokens
            $idx = $tokens.Count
            $tokens.Add('<ruby>' + $baseFmt + '<rt>' + $m.Groups[2].Value + '</rt></ruby>')
            return "___NTOK_${idx}___"
        })
        $s = [regex]::Replace($s, "[\|\uFF5C]([^\r\n\|\uFF5C\uFF08\uFF09\(\)]{1,30}?)\(($kanaClass)\)", {
            param($m)
            $baseFmt = Apply-VerticalCharFormatting $m.Groups[1].Value $tokens
            $idx = $tokens.Count
            $tokens.Add('<ruby>' + $baseFmt + '<rt>' + $m.Groups[2].Value + '</rt></ruby>')
            return "___NTOK_${idx}___"
        })
    }

    # 5. Auto kanji ruby with <<>>: Kanji<<ruby>>
    $kanjiClass = '[\u4E00-\u9FFF\u3400-\u4DBF\u3005\u3006\u3007\u30F5\u30F6]{1,20}'
    $s = [regex]::Replace($s, "($kanjiClass)\u300A([^\r\n\u300A\u300B]{1,40}?)\u300B", {
        param($m)
        $idx = $tokens.Count
        $tokens.Add('<ruby>' + $m.Groups[1].Value + '<rt>' + $m.Groups[2].Value + '</rt></ruby>')
        return "___NTOK_${idx}___"
    })

    # 6. Auto kanji ruby with Narou parentheses: Kanji(kana)
    if ($narouParenRuby) {
        $s = [regex]::Replace($s, "($kanjiClass)\uFF08($kanaClass)\uFF09", {
            param($m)
            $idx = $tokens.Count
            $tokens.Add('<ruby>' + $m.Groups[1].Value + '<rt>' + $m.Groups[2].Value + '</rt></ruby>')
            return "___NTOK_${idx}___"
        })
        $s = [regex]::Replace($s, "($kanjiClass)\(($kanaClass)\)", {
            param($m)
            $idx = $tokens.Count
            $tokens.Add('<ruby>' + $m.Groups[1].Value + '<rt>' + $m.Groups[2].Value + '</rt></ruby>')
            return "___NTOK_${idx}___"
        })
    }

    # 7. Markdown Bold (**text**)
    if ($mdBold) {
        $s = [regex]::Replace($s, '\*\*([^\r\n\*]+?)\*\*', {
            param($m)
            $inner = Apply-VerticalCharFormatting $m.Groups[1].Value $tokens
            $idx = $tokens.Count
            $tokens.Add('<strong>' + $inner + '</strong>')
            return "___NTOK_${idx}___"
        })
    }

    # 8. Apply vertical character formatting (dash connect, upright digits/exclaims/single-alpha & TCY)
    $s = Apply-VerticalCharFormatting $s $tokens

    # 9. Restore tokens in reverse order (handles nested tokens cleanly)
    for ($i = $tokens.Count - 1; $i -ge 0; $i--) {
        $s = $s.Replace("___NTOK_${i}___", $tokens[$i])
    }
    return $s
}

function Should-Indent([string]$rawLine) {
    if ([string]::IsNullOrEmpty($rawLine)) { return $false }
    $ch = $rawLine[0]
    $skipChars = @(
        [char]0x0020, [char]0x0009, [char]0x3000,
        [char]0x300C, [char]0x300E, [char]0xFF08, [char]0x3010, [char]0x3014,
        [char]0x3008, [char]0x300A, [char]0x301D, [char]0x201C, [char]0x201D, [char]0x0022, [char]0xFF02,
        [char]0x2026, [char]0x2014, [char]0x2015, [char]0x2500
    )
    return ($skipChars -notcontains $ch)
}

function Is-AutoChapterHeading([string]$trimmed) {
    if (-not $autoDetectCh) { return $false }
    if ($trimmed.Length -eq 0 -or $trimmed.Length -gt 40) { return $false }
    if ($trimmed.EndsWith([string][char]0x3002) -or $trimmed.StartsWith([string][char]0x300C) -or $trimmed.StartsWith([string][char]0x300E)) {
        return $false
    }
    $pat = '^(\u7B2C[\u3007\u4E00\u4E8C\u4E09\u56DB\u4E94\u516D\u4E03\u516B\u4E5D\u5341\u767E\u53430-9\uFF10-\uFF19]+[\u8A71\u7AE0\u5E55\u90E8\u7BC0]|(\u30D7\u30ED\u30ED\u30FC\u30B0|\u30A8\u30D4\u30ED\u30FC\u30B0|\u5E8F\u7AE0|\u7D42\u7AE0|\u5E55\u9593|\u3042\u3068\u304C\u304D))(\s|\u3000|$)'
    return ($trimmed -match $pat)
}

function Is-ManualPageBreak([string]$trimmed) {
    if (-not $manualPgBreak) { return $false }
    if ($trimmed -match '^(\[newpage\]|\[pagebreak\]|={3,}|\uFF3B\uFF03\u6539\u30DA\u30FC\u30B8\uFF3D|\uFF3B\uFF03\u6539\u4E01\uFF3D)$') {
        return $true
    }
    return $false
}

function Parse-Novel([string]$rawText, [string]$fallbackTitle) {
    $lines = $rawText -split "`r?`n"
    $bookTitle = $fallbackTitle
    $chapters = New-Object System.Collections.Generic.List[object]
    $curTitle = ""
    $curBody = New-Object System.Text.StringBuilder
    $firstNonEmptyHandled = $false
    $prevWasBlank = $false

    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        $trimmed = $line.Trim()

        if (-not $firstNonEmptyHandled -and $trimmed -ne "") {
            $firstNonEmptyHandled = $true
            if ($trimmed -match '^#\s+(.+)$') {
                $bookTitle = $Matches[1].Trim()
                continue
            }
        }

        if ($trimmed -match '^#{1,2}\s+(.+)$') {
            $hText = $Matches[1].Trim()
            if ($curBody.Length -gt 0 -or $curTitle -ne "") {
                $chapters.Add([PSCustomObject]@{ Title = $curTitle; Body = $curBody.ToString() })
                $curBody = New-Object System.Text.StringBuilder
            }
            $curTitle = $hText
            $prevWasBlank = $false
            continue
        }

        if (Is-AutoChapterHeading $trimmed) {
            if ($curBody.Length -gt 0 -or $curTitle -ne "") {
                $chapters.Add([PSCustomObject]@{ Title = $curTitle; Body = $curBody.ToString() })
                $curBody = New-Object System.Text.StringBuilder
            }
            $curTitle = $trimmed
            $prevWasBlank = $false
            continue
        }

        if ($trimmed -match '^###\s+(.+)$') {
            $sub = Convert-NovelInline ($Matches[1].Trim())
            [void]$curBody.AppendLine("<h3>$sub</h3>")
            $prevWasBlank = $false
            continue
        }

        if (Is-ManualPageBreak $trimmed) {
            [void]$curBody.AppendLine('<div class="manual-break">&#160;</div>')
            $prevWasBlank = $false
            continue
        }

        if ($trimmed -match '^(-{3,}|\*{3,})$') {
            [void]$curBody.AppendLine('<hr />')
            $prevWasBlank = $false
            continue
        }

        if ($trimmed -eq "") {
            if ($emptyLineMode -eq 2) { continue }
            if ($emptyLineMode -eq 1 -and $prevWasBlank) { continue }
            [void]$curBody.AppendLine('<p class="blank">&#160;</p>')
            $prevWasBlank = $true
            continue
        }

        $prevWasBlank = $false
        $normForIndent = if ($stripDlgSpace) { [regex]::Replace($line, '^[\u3000\u0020]+(?=[\u300C\u300E])', '') } else { $line }
        $htmlLine = Convert-NovelInline $line
        if ($autoIndent -and (Should-Indent $normForIndent)) {
            [void]$curBody.AppendLine("<p class=`"indent`">$htmlLine</p>")
        } else {
            [void]$curBody.AppendLine("<p>$htmlLine</p>")
        }
    }

    if ($curBody.Length -gt 0 -or $curTitle -ne "" -or $chapters.Count -eq 0) {
        $chapters.Add([PSCustomObject]@{ Title = $curTitle; Body = $curBody.ToString() })
    }

    return [PSCustomObject]@{
        Title    = $bookTitle
        Chapters = $chapters
    }
}

function Build-ColophonInnerHtml([string]$bookTitleHtml) {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('<div class="colophon">')
    [void]$sb.AppendLine("  <p class=`"col-title`">$bookTitleHtml</p>")
    if ($authorName -ne "")    { [void]$sb.AppendLine("  <p class=`"col-item`">" + (Xml-Escape $authorName) + "</p>") }
    if ($publisherName -ne "") { [void]$sb.AppendLine("  <p class=`"col-item`">" + (Xml-Escape $publisherName) + "</p>") }
    if ($colophonDate -ne "")  { [void]$sb.AppendLine("  <p class=`"col-item`">" + (Convert-NovelInline $colophonDate) + "</p>") }
    if ($colophonNote -ne "")  { [void]$sb.AppendLine("  <p class=`"col-note`">" + (Convert-NovelInline $colophonNote) + "</p>") }
    [void]$sb.AppendLine('</div>')
    return $sb.ToString()
}

# ============================================================================
# EPUB3 Generator (Vertical-RL, RTL Page Progression, Cover, TOC, Colophon)
# ============================================================================
function Add-ZipTextEntry($zip, [string]$name, [string]$content, [System.IO.Compression.CompressionLevel]$level) {
    $entry = $zip.CreateEntry($name, $level)
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    $bytes = $utf8NoBom.GetBytes($content)
    $stream = $entry.Open()
    try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
}

function Add-ZipFileEntry($zip, [string]$name, [string]$filePath) {
    $entry = $zip.CreateEntry($name, [System.IO.Compression.CompressionLevel]::Optimal)
    $bytes = [System.IO.File]::ReadAllBytes($filePath)
    $stream = $entry.Open()
    try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
}

function Build-VerticalEpub($novel, [string]$outPath, [string]$coverPath) {
    $outDir = Split-Path -Parent $outPath
    if (-not (Test-Path -LiteralPath $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
    if (Test-Path -LiteralPath $outPath) { Remove-Item -LiteralPath $outPath -Force }

    $bookId = "urn:uuid:" + [guid]::NewGuid().ToString()
    $modTime = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
    $escTitle = Xml-Escape $novel.Title
    $fmtTitle = Convert-NovelInline $novel.Title
    $escAuthor = Xml-Escape $authorName

    $epubCss = @"
@charset "UTF-8";
html {
  writing-mode: vertical-rl;
  -webkit-writing-mode: vertical-rl;
  -epub-writing-mode: vertical-rl;
  text-orientation: mixed;
  line-break: strict;
  hanging-punctuation: allow-end;
}
body {
  font-family: serif;
  line-height: $lineHeight;
  text-align: justify;
  margin: 0;
  padding: 0;
}
.cover-wrap {
  margin: 0;
  padding: 0;
  text-align: center;
}
.cover-wrap img {
  max-width: 100%;
  max-height: 100%;
}
.title-page {
  margin: 2em 1.5em;
}
.title-page h1 {
  font-size: 1.5em;
  font-weight: bold;
  margin: 0 0 0 1.2em;
}
.title-page .author {
  font-size: 1.0em;
  margin-top: 2em;
}
h2.chap-title {
  font-size: 1.25em;
  font-weight: bold;
  margin: 0 1em 0 1.5em;
}
h3 {
  font-size: 1.05em;
  font-weight: bold;
  margin: 0 0.5em 0 1em;
}
p {
  margin: 0;
  padding: 0;
}
p.indent {
  text-indent: 1em;
}
p.blank {
  min-width: 1em;
}
ruby rt {
  font-size: ${rubySize}em;
}
.em-dot {
  -webkit-text-emphasis-style: $boutenCssVal;
  text-emphasis-style: $boutenCssVal;
  -webkit-text-emphasis-position: over right;
  text-emphasis-position: over right;
}
.tcy {
  -webkit-text-combine: horizontal;
  text-combine-upright: all;
}
.dash {
  white-space: nowrap;
  letter-spacing: -0.18em;
  margin-bottom: 0.18em;
  margin-inline-end: 0.18em;
}
.ellipsis {
  white-space: nowrap;
}
.upright {
  -webkit-text-orientation: upright;
  text-orientation: upright;
}
.manual-break {
  break-before: page;
  page-break-before: always;
}
.colophon {
  margin: 2em 1.5em;
  font-size: 0.9em;
}
.col-title {
  font-size: 1.15em;
  font-weight: bold;
  margin-left: 1em;
}
.col-item {
  margin-left: 0.5em;
}
.col-note {
  margin-left: 1em;
  font-size: 0.85em;
}
hr {
  border: none;
  border-left: 1px solid #888;
  margin: 0 1.2em;
}
"@

    $manifestSb = New-Object System.Text.StringBuilder
    $spineSb    = New-Object System.Text.StringBuilder
    $navLiSb    = New-Object System.Text.StringBuilder
    $ncxSb      = New-Object System.Text.StringBuilder
    $playOrder  = 1
    $coverMeta  = ""

    [void]$manifestSb.AppendLine('    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav" />')
    [void]$manifestSb.AppendLine('    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml" />')
    [void]$manifestSb.AppendLine('    <item id="css" href="style.css" media-type="text/css" />')

    $zip = [System.IO.Compression.ZipFile]::Open($outPath, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        Add-ZipTextEntry $zip "mimetype" "application/epub+zip" ([System.IO.Compression.CompressionLevel]::NoCompression)

        $containerXml = @"
<?xml version="1.0" encoding="UTF-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml" />
  </rootfiles>
</container>
"@
        Add-ZipTextEntry $zip "META-INF/container.xml" $containerXml ([System.IO.Compression.CompressionLevel]::Optimal)
        Add-ZipTextEntry $zip "OEBPS/style.css" $epubCss ([System.IO.Compression.CompressionLevel]::Optimal)

        if ($coverPath -and (Test-Path -LiteralPath $coverPath)) {
            $cExt = [System.IO.Path]::GetExtension($coverPath).ToLowerInvariant()
            $cName = "cover$cExt"
            $cMime = Get-ImageMime $coverPath
            Add-ZipFileEntry $zip "OEBPS/$cName" $coverPath
            [void]$manifestSb.AppendLine("    <item id=`"cover-image`" href=`"$cName`" media-type=`"$cMime`" properties=`"cover-image`" />")
            [void]$manifestSb.AppendLine('    <item id="coverpage" href="cover.xhtml" media-type="application/xhtml+xml" />')
            [void]$spineSb.AppendLine('    <itemref idref="coverpage" />')
            $coverMeta = "    <meta name=`"cover`" content=`"cover-image`" />`n"

            $coverXhtml = @"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="ja" lang="ja">
<head>
  <meta charset="UTF-8" />
  <title>$escTitle</title>
  <link rel="stylesheet" type="text/css" href="style.css" />
</head>
<body class="cover-wrap">
  <img src="$cName" alt="$escTitle" />
</body>
</html>
"@
            Add-ZipTextEntry $zip "OEBPS/cover.xhtml" $coverXhtml ([System.IO.Compression.CompressionLevel]::Optimal)
        }

        if ($addTitlePg) {
            $authorHtml = if ($escAuthor -ne "") { "<p class=`"author`">$escAuthor</p>" } else { "" }
            $titleXhtml = @"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="ja" lang="ja">
<head>
  <meta charset="UTF-8" />
  <title>$escTitle</title>
  <link rel="stylesheet" type="text/css" href="style.css" />
</head>
<body>
  <div class="title-page">
    <h1>$fmtTitle</h1>
    $authorHtml
  </div>
</body>
</html>
"@
            Add-ZipTextEntry $zip "OEBPS/title.xhtml" $titleXhtml ([System.IO.Compression.CompressionLevel]::Optimal)
            [void]$manifestSb.AppendLine('    <item id="titlepage" href="title.xhtml" media-type="application/xhtml+xml" />')
            [void]$spineSb.AppendLine('    <itemref idref="titlepage" />')
            [void]$navLiSb.AppendLine("      <li><a href=`"title.xhtml`">$escTitle</a></li>")
            [void]$ncxSb.AppendLine("    <navPoint id=`"np$playOrder`" playOrder=`"$playOrder`"><navLabel><text>$escTitle</text></navLabel><content src=`"title.xhtml`" /></navPoint>")
            $playOrder++
        }

        for ($i = 0; $i -lt $novel.Chapters.Count; $i++) {
            $ch = $novel.Chapters[$i]
            $idxStr = ($i + 1).ToString("000")
            $fileName = "ch$idxStr.xhtml"
            $itemId = "ch$idxStr"
            $chLabelRaw = if ($ch.Title -ne "") { $ch.Title } else { $novel.Title }
            $chLabelEsc = Xml-Escape $chLabelRaw
            $h2Html = if ($ch.Title -ne "") { "<h2 class=`"chap-title`">" + (Convert-NovelInline $ch.Title) + "</h2>`n" } else { "" }

            $chXhtml = @"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="ja" lang="ja">
<head>
  <meta charset="UTF-8" />
  <title>$chLabelEsc</title>
  <link rel="stylesheet" type="text/css" href="style.css" />
</head>
<body>
$h2Html$($ch.Body)
</body>
</html>
"@
            Add-ZipTextEntry $zip "OEBPS/$fileName" $chXhtml ([System.IO.Compression.CompressionLevel]::Optimal)
            [void]$manifestSb.AppendLine("    <item id=`"$itemId`" href=`"$fileName`" media-type=`"application/xhtml+xml`" />")
            [void]$spineSb.AppendLine("    <itemref idref=`"$itemId`" />")
            [void]$navLiSb.AppendLine("      <li><a href=`"$fileName`">$chLabelEsc</a></li>")
            [void]$ncxSb.AppendLine("    <navPoint id=`"np$playOrder`" playOrder=`"$playOrder`"><navLabel><text>$chLabelEsc</text></navLabel><content src=`"$fileName`" /></navPoint>")
            $playOrder++
        }

        if ($addColophon) {
            $colInner = Build-ColophonInnerHtml $fmtTitle
            $colXhtml = @"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="ja" lang="ja">
<head>
  <meta charset="UTF-8" />
  <title>Colophon</title>
  <link rel="stylesheet" type="text/css" href="style.css" />
</head>
<body>
$colInner
</body>
</html>
"@
            Add-ZipTextEntry $zip "OEBPS/colophon.xhtml" $colXhtml ([System.IO.Compression.CompressionLevel]::Optimal)
            [void]$manifestSb.AppendLine('    <item id="colophon" href="colophon.xhtml" media-type="application/xhtml+xml" />')
            [void]$spineSb.AppendLine('    <itemref idref="colophon" />')
        }

        $navXhtml = @"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" xml:lang="ja" lang="ja">
<head>
  <meta charset="UTF-8" />
  <title>TOC</title>
  <link rel="stylesheet" type="text/css" href="style.css" />
</head>
<body>
  <nav epub:type="toc" id="toc">
    <h1>TOC</h1>
    <ol>
$($navLiSb.ToString())    </ol>
  </nav>
</body>
</html>
"@
        Add-ZipTextEntry $zip "OEBPS/nav.xhtml" $navXhtml ([System.IO.Compression.CompressionLevel]::Optimal)

        $tocNcx = @"
<?xml version="1.0" encoding="UTF-8"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
  <head>
    <meta name="dtb:uid" content="$bookId" />
    <meta name="dtb:depth" content="1" />
    <meta name="dtb:totalPageCount" content="0" />
    <meta name="dtb:maxPageNumber" content="0" />
  </head>
  <docTitle><text>$escTitle</text></docTitle>
  <navMap>
$($ncxSb.ToString())  </navMap>
</ncx>
"@
        Add-ZipTextEntry $zip "OEBPS/toc.ncx" $tocNcx ([System.IO.Compression.CompressionLevel]::Optimal)

        $creatorMeta = if ($escAuthor -ne "") { "    <dc:creator>$escAuthor</dc:creator>`n" } else { "" }
        $contentOpf = @"
<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="pub-id" xml:lang="ja">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:identifier id="pub-id">$bookId</dc:identifier>
    <dc:title>$escTitle</dc:title>
$creatorMeta    <dc:language>ja</dc:language>
    <meta property="dcterms:modified">$modTime</meta>
    <meta name="primary-writing-mode" content="vertical-rl" />
$coverMeta  </metadata>
  <manifest>
$($manifestSb.ToString())  </manifest>
  <spine toc="ncx" page-progression-direction="rtl">
$($spineSb.ToString())  </spine>
</package>
"@
        Add-ZipTextEntry $zip "OEBPS/content.opf" $contentOpf ([System.IO.Compression.CompressionLevel]::Optimal)
    } finally {
        $zip.Dispose()
    }
}

# ============================================================================
# Calibre Converter (AZW3 / KFX / MOBI) with Auto-Skip
# ============================================================================
function Convert-WithCalibre([string]$epubPath, [string]$baseName, [string]$ext, [string]$label) {
    $guid = [guid]::NewGuid().ToString("N")
    $tmpOut = Join-Path $env:TEMP "novel_tmp_${guid}.$ext"
    $tmpLog = Join-Path $env:TEMP "novel_cal_out_${guid}.log"
    $tmpErr = Join-Path $env:TEMP "novel_cal_err_${guid}.log"
    try {
        $proc = Start-Process -FilePath $calibreExe -ArgumentList @("`"$epubPath`"", "`"$tmpOut`"") -Wait -PassThru -WindowStyle Hidden -RedirectStandardOutput $tmpLog -RedirectStandardError $tmpErr
        if ($proc.ExitCode -eq 0 -and (Test-Path -LiteralPath $tmpOut) -and ((Get-Item -LiteralPath $tmpOut).Length -gt 0)) {
            $dstDir = Join-Path $OutRoot $ext
            if (-not (Test-Path -LiteralPath $dstDir)) { New-Item -ItemType Directory -Path $dstDir -Force | Out-Null }
            Move-Item -LiteralPath $tmpOut -Destination (Join-Path $dstDir "$baseName.$ext") -Force
            Write-Host "  [OK] $label : output\$ext\$baseName.$ext"
        } else {
            Write-Host "  [Warning] $label skipped (conversion failed or plugin missing)."
        }
    } catch {
        Write-Host "  [Warning] $label skipped ($($_.Exception.Message))."
    } finally {
        Remove-Item -LiteralPath $tmpOut, $tmpLog, $tmpErr -Force -ErrorAction SilentlyContinue
    }
}

# ============================================================================
# Shared HTML Builder (for Vertical PDF and Standalone HTML)
# ============================================================================
function Build-VerticalHtmlDocument($novel, [string]$coverPath, [int]$wMm, [int]$hMm, [int]$mgMm, [int]$fsPt, [bool]$forStandaloneHtml) {
    $escTitle = Xml-Escape $novel.Title
    $fmtTitle = Convert-NovelInline $novel.Title
    $escAuthor = Xml-Escape $authorName
    $cssTitleSafe = $novel.Title.Replace('\', '\\').Replace('"', '\"')
    $chapBreakCss = if ($chapBreak) { "break-before: page; page-break-before: always;" } else { "" }

    $mgTop = $mgMm
    $mgBot = $mgMm
    $pageMarginRules = ""
    if (-not $forStandaloneHtml) {
        if ($pdfPageNum -in @("bottom-center", "bottom-left", "bottom-right", "top-center")) {
            $pageMarginRules += "  @$pdfPageNum { content: counter(page); writing-mode: horizontal-tb; -webkit-writing-mode: horizontal-tb; direction: ltr; text-orientation: mixed; vertical-align: middle; font-size: 7.5pt; color: $themeMuted; font-family: $pdfFontFamily; }`n"
            if ($pdfPageNum.StartsWith("bottom-")) {
                $mgBot = [Math]::Max($mgMm + 2, 8)
            } elseif ($pdfPageNum -eq "top-center") {
                $mgTop = [Math]::Max($mgMm + 2, 8)
            }
        }
        if ($pdfRunHeader) {
            $hdrPos = if ($pdfPageNum -eq "top-center") { "top-right" } else { "top-center" }
            $pageMarginRules += "  @$hdrPos { content: `"$cssTitleSafe`"; writing-mode: horizontal-tb; -webkit-writing-mode: horizontal-tb; direction: ltr; text-orientation: mixed; vertical-align: middle; font-size: 7pt; color: $themeMuted; font-family: $pdfFontFamily; }`n"
            $mgTop = [Math]::Max($mgMm + 2, 8)
        }
    }

    $bodySb = New-Object System.Text.StringBuilder
    $hasFrontPage = $false

    if ($coverPath -and (Test-Path -LiteralPath $coverPath)) {
        $hasFrontPage = $true
        $cMime = Get-ImageMime $coverPath
        $b64 = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($coverPath))
        [void]$bodySb.AppendLine("<section class=`"cover-page`"><img src=`"data:$cMime;base64,$b64`" alt=`"$escTitle`" /></section>")
    }

    if ($addTitlePg) {
        $hasFrontPage = $true
        $authorHtml = if ($escAuthor -ne "") { "<p class=`"author`">$escAuthor</p>" } else { "" }
        [void]$bodySb.AppendLine("<section class=`"title-page`"><h1>$fmtTitle</h1>$authorHtml</section>")
    }

    if ($addPdfToc -and $novel.Chapters.Count -gt 1) {
        $hasFrontPage = $true
        $tocHeading = [string][char]0x76EE + [string][char]0x6B21
        [void]$bodySb.AppendLine("<section class=`"toc-page`"><h2>$tocHeading</h2><ol>")
        for ($i = 0; $i -lt $novel.Chapters.Count; $i++) {
            $ch = $novel.Chapters[$i]
            $lbl = if ($ch.Title -ne "") { Convert-NovelInline $ch.Title } else { "Chapter " + ($i + 1) }
            $cid = "chap-" + ($i + 1)
            [void]$bodySb.AppendLine("  <li><a href=`"#$cid`">$lbl</a></li>")
        }
        [void]$bodySb.AppendLine("</ol></section>")
    }

    for ($i = 0; $i -lt $novel.Chapters.Count; $i++) {
        $ch = $novel.Chapters[$i]
        $cid = "chap-" + ($i + 1)
        $secClass = if ($i -eq 0 -and (-not $hasFrontPage)) { "chapter first-chap" } else { "chapter" }
        [void]$bodySb.AppendLine("<section id=`"$cid`" class=`"$secClass`">")
        if ($ch.Title -ne "") {
            $h2 = Convert-NovelInline $ch.Title
            [void]$bodySb.AppendLine("<h2 class=`"chap-title`">$h2</h2>")
        }
        [void]$bodySb.AppendLine($ch.Body)
        [void]$bodySb.AppendLine("</section>")
    }

    if ($addColophon) {
        $colInner = Build-ColophonInnerHtml $fmtTitle
        [void]$bodySb.AppendLine("<section class=`"colophon-page`">$colInner</section>")
    }

    $standaloneExtraCss = if ($forStandaloneHtml) {
        "body { padding: 24px 32px; max-height: 92vh; box-sizing: border-box; }"
    } else {
        ""
    }

    return @"
<!DOCTYPE html>
<html lang="ja">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>$escTitle</title>
<style>
@page {
  size: ${wMm}mm ${hMm}mm;
  margin: ${mgTop}mm ${mgMm}mm ${mgBot}mm ${mgMm}mm;
  background-color: $themeBg;
$pageMarginRules}
@page coverpage {
  margin: 0;
  @bottom-center { content: none; }
  @bottom-left { content: none; }
  @bottom-right { content: none; }
  @top-center { content: none; }
  @top-right { content: none; }
}
@page frontpage {
  @bottom-center { content: none; }
  @bottom-left { content: none; }
  @bottom-right { content: none; }
  @top-center { content: none; }
  @top-right { content: none; }
}
html {
  writing-mode: vertical-rl;
  -webkit-writing-mode: vertical-rl;
  text-orientation: mixed;
  line-break: strict;
  hanging-punctuation: allow-end;
  background-color: $themeBg;
  -webkit-print-color-adjust: exact;
  print-color-adjust: exact;
}
body {
  margin: 0;
  padding: 0;
  font-family: $pdfFontFamily;
  font-size: ${fsPt}pt;
  line-height: $lineHeight;
  color: $themeFg;
  background-color: $themeBg;
  text-align: justify;
  font-feature-settings: "pkna" 0;
}
$standaloneExtraCss
.cover-page {
  page: coverpage;
  break-after: page;
  page-break-after: always;
  width: 100%;
  height: 100%;
  display: flex;
  align-items: center;
  justify-content: center;
}
.cover-page img {
  max-width: 100%;
  max-height: 100%;
  object-fit: contain;
}
.title-page {
  page: frontpage;
  break-after: page;
  page-break-after: always;
  padding: 2em 1.5em;
}
.title-page h1 {
  font-size: 1.5em;
  font-weight: bold;
  margin: 0 0 0 1.2em;
}
.title-page .author {
  font-size: 1.0em;
  margin-top: 2.5em;
}
.toc-page {
  page: frontpage;
  break-after: page;
  page-break-after: always;
  padding: 1em 1em;
}
.toc-page h2 {
  font-size: 1.2em;
  margin: 0 0 0 1.2em;
}
.toc-page ol {
  list-style: none;
  padding: 0;
  margin: 0;
}
.toc-page li {
  margin-left: 0.6em;
}
.toc-page a {
  color: $themeFg;
  text-decoration: none;
}
.chapter {
  $chapBreakCss
}
.chapter.first-chap {
  break-before: auto;
  page-break-before: auto;
}
h2.chap-title {
  font-size: 1.25em;
  font-weight: bold;
  margin: 0 1em 0 1.5em;
}
h3 {
  font-size: 1.05em;
  font-weight: bold;
  margin: 0 0.5em 0 1em;
}
p {
  margin: 0;
  padding: 0;
}
p.indent {
  text-indent: 1em;
}
p.blank {
  min-width: 1em;
}
ruby rt {
  font-size: ${rubySize}em;
}
.em-dot {
  -webkit-text-emphasis-style: $boutenCssVal;
  text-emphasis-style: $boutenCssVal;
  -webkit-text-emphasis-position: over right;
  text-emphasis-position: over right;
}
.tcy {
  -webkit-text-combine: horizontal;
  text-combine-upright: all;
}
.dash {
  white-space: nowrap;
  letter-spacing: -0.18em;
  margin-bottom: 0.18em;
  margin-inline-end: 0.18em;
}
.ellipsis {
  white-space: nowrap;
}
.upright {
  -webkit-text-orientation: upright;
  text-orientation: upright;
}
.manual-break {
  break-before: page;
  page-break-before: always;
}
.colophon-page {
  page: frontpage;
  break-before: page;
  page-break-before: always;
  padding: 2em 1.5em;
}
.colophon {
  font-size: 0.9em;
}
.col-title {
  font-size: 1.15em;
  font-weight: bold;
  margin-left: 1em;
}
.col-item {
  margin-left: 0.5em;
}
.col-note {
  margin-left: 1em;
  font-size: 0.85em;
  color: $themeMuted;
}
hr {
  border: none;
  border-left: 1px solid $themeMuted;
  margin: 0 1.2em;
}
</style>
</head>
<body>
$($bodySb.ToString())
</body>
</html>
"@
}

# ============================================================================
# Vertical PDF Generator (via Microsoft Edge, Clean Silent Logs)
# ============================================================================
function Build-VerticalPdf($novel, [string]$coverPath, [string]$baseName, [string]$label, [int]$wMm, [int]$hMm, [int]$baseMargin, [int]$baseFont) {
    $fs = $baseFont + $fontOffset
    if ($fs -lt 6) { $fs = 6 }
    if ($forceFont -ne "") { $fs = To-Int $forceFont $fs }

    $mg = $baseMargin + $marginOff
    if ($mg -lt 2) { $mg = 2 }
    if ($forceMargin -ne "") { $mg = To-Int $forceMargin $mg }

    $guid = [guid]::NewGuid().ToString("N")
    $tmpHtml = Join-Path $env:TEMP "novel_${guid}.html"
    $tmpPdf  = Join-Path $env:TEMP "novel_${guid}.pdf"
    $tmpProf = Join-Path $env:TEMP "novel_edge_${guid}"
    $tmpOut  = Join-Path $env:TEMP "novel_edge_out_${guid}.log"
    $tmpErr  = Join-Path $env:TEMP "novel_edge_err_${guid}.log"

    $fullHtml = Build-VerticalHtmlDocument $novel $coverPath $wMm $hMm $mg $fs $false
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($tmpHtml, $fullHtml, $utf8NoBom)

    try {
        $uri = (New-Object System.Uri($tmpHtml)).AbsoluteUri
        $argList = @(
            "--headless=new",
            "--disable-gpu",
            "--no-first-run",
            "--no-default-browser-check",
            "--no-pdf-header-footer",
            "--user-data-dir=`"$tmpProf`"",
            "--print-to-pdf=`"$tmpPdf`"",
            "`"$uri`""
        )
        $proc = Start-Process -FilePath $edgeExe -ArgumentList $argList -Wait -PassThru -WindowStyle Hidden -RedirectStandardOutput $tmpOut -RedirectStandardError $tmpErr
        if (Test-Path -LiteralPath $tmpPdf) {
            $outDir = Join-Path $OutRoot "pdf_tate_$label"
            if (-not (Test-Path -LiteralPath $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
            $outPdf = Join-Path $outDir "${baseName}_tate_${label}.pdf"
            Move-Item -LiteralPath $tmpPdf -Destination $outPdf -Force
            Write-Host "  [OK] PDF  ($label ${fs}pt m:${mg}mm): output\pdf_tate_$label\${baseName}_tate_${label}.pdf"
        } else {
            Write-Host "  [Warning] PDF ($label) skipped (Edge print failed)."
        }
    } catch {
        Write-Host "  [Warning] PDF ($label) skipped ($($_.Exception.Message))."
    } finally {
        Remove-Item -LiteralPath $tmpHtml, $tmpPdf, $tmpOut, $tmpErr -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $tmpProf -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# ============================================================================
# Job Execution for One Book Object
# ============================================================================
function Export-Book($novel, [string]$baseName, [string]$coverPath) {
    if ($coverPath) {
        Write-Host "  [Info] Cover image: $(Split-Path -Leaf $coverPath)"
    }

    $needEpub = ($doEpub -or $doAzw3 -or $doKfx -or $doMobi)
    $epubPath = $null
    $tmpEpub  = $null

    if ($needEpub) {
        if ($doEpub) {
            $epubPath = Join-Path (Join-Path $OutRoot "epub") "$baseName.epub"
        } else {
            $tmpEpub = Join-Path $env:TEMP ("novel_tmp_" + [guid]::NewGuid().ToString("N") + ".epub")
            $epubPath = $tmpEpub
        }
        try {
            Build-VerticalEpub $novel $epubPath $coverPath
            if ($doEpub) {
                Write-Host "  [OK] EPUB : output\epub\$baseName.epub"
            }
        } catch {
            Write-Host "  [Warning] EPUB failed: $($_.Exception.Message)"
            $epubPath = $null
        }
    }

    if ($epubPath -and (Test-Path -LiteralPath $epubPath)) {
        if ($doAzw3) { Convert-WithCalibre $epubPath $baseName "azw3" "AZW3" }
        if ($doKfx)  { Convert-WithCalibre $epubPath $baseName "kfx"  "KFX " }
        if ($doMobi) { Convert-WithCalibre $epubPath $baseName "mobi" "MOBI" }
    } elseif ($doAzw3 -or $doKfx -or $doMobi) {
        Write-Host "  [Warning] AZW3 / KFX / MOBI skipped because EPUB step failed."
    }

    if ($tmpEpub) { Remove-Item -LiteralPath $tmpEpub -Force -ErrorAction SilentlyContinue }

    if ($doHtml) {
        $htmlDir = Join-Path $OutRoot "html"
        if (-not (Test-Path -LiteralPath $htmlDir)) { New-Item -ItemType Directory -Path $htmlDir -Force | Out-Null }
        $htmlOut = Join-Path $htmlDir "$baseName.html"
        $htmlDoc = Build-VerticalHtmlDocument $novel $coverPath 105 148 10 11 $true
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($htmlOut, $htmlDoc, $utf8NoBom)
        Write-Host "  [OK] HTML : output\html\$baseName.html"
    }

    if ($doPdf6)       { Build-VerticalPdf $novel $coverPath $baseName "6inch"        90       120      6        9 }
    if ($doPdf7)       { Build-VerticalPdf $novel $coverPath $baseName "7inch"        106      141      7        10 }
    if ($doPdf8)       { Build-VerticalPdf $novel $coverPath $baseName "8inch"        122      162      8        11 }
    if ($doPdf10)      { Build-VerticalPdf $novel $coverPath $baseName "10inch"       155      207      11       12 }
    if ($doPdfPhone)   { Build-VerticalPdf $novel $coverPath $baseName "phone"        68       148      4        9 }
    if ($doPdfBunko)   { Build-VerticalPdf $novel $coverPath $baseName "bunko_A6"     105      148      10       9 }
    if ($doPdfShinsho) { Build-VerticalPdf $novel $coverPath $baseName "shinsho"      103      182      10       9 }
    if ($doPdfA5)      { Build-VerticalPdf $novel $coverPath $baseName "A5"           148      210      12       11 }
    if ($doPdfCustom)  { Build-VerticalPdf $novel $coverPath $baseName $customLabel   $customW $customH $customM $customF }
}

# ============================================================================
# Main Execution (Single-File Mode vs Merge-Into-One-Book Mode)
# ============================================================================
if ($mergeMode) {
    $bookName = if ($mergedTitle -ne "") { $mergedTitle } else { Split-Path -Leaf $ScriptDir }
    $safeBase = ($bookName -replace '[\\/:*?"<>|]', '_')
    Write-Host "Merging $($inputs.Count) files into one book: $bookName"

    $allChapters = New-Object System.Collections.Generic.List[object]
    foreach ($fi in $inputs) {
        $fBase = [System.IO.Path]::GetFileNameWithoutExtension($fi.Name)
        $rawText = Read-TextAuto $fi.FullName
        $parsed = Parse-Novel $rawText $fBase
        foreach ($ch in $parsed.Chapters) {
            if ($ch.Title -eq "") { $ch.Title = $parsed.Title }
            $allChapters.Add($ch)
        }
        Write-Host "  + Added: $($fi.Name)"
    }

    $mergedNovel = [PSCustomObject]@{
        Title    = $bookName
        Chapters = $allChapters
    }
    $coverPath = Find-CoverImage $ScriptDir $safeBase
    Export-Book $mergedNovel $safeBase $coverPath
    Write-Host ""
} else {
    foreach ($fi in $inputs) {
        $baseName = [System.IO.Path]::GetFileNameWithoutExtension($fi.Name)
        Write-Host "Converting: $($fi.Name)"

        $rawText = Read-TextAuto $fi.FullName
        $novel = Parse-Novel $rawText $baseName
        $coverPath = Find-CoverImage $fi.DirectoryName $baseName
        Export-Book $novel $baseName $coverPath
        Write-Host ""
    }
}

Write-Host "========================================================"
Write-Host " All finished! -> $OutRoot"
Write-Host "========================================================"
