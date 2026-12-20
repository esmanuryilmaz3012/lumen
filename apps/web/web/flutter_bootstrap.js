{{flutter_js}}
{{flutter_build_config}}

// Flutter'ın kendi service worker'ı (flutter_service_worker.js) 3.50'de
// önbellek tutmuyor ve kendini kaldırıyor; aynı kapsamda bizimkini de
// silerdi. Bu yüzden serviceWorkerSettings verilmez; çevrimdışı önbelleği
// lumen_sw.js sağlar (ADR-030).
_flutter.loader.load();

if ('serviceWorker' in navigator && window.isSecureContext) {
  navigator.serviceWorker.register('lumen_sw.js').catch((e) => {
    // Uygulama bunu okuyup "çevrimdışı önbellek kurulamadı" gösterir.
    window.lumenSwError = String(e);
    console.warn('Lumen service worker kaydedilemedi:', e);
  });
}
