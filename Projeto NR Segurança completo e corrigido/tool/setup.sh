#!/usr/bin/env bash
# NR Segurança — setup inicial (macOS/Linux)
#
# Gera as pastas de plataforma (ios/, windows/, macos/) com `flutter create`,
# preservando lib/, assets/, pubspec.yaml, analysis_options.yaml e README.md
# (o flutter create sobrescreveria esses arquivos com os do template).
#
# Pode ser executado de qualquer diretório: o script se localiza a partir da
# própria pasta tool/. Rode uma única vez, na instalação inicial — rodar de
# novo regenera as plataformas e pode sobrescrever customizações feitas nelas
# (assinatura, ícones etc.).

set -e

# --- Localizar a raiz do projeto a partir deste script (tool/ -> raiz) -------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_DIR"

# --- Verificar o Flutter ------------------------------------------------------
if ! command -v flutter >/dev/null 2>&1; then
  echo "ERRO: o comando 'flutter' não foi encontrado no PATH." >&2
  echo "" >&2
  echo "Instale o Flutter SDK e garanta que ele esteja no PATH:" >&2
  echo "  https://docs.flutter.dev/get-started/install" >&2
  echo "" >&2
  echo "Depois confira com 'flutter --version' e rode este script de novo." >&2
  exit 1
fi

# --- Backup dos arquivos que o flutter create sobrescreveria ------------------
BACKUP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/nr-seguranca-backup.XXXXXX")"

# Se algo falhar daqui em diante, NÃO apagar o backup e dizer onde ele ficou.
on_error() {
  echo "" >&2
  echo "ERRO: o setup falhou no meio do caminho." >&2
  echo "O backup dos arquivos originais foi preservado em:" >&2
  echo "  $BACKUP_DIR" >&2
  echo "Para restaurar manualmente, copie de volta para a raiz do projeto:" >&2
  echo "  $PROJECT_DIR" >&2
  echo "(lib/, assets/, pubspec.yaml, analysis_options.yaml e README.md," >&2
  echo " conforme existirem no backup.)" >&2
}
trap on_error ERR

echo "Projeto: $PROJECT_DIR"
echo "Backup temporário em: $BACKUP_DIR"

for item in lib assets pubspec.yaml analysis_options.yaml README.md; do
  if [ -e "$PROJECT_DIR/$item" ]; then
    cp -R "$PROJECT_DIR/$item" "$BACKUP_DIR/"
    echo "  backup: $item"
  else
    echo "  aviso: '$item' não encontrado, pulando o backup dele."
  fi
done

# --- Gerar as plataformas ------------------------------------------------------
echo ""
echo "Gerando as plataformas (ios, windows, macos) com flutter create..."
flutter create --platforms=ios,windows,macos --project-name nr_seguranca --org br.com.luiz .

# --- Restaurar o backup por cima do template -----------------------------------
echo ""
echo "Restaurando os arquivos originais por cima do template..."
for item in lib assets; do
  if [ -e "$BACKUP_DIR/$item" ]; then
    rm -rf "$PROJECT_DIR/$item"
    cp -R "$BACKUP_DIR/$item" "$PROJECT_DIR/"
    echo "  restaurado: $item/"
  fi
done
for item in pubspec.yaml analysis_options.yaml README.md; do
  if [ -e "$BACKUP_DIR/$item" ]; then
    cp -f "$BACKUP_DIR/$item" "$PROJECT_DIR/$item"
    echo "  restaurado: $item"
  fi
done

# --- Dependências ---------------------------------------------------------------
echo ""
echo "Baixando as dependências (flutter pub get)..."
flutter pub get

# Sucesso: o backup temporário já não é necessário.
trap - ERR
rm -rf "$BACKUP_DIR"

echo ""
echo "Setup concluído: plataformas geradas e arquivos originais preservados."
echo ""
echo "Próximos passos:"
echo "  1. flutter analyze          # o projeto nunca foi compilado; corrija o que apontar"
echo "  2. flutter devices          # veja onde dá para rodar"
echo "  3. flutter run -d macos     # ou: flutter run -d windows (no Windows),"
echo "                              # ou flutter run com iPhone conectado/simulador (no Mac)"
echo "  4. Configure o feedUrl em lib/config.dart e hospede o monitor"
echo "     (server/README.md) para ativar os avisos de mudança nas NRs seguidas."
echo "  5. Aplique o ícone de assets/icon/app_icon.png (seção 6 do README.md)."
echo ""
echo "Detalhes completos, incluindo assinatura no iOS: README.md"
