import 'dart:io';

/// Hub veri klasörünün düzeni.
///
/// ```
/// keystore.json      şifreli sırlar (parola ile açılır)
/// hub.json           açık bilgiler: hub id, okul adı, CA geçerliliği
/// state.enc          şifreli hub durumu
/// pki/ca.pem         CA sertifikası (açık; cihazlara dağıtılır)
/// pki/server.pem     sunucu sertifikası (açık)
/// pki/server.json    sunucu sertifikasının yenileme bilgisi
/// events/<sınıf>.log şifreli olay günlükleri
/// ```
class HubPaths {
  HubPaths(this.root);

  /// İşletim sistemine göre varsayılan klasör.
  factory HubPaths.platformDefault() {
    final env = Platform.environment;
    final String path;
    if (Platform.isWindows) {
      path = '${env['LOCALAPPDATA'] ?? env['USERPROFILE']}\\LumenHub';
    } else if (Platform.isMacOS) {
      path = '${env['HOME']}/Library/Application Support/LumenHub';
    } else {
      final xdg = env['XDG_DATA_HOME'];
      path = xdg != null && xdg.isNotEmpty
          ? '$xdg/lumen-hub'
          : '${env['HOME']}/.local/share/lumen-hub';
    }
    return HubPaths(Directory(path));
  }

  final Directory root;

  String _p(String relative) => '${root.path}${Platform.pathSeparator}'
      '${relative.replaceAll('/', Platform.pathSeparator)}';

  File get keystore => File(_p('keystore.json'));
  File get hubInfo => File(_p('hub.json'));
  File get state => File(_p('state.enc'));
  File get caPem => File(_p('pki/ca.pem'));
  File get serverPem => File(_p('pki/server.pem'));
  File get serverMeta => File(_p('pki/server.json'));
  Directory get events => Directory(_p('events'));

  /// Kurulum tamamlanmış mı? Anahtar deposu kurulumda en son yazılır.
  bool get isSetUp => keystore.existsSync();
}
