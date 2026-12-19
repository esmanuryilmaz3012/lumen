import 'dart:convert';

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

import 'roster_test.dart' show sampleRoster;

void main() {
  late RosterSigner hub;
  late RosterVerifier device;
  late EventLog log;

  setUp(() async {
    hub = await RosterSigner.fromSeed(List<int>.generate(32, (i) => i));
    device = RosterVerifier(hub.publicKey);
    final w = EventWriter(deviceId: 'tablet', now: () => 1000);
    log = EventLog([
      w.create(EventTypes.attendance, {
        'studentId': 's1',
        'date': '2026-12-18',
        'status': 'absent',
      }),
      w.create(EventTypes.attendance, {
        'studentId': 's2',
        'date': '2026-12-18',
        'status': 'absent',
      }),
      w.create(EventTypes.meeting, {
        'studentId': 's1',
        'date': '2026-12-17',
        'note': 'gizli görüşme notu',
      }),
    ]);
  });

  Future<(VerifiedRoster, SignedSlice)> issue(String personId) async {
    final roster = sampleRoster();
    final rosterSlice = roster.sliceFor(personId);
    final verified = await device.verify(await hub.sign(rosterSlice));
    final slice = await hub.signSlice(
      MemberSlice.project(
        log: log,
        roster: roster,
        personId: personId,
        issuedAt: '2026-12-19T09:00:00Z',
      ),
    );
    return (verified, slice);
  }

  test('kesit imzalanır, JSON gidiş-dönüşünden sonra doğrulanır', () async {
    final (roster, signed) = await issue('s1');
    final wire = SignedSlice.fromJson(
      jsonDecode(jsonEncode(signed.toJson())) as Map<String, Object?>,
    );
    final verified = await device.verifySlice(wire, roster: roster);
    expect(verified.slice.personId, 's1');
    expect(verified.log.events, hasLength(2));
  });

  test('kesitte başka öğrencinin verisi ve görüşme notu yok', () async {
    final (_, signed) = await issue('s1');
    final text = jsonEncode(signed.toJson());
    expect(text, isNot(contains('"s2"')));
    expect(text, isNot(contains('gizli görüşme notu')));
  });

  test('değiştirilmiş kesit reddedilir', () async {
    final (roster, signed) = await issue('s1');
    final json = signed.toJson();
    final slice = json['slice']! as Map<String, Object?>;
    (slice['events']! as List).removeAt(0);
    expect(
      () => device.verifySlice(SignedSlice.fromJson(json), roster: roster),
      throwsA(isA<RosterVerificationError>()),
    );
  });

  test('başka anahtarla imzalanmış kesit reddedilir', () async {
    final (roster, _) = await issue('s1');
    final other = await RosterSigner.fromSeed(List<int>.filled(32, 9));
    final forged = await other.signSlice(
      MemberSlice.project(
        log: log,
        roster: sampleRoster(),
        personId: 's1',
        issuedAt: '2026-12-19T09:00:00Z',
      ),
    );
    expect(
      () => device.verifySlice(forged, roster: roster),
      throwsA(isA<RosterVerificationError>()),
    );
  });

  test('farklı roster sürümüne ait kesit reddedilir', () async {
    final (_, signed) = await issue('s1');
    final newer = await device.verify(
      await hub.sign(sampleRoster(version: 2).sliceFor('s1')),
    );
    expect(
      () => device.verifySlice(signed, roster: newer),
      throwsA(isA<RosterVerificationError>()),
    );
  });

  test('imzalı roster kesit olarak okunamaz', () async {
    final roster = await hub.sign(sampleRoster());
    expect(
      () => SignedSlice.fromJson({
        'slice': roster.roster.toJson(),
        'signature': base64Encode(roster.signature),
        'keyId': roster.keyId,
      }),
      throwsFormatException,
    );
  });
}
