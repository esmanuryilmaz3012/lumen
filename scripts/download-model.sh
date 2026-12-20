#!/usr/bin/env sh
# Katman 2a hub modelini Ollama ile indirir (ADR-005, ADR-043).
#
# Kullanım: scripts/download-model.sh [model]   (varsayılan: gemma3:4b)
#
# Model dosyaları Ollama'nın kendi klasörüne (~/.ollama) iner; repoya hiçbir
# şey yazılmaz. Model olmadan da hub'daki tüm yapay zeka görevleri Katman 1
# şablonlarıyla çalışır.
set -eu

model="${1:-gemma3:4b}"

if ! command -v ollama >/dev/null 2>&1; then
  echo "Ollama bulunamadı; hiçbir şey indirilmedi."
  echo "Hub modeli isteğe bağlıdır: model olmadan yapay zeka görevleri şablonlarla çalışır."
  echo "Kurmak için: https://ollama.com/download"
  exit 0
fi

echo "Ollama bulundu. Model çekiliyor: $model"
ollama pull "$model"
echo
echo "Hazır. Hub'ı yerel modelle başlatmak için:"
echo "  dart run apps/hub/bin/lumen_hub.dart serve --ai-model $model"
echo "Ollama çalışmıyorsa önce: ollama serve"
