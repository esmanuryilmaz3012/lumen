import 'dart:convert';

import 'package:meta/meta.dart';

import '../util/canonical_json.dart';

enum MemberRole { teacher, student, guardian }

/// Velinin iletişim tercihi (§5.2): uygulama veya yalnızca SMS.
enum ContactMode { app, sms }

/// Roster'daki bir kişi.
@immutable
class RosterMember {
  const RosterMember({
    required this.id,
    required this.role,
    required this.displayName,
    this.language = 'tr',
    this.contactMode = ContactMode.app,
    this.linkedStudentIds = const [],
  });

  factory RosterMember.fromJson(Map<String, Object?> json) => RosterMember(
        id: json['id'] as String,
        role: MemberRole.values.byName(json['role'] as String),
        displayName: json['displayName'] as String,
        language: (json['language'] as String?) ?? 'tr',
        contactMode: ContactMode.values.byName(
          (json['contactMode'] as String?) ?? 'app',
        ),
        linkedStudentIds: [
          for (final s
              in (json['linkedStudentIds'] as List<Object?>? ?? const []))
            s as String,
        ],
      );

  final String id;
  final MemberRole role;
  final String displayName;

  /// Arayüz ve SMS dili (veli için SMS bu dilde üretilir, §8).
  final String language;
  final ContactMode contactMode;

  /// Yalnızca veliler için: bağlı olduğu öğrenciler.
  final List<String> linkedStudentIds;

  Map<String, Object?> toJson() => {
        'id': id,
        'role': role.name,
        'displayName': displayName,
        'language': language,
        'contactMode': contactMode.name,
        'linkedStudentIds': linkedStudentIds,
      };
}

/// Bir sınıfın üyelik listesi (§3.2). Hub imzalar; cihazlar doğrular.
@immutable
class Roster {
  Roster({
    required this.classId,
    required this.version,
    required this.issuedAt,
    required List<RosterMember> members,
  }) : members = List.unmodifiable(members) {
    final ids = <String>{};
    for (final m in members) {
      if (!ids.add(m.id)) {
        throw ArgumentError('Roster\'da yinelenen üye: ${m.id}');
      }
    }
  }

  factory Roster.fromJson(Map<String, Object?> json) => Roster(
        classId: json['classId'] as String,
        version: json['version'] as int,
        issuedAt: json['issuedAt'] as String,
        members: [
          for (final m in json['members'] as List<Object?>)
            RosterMember.fromJson(m as Map<String, Object?>),
        ],
      );

  final String classId;

  /// Monoton artan sürüm; cihaz daha eski sürümü kabul etmez (geri alma koruması).
  final int version;

  /// ISO-8601 UTC zaman damgası.
  final String issuedAt;
  final List<RosterMember> members;

  RosterMember? member(String id) {
    for (final m in members) {
      if (m.id == id) return m;
    }
    return null;
  }

  Iterable<RosterMember> withRole(MemberRole role) =>
      members.where((m) => m.role == role);

  Map<String, Object?> toJson() => {
        'classId': classId,
        'version': version,
        'issuedAt': issuedAt,
        'members': [for (final m in members) m.toJson()],
      };

  /// İmzalanan baytlar: kanonik JSON'un UTF-8 hâli.
  List<int> get canonicalBytes => utf8.encode(canonicalJson(toJson()));

  /// KVKK kesiti (ADR-010): kişinin göreceği üyeler.
  /// Öğretmen: herkes. Öğrenci: kendisi, velileri, öğretmenler.
  /// Veli: kendisi, bağlı öğrencileri, öğretmenler.
  /// Hub, kesiti ayrıca imzalar.
  Roster sliceFor(String personId) {
    final me = member(personId);
    if (me == null) {
      throw ArgumentError.value(personId, 'personId', 'roster\'da yok');
    }
    if (me.role == MemberRole.teacher) return this;

    bool visible(RosterMember m) {
      if (m.id == me.id || m.role == MemberRole.teacher) return true;
      return switch (me.role) {
        MemberRole.student =>
          m.role == MemberRole.guardian && m.linkedStudentIds.contains(me.id),
        MemberRole.guardian =>
          m.role == MemberRole.student && me.linkedStudentIds.contains(m.id),
        MemberRole.teacher => true,
      };
    }

    return Roster(
      classId: classId,
      version: version,
      issuedAt: issuedAt,
      members: members.where(visible).toList(),
    );
  }
}
