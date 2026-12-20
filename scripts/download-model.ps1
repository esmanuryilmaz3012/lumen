# Katman 2a hub modelini Ollama ile indirir (ADR-005, ADR-043).
#
# Kullanım: scripts\download-model.ps1 [-Model gemma3:4b]
#
# Model dosyaları Ollama'nın kendi klasörüne iner; repoya hiçbir şey
# yazılmaz. Model olmadan da hub'daki tüm yapay zeka görevleri Katman 1
# şablonlarıyla çalışır.
param([string]$Model = 'gemma3:4b')
$ErrorActionPreference = 'Stop'

if (-not (Get-Command ollama -ErrorAction SilentlyContinue)) {
    Write-Host 'Ollama bulunamadı; hiçbir şey indirilmedi.'
    Write-Host 'Hub modeli isteğe bağlıdır: model olmadan yapay zeka görevleri şablonlarla çalışır.'
    Write-Host 'Kurmak için: https://ollama.com/download'
    exit 0
}

Write-Host "Ollama bulundu. Model çekiliyor: $Model"
ollama pull $Model
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host ''
Write-Host "Hazır. Hub'ı yerel modelle başlatmak için:"
Write-Host "  dart run apps/hub/bin/lumen_hub.dart serve --ai-model $Model"
Write-Host 'Ollama çalışmıyorsa önce: ollama serve'
