# Katman 2a hub modelini indirir (Adım 9'da doldurulacak).
# Model dosyaları repoya girmez; GitHub Releases veya Ollama üzerinden alınır.
$ErrorActionPreference = 'Stop'

$modelDir = Join-Path $PSScriptRoot '..\apps\hub\models'
New-Item -ItemType Directory -Force -Path $modelDir | Out-Null

if (Get-Command ollama -ErrorAction SilentlyContinue) {
    Write-Host 'Ollama bulundu. Gemma modeli çekiliyor...'
    ollama pull gemma3:1b
} else {
    Write-Host 'Ollama bulunamadı. Hub modeli olmadan da tüm Faz 1 akışları Katman 1 şablonlarıyla çalışır.'
    Write-Host 'Kurulum: https://ollama.com'
}
