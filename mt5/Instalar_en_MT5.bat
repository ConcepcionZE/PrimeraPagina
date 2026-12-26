@echo off
rem Instala y compila el indicador "NY Session Breakout 5M" en MetaTrader 5.
rem Crea MQL5\Indicators\NY_Session_Breakout, copia ahi el .mq5 y lo compila con tu MetaEditor.
rem No usa internet, no pide permisos de administrador, no borra tus archivos y no abre operaciones.
title NY Session Breakout 5M - Instalador para MetaTrader 5
set "NYSB_BAT=%~f0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -Command "$partes=[regex]::Split([IO.File]::ReadAllText($env:NYSB_BAT,[Text.Encoding]::UTF8),'(?m)^#=== \w+ ===#\r?\n'); . ([scriptblock]::Create($partes[1]))"
echo.
pause
exit /b
#=== PROGRAMA ===#
$ErrorActionPreference = 'Stop'
$Nombre  = 'NY_Session_Breakout_5M'
$Carpeta = 'NY_Session_Breakout'

function Decir($texto, $color = 'Gray') { Write-Host $texto -ForegroundColor $color }

# MetaTrader escribe origin.txt y sus informes en UTF-16; el .mq5 va en UTF-8. Se reconoce cada caso.
function Leer($ruta) {
    $b = [IO.File]::ReadAllBytes($ruta)
    if ($b.Length -ge 2 -and ($b[1] -eq 0 -or ($b[0] -eq 0xFF -and $b[1] -eq 0xFE))) {
        $t = [Text.Encoding]::Unicode.GetString($b)
    } else {
        $t = [Text.Encoding]::UTF8.GetString($b)
        if ($t.Contains([string][char]0xFFFD)) { $t = [Text.Encoding]::Default.GetString($b) }
    }
    return $t.TrimStart([char]0xFEFF)
}

# Una carpeta de datos es de MT5 si tiene MQL5. origin.txt dice donde esta instalado ese MetaTrader;
# si no existe, es una instalacion portatil y el programa esta en la misma carpeta.
function Reconocer($datos) {
    try {
        if (-not [IO.Directory]::Exists([IO.Path]::Combine($datos, 'MQL5'))) { return }
        $origen = [IO.Path]::Combine($datos, 'origin.txt')
        $portatil = -not [IO.File]::Exists($origen)
        $programa = $datos
        if (-not $portatil) { $programa = (Leer $origen).Trim().TrimEnd('\') }
        $editor = [IO.Path]::Combine($programa, 'metaeditor64.exe')
        if (-not [IO.File]::Exists($editor)) { return }
        $abierto = $false
        try {
            $terminal = [IO.Path]::Combine($programa, 'terminal64.exe')
            $abierto = @(Get-Process -Name 'terminal64' -ErrorAction SilentlyContinue |
                         Where-Object { $_.Path -eq $terminal }).Count -gt 0
        } catch { }   # Solo sirve para ordenar la lista
        [pscustomobject]@{
            Datos = $datos; Programa = $programa; Editor = $editor; Portatil = $portatil; Abierto = $abierto
            Uso   = [IO.Directory]::GetLastWriteTimeUtc([IO.Path]::Combine($datos, 'logs'))
        }
    } catch { }   # Restos de un MetaTrader desinstalado o en un disco que ya no esta
}

function Elegir {
    $raiz = [IO.Path]::Combine($env:APPDATA, 'MetaQuotes', 'Terminal')
    $lista = @()
    if ([IO.Directory]::Exists($raiz)) {
        $lista = @([IO.Directory]::GetDirectories($raiz) | ForEach-Object { Reconocer $_ } |
                   Sort-Object -Property Abierto, Uso -Descending)
    }
    if ($lista.Count -eq 1) { return $lista[0] }
    if ($lista.Count -gt 1) {
        Decir 'Tienes varios MetaTrader 5. ¿En cuál lo instalo?' 'White'
        for ($i = 0; $i -lt $lista.Count; $i++) {
            $marca = ''
            if ($lista[$i].Abierto) { $marca = '   <- abierto ahora' }
            Decir ("  [{0}] {1}{2}" -f ($i + 1), $lista[$i].Programa, $marca)
        }
        while ($true) {
            $r = "$(Read-Host 'Escribe el número y pulsa Enter (solo Enter = 1)')".Trim()
            if ($r -eq '') { return $lista[0] }
            $n = 0
            if ([int]::TryParse($r, [ref]$n) -and $n -ge 1 -and $n -le $lista.Count) { return $lista[$n - 1] }
            Decir 'Ese número no está en la lista.' 'Yellow'
        }
    }
    Decir 'No encuentro MetaTrader 5 en este usuario de Windows.' 'Yellow'
    Decir 'Si lo tienes: en MT5 abre Archivo > Abrir carpeta de datos y copia la ruta de la barra de arriba.'
    while ($true) {
        $r = "$(Read-Host 'Pega aquí esa ruta (o solo Enter para salir)')".Trim().Trim('"').TrimEnd('\')
        if ($r -eq '') { return }
        $mt5 = Reconocer $r
        if ($mt5) { return $mt5 }
        Decir 'En esa carpeta no hay un MetaTrader 5 con MetaEditor.' 'Yellow'
    }
}

function Compilar($mt5, $mq5) {
    $ex5 = [IO.Path]::ChangeExtension($mq5, '.ex5')
    $log = [IO.Path]::ChangeExtension($mq5, '.log')
    $antes = [IO.File]::GetLastWriteTimeUtc($ex5)
    if ([IO.File]::Exists($log)) { [IO.File]::Delete($log) }
    $orden = '/compile:"{0}" /log' -f $mq5
    if ($mt5.Portatil) { $orden += ' /portable' }
    $proceso = Start-Process -FilePath $mt5.Editor -ArgumentList $orden -PassThru
    [void]$proceso.WaitForExit(120000)
    # Si MetaEditor ya estaba abierto, puede terminar el trabajo un poco despues
    $texto = ''; $cuenta = $null
    for ($i = 0; $i -lt 30 -and -not $cuenta; $i++) {
        if ($i -gt 0) { Start-Sleep -Milliseconds 500 }
        try { $texto = Leer $log } catch { continue }
        $cuenta = [regex]::Matches($texto, '(\d+)\s+error\S*\s*,\s*(\d+)\s+warning') | Select-Object -Last 1
    }
    $errores = -1; $avisos = 0
    if ($cuenta) { $errores = [int]$cuenta.Groups[1].Value; $avisos = [int]$cuenta.Groups[2].Value }
    # Sin informe legible, la prueba de que compiló es que el .ex5 sea nuevo
    $bien = [IO.File]::Exists($ex5) -and
            ($errores -eq 0 -or ($errores -lt 0 -and [IO.File]::GetLastWriteTimeUtc($ex5) -gt $antes))
    [pscustomobject]@{
        Bien = $bien; Errores = $errores; Avisos = $avisos
        # Sin la ruta, para que el informe no lleve tu nombre de usuario
        Informe = $texto.Replace([IO.Path]::GetDirectoryName($mq5) + [IO.Path]::DirectorySeparatorChar, '')
    }
}

try {
    Decir 'NY Session Breakout 5M - Instalador para MetaTrader 5' 'Cyan'
    Decir ''
    if ($partes.Count -gt 2 -and $partes[2].Trim() -ne '') {
        $codigo = $partes[2]
    } else {
        $junto = [IO.Path]::Combine([IO.Path]::GetDirectoryName($env:NYSB_BAT), "$Nombre.mq5")
        if (-not [IO.File]::Exists($junto)) { throw "Falta $Nombre.mq5: ponlo en la misma carpeta que este instalador." }
        $codigo = Leer $junto
    }
    $codigo = ($codigo.Trim([char]0xFEFF, [char]13, [char]10) -replace '\r?\n', "`r`n") + "`r`n"
    if ($codigo -notmatch 'int OnCalculate\(' -or -not $codigo.TrimEnd().EndsWith('-+')) {
        throw 'El archivo está incompleto. Descárgalo otra vez.'
    }

    $mt5 = Elegir
    if (-not $mt5) { Decir 'No se instaló nada.' 'Yellow'; return }
    Decir "MetaTrader: $($mt5.Programa)"

    $indicadores = [IO.Path]::Combine($mt5.Datos, 'MQL5', 'Indicators')
    $destino = [IO.Path]::Combine($indicadores, $Carpeta)
    $mq5 = [IO.Path]::Combine($destino, "$Nombre.mq5")
    [void][IO.Directory]::CreateDirectory($destino)
    if ([IO.File]::Exists($mq5) -and (Leer $mq5) -cne $codigo) {
        $copia = "$Nombre.mq5.$(Get-Date -Format 'yyyyMMdd-HHmmss').anterior"
        [IO.File]::Copy($mq5, [IO.Path]::Combine($destino, $copia))
        Decir "Había una versión distinta: la guardé como $copia"
    }
    [IO.File]::WriteAllText($mq5, $codigo, (New-Object Text.UTF8Encoding $true))
    Decir "Carpeta:    $destino"
    Decir 'Compilando con MetaEditor...'
    $r = Compilar $mt5 $mq5
    Decir ''

    if ($r.Bien) {
        $extra = ''
        if ($r.Avisos -gt 0) { $extra = " y $($r.Avisos) advertencias (no impiden usarlo)" }
        Decir "LISTO: compilado con 0 errores$extra." 'Green'
        Decir ''
        Decir 'Ahora, en MetaTrader 5:' 'White'
        Decir '  1. Abre un gráfico de M5.'
        Decir '  2. En el Navegador (Ctrl+N), clic derecho en Indicadores > Actualizar.'
        Decir "  3. Abre la carpeta $Carpeta y arrastra $Nombre al gráfico."
        if ([IO.File]::Exists([IO.Path]::Combine($indicadores, "$Nombre.mq5"))) {
            Decir ''
            Decir "Hay otra copia suelta en Indicators. Usa la de la carpeta $Carpeta." 'Yellow'
        }
    } elseif ($r.Errores -gt 0) {
        Decir "MetaEditor encontró errores ($($r.Errores)). El archivo quedó copiado, pero todavía no funciona:" 'Red'
        $r.Informe -split '\r?\n' | Where-Object { $_ -match '\(\d+,\d+\)\s*:\s*error' } | Select-Object -First 12 |
            ForEach-Object { Decir "  $_" }
        try {
            Set-Clipboard -Value $r.Informe
            Decir 'El informe completo ya está copiado: pégalo en el chat con Ctrl+V.' 'White'
        } catch { Decir "El informe completo está en $Nombre.log, dentro de esa carpeta." 'White' }
    } else {
        Decir 'El archivo ya está en su carpeta, pero MetaEditor no confirmó la compilación.' 'Yellow'
        Decir "Abro la carpeta: haz doble clic en $Nombre.mq5 y pulsa F7 en MetaEditor."
        Invoke-Item -LiteralPath $destino
    }
} catch {
    Decir "No se pudo completar: $($_.Exception.Message)" 'Red'
}
#=== INDICADOR ===#
