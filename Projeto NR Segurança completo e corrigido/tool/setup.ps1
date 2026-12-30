# NR Seguranca - setup inicial (Windows / PowerShell)
#
# Gera as pastas de plataforma (ios/, windows/, macos/) com `flutter create`,
# preservando lib/, assets/, pubspec.yaml, analysis_options.yaml e README.md
# (o flutter create sobrescreveria esses arquivos com os do template).
#
# Pode ser executado de qualquer diretorio: o script se localiza a partir da
# propria pasta tool/. Rode uma unica vez, na instalacao inicial - rodar de
# novo regenera as plataformas e pode sobrescrever customizacoes feitas nelas
# (assinatura, icones etc.).
#
# Se o PowerShell bloquear a execucao de scripts, rode:
#   powershell -ExecutionPolicy Bypass -File .\tool\setup.ps1
#
# Observacao: as mensagens deste script nao usam acentos de proposito, para
# nao quebrarem no Windows PowerShell 5.1 (que le arquivos sem BOM como ANSI).

$ErrorActionPreference = 'Stop'

# --- Localizar a raiz do projeto a partir deste script (tool/ -> raiz) -------
$ScriptDir = $PSScriptRoot
if (-not $ScriptDir) {
    $ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
}
$ProjectDir = Split-Path -Parent $ScriptDir
Set-Location $ProjectDir

# --- Verificar o Flutter ------------------------------------------------------
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    Write-Host "ERRO: o comando 'flutter' nao foi encontrado no PATH."
    Write-Host ""
    Write-Host "Instale o Flutter SDK e garanta que ele esteja no PATH:"
    Write-Host "  https://docs.flutter.dev/get-started/install"
    Write-Host ""
    Write-Host "Depois confira com 'flutter --version' e rode este script de novo."
    exit 1
}

# --- Backup dos arquivos que o flutter create sobrescreveria ------------------
$BackupDir = Join-Path ([System.IO.Path]::GetTempPath()) ("nr-seguranca-backup-" + [System.Guid]::NewGuid().ToString("N"))

try {
    New-Item -ItemType Directory -Path $BackupDir | Out-Null

    Write-Host "Projeto: $ProjectDir"
    Write-Host "Backup temporario em: $BackupDir"

    foreach ($item in @('lib', 'assets', 'pubspec.yaml', 'analysis_options.yaml', 'README.md')) {
        $src = Join-Path $ProjectDir $item
        if (Test-Path $src) {
            Copy-Item -Path $src -Destination $BackupDir -Recurse -Force
            Write-Host "  backup: $item"
        } else {
            Write-Host "  aviso: '$item' nao encontrado, pulando o backup dele."
        }
    }

    # --- Gerar as plataformas --------------------------------------------------
    Write-Host ""
    Write-Host "Gerando as plataformas (ios, windows, macos) com flutter create..."
    & flutter create --platforms=ios,windows,macos --project-name nr_seguranca --org br.com.luiz .
    if ($LASTEXITCODE -ne 0) {
        throw "flutter create falhou (codigo de saida $LASTEXITCODE)."
    }

    # --- Restaurar o backup por cima do template -------------------------------
    Write-Host ""
    Write-Host "Restaurando os arquivos originais por cima do template..."
    foreach ($item in @('lib', 'assets')) {
        $src = Join-Path $BackupDir $item
        if (Test-Path $src) {
            $dest = Join-Path $ProjectDir $item
            if (Test-Path $dest) {
                Remove-Item -Path $dest -Recurse -Force
            }
            Copy-Item -Path $src -Destination $ProjectDir -Recurse -Force
            Write-Host "  restaurado: $item/"
        }
    }
    foreach ($item in @('pubspec.yaml', 'analysis_options.yaml', 'README.md')) {
        $src = Join-Path $BackupDir $item
        if (Test-Path $src) {
            Copy-Item -Path $src -Destination (Join-Path $ProjectDir $item) -Force
            Write-Host "  restaurado: $item"
        }
    }

    # --- Dependencias -----------------------------------------------------------
    Write-Host ""
    Write-Host "Baixando as dependencias (flutter pub get)..."
    & flutter pub get
    if ($LASTEXITCODE -ne 0) {
        throw "flutter pub get falhou (codigo de saida $LASTEXITCODE)."
    }

    # Sucesso: o backup temporario ja nao e necessario.
    Remove-Item -Path $BackupDir -Recurse -Force

    Write-Host ""
    Write-Host "Setup concluido: plataformas geradas e arquivos originais preservados."
    Write-Host ""
    Write-Host "Proximos passos:"
    Write-Host "  1. flutter analyze          # o projeto nunca foi compilado; corrija o que apontar"
    Write-Host "  2. flutter devices          # veja onde da para rodar"
    Write-Host "  3. flutter run -d windows   # ou, num Mac: flutter run -d macos,"
    Write-Host "                              # ou flutter run com iPhone conectado/simulador"
    Write-Host "  4. Configure o feedUrl em lib/config.dart e hospede o monitor"
    Write-Host "     (server/README.md) para ativar os avisos de mudanca nas NRs seguidas."
    Write-Host "  5. Aplique o icone de assets/icon/app_icon.png (secao 6 do README.md)."
    Write-Host ""
    Write-Host "Detalhes completos, incluindo assinatura no iOS: README.md"
}
catch {
    # Nao apagar o backup: ele e a copia dos arquivos originais.
    Write-Host ""
    Write-Host "ERRO: o setup falhou no meio do caminho."
    Write-Host "Detalhe: $($_.Exception.Message)"
    Write-Host "O backup dos arquivos originais foi preservado em:"
    Write-Host "  $BackupDir"
    Write-Host "Para restaurar manualmente, copie de volta para a raiz do projeto:"
    Write-Host "  $ProjectDir"
    Write-Host "(lib/, assets/, pubspec.yaml, analysis_options.yaml e README.md,"
    Write-Host " conforme existirem no backup.)"
    exit 1
}
