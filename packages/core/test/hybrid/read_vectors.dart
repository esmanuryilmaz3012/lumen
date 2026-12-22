// VM tarafı: risk vektörlerini okuyup tarayıcı testine iletir.
import 'dart:io';

/// `channel` bir StreamChannel'dır; paket bağımlılığı eklememek için dinamik.
void hybridMain(dynamic channel) {
  channel.sink.add(File('test/vectors/risk_vectors.json').readAsStringSync());
  channel.sink.close();
}
