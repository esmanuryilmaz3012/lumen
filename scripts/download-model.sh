#!/usr/bin/env sh
# Katman 2a hub modelini indirir (Adım 9'da doldurulacak).
# Model dosyaları repoya girmez; GitHub Releases veya Ollama üzerinden alınır.
set -eu

model_dir="$(dirname "$0")/../apps/hub/models"
mkdir -p "$model_dir"

if command -v ollama >/dev/null 2>&1; then
  echo "Ollama bulundu. Gemma modeli çekiliyor..."
  ollama pull gemma3:1b
else
  echo "Ollama bulunamadı. Hub modeli olmadan da tüm Faz 1 akışları Katman 1 şablonlarıyla çalışır."
  echo "Kurulum: https://ollama.com"
fi
