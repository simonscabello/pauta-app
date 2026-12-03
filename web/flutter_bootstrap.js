// Bootstrap próprio para substituir o padrão gerado pelo Flutter.
//
// No Flutter 3.44, o template padrão passa `serviceWorkerSettings` ao loader.
// Quando já existe um service worker na raiz (como o `app-sw.js`), o loader
// registra o `flutter_service_worker.js` obsoleto, que se desregistra no
// activate e recarrega as abas — derrubando o nosso modo offline.
// Omitir `serviceWorkerSettings` desativa esse caminho por completo.
{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load();
