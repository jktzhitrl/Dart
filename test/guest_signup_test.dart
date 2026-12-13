import 'package:darts_tournament_manager/core/auth/permissions.dart';
import 'package:darts_tournament_manager/core/models/rules.dart';
import 'package:darts_tournament_manager/core/tournament/participant.dart';
import 'package:darts_tournament_manager/core/tournament/tournament_plan.dart';
import 'package:darts_tournament_manager/data/local_repository.dart';
import 'package:darts_tournament_manager/data/models.dart';
import 'package:darts_tournament_manager/data/repository.dart';
import 'package:darts_tournament_manager/data/services.dart';
import 'package:flutter_test/flutter_test.dart';

AppUser user(String uid, Role role) => AppUser(uid: uid, displayName: uid, role: role);

void main() {
  late LocalRepository repo;
  late TournamentService svc;
  final admin = user('admin', Role.admin);
  final g1 = user('anon1', Role.spectator);
  final g2 = user('anon2', Role.spectator);

  setUp(() {
    repo = LocalRepository();
    svc = TournamentService(repo);
  });

  Future<TournamentRecord> create({bool isPublic = true, bool open = true}) => svc.create(admin,
      name: 'Offen',
      format: TournamentFormat.singleElimination,
      gameType: GameType.x501,
      rules: const X01Rules(),
      isPublic: isPublic,
      openSignup: open);

  test('Gast trägt sich mit Namen ein (ID guest_<uid>)', () async {
    var t = await create();
    expect(t.guestSignupOpen, isTrue);
    t = await svc.joinAsGuest(g1, t, '  Gustav   Gast ');
    expect(t.registrations.single.name, 'Gustav Gast');
    expect(t.registrations.single.id, 'guest_anon1');
    expect(t.guestIds, ['guest_anon1']);
    // zweites Mal: nichts ändert sich
    final again = await svc.joinAsGuest(g1, t, 'Anderer Name');
    expect(again.registrations.length, 1);
    // JSON-Roundtrip
    final copy = TournamentRecord.fromJson(t.toJson());
    expect(copy.openSignup, isTrue);
    expect(copy.guestIds, ['guest_anon1']);
  });

  test('Name: Länge und Doppelte werden abgelehnt', () async {
    var t = await create();
    await expectLater(svc.joinAsGuest(g1, t, 'x'), throwsArgumentError);
    t = await svc.addParticipant(admin, t, const Participant(id: 'p1', name: 'Anna'));
    await expectLater(svc.joinAsGuest(g1, t, 'anna'), throwsStateError);
  });

  test('nur bei öffentlichen Turnieren mit offener Anmeldung und vor der Auslosung', () async {
    final closed = await create(open: false);
    await expectLater(svc.joinAsGuest(g1, closed, 'Gustav'), throwsStateError);
    final private = await create(isPublic: false, open: true);
    expect(private.openSignup, isFalse, reason: 'privat → keine Gast-Anmeldung');
    await expectLater(svc.joinAsGuest(g1, private, 'Gustav'), throwsStateError);

    var t = await create();
    t = await svc.joinAsGuest(g1, t, 'Gustav');
    t = await svc.joinAsGuest(g2, t, 'Greta');
    t = await svc.draw(admin, t);
    await expectLater(svc.joinAsGuest(user('anon3', Role.spectator), t, 'Zu spät'), throwsStateError);
    expect(t.plan!.names.values, containsAll(['Gustav', 'Greta']));
  });

  test('gleichzeitige Anmeldungen: veralteter Stand wird automatisch neu geladen', () async {
    final t = await create();
    await svc.joinAsGuest(g1, t, 'Gustav');
    // g2 hat noch den alten Stand ohne Gustav
    final saved = await svc.joinAsGuest(g2, t, 'Greta');
    expect(saved.registrations.map((p) => p.name), ['Gustav', 'Greta']);
  });

  test('Leitung schaltet Gast-Anmeldung um; Gäste/Spieler dürfen das nicht', () async {
    var t = await create(open: false);
    await expectLater(svc.setOpenSignup(g1, t, true), throwsA(isA<PermissionDenied>()));
    t = await svc.setOpenSignup(admin, t, true);
    expect(t.openSignup, isTrue);
    t = await svc.setOpenSignup(admin, t, false);
    expect(t.guestSignupOpen, isFalse);
    final private = await create(isPublic: false);
    await expectLater(svc.setOpenSignup(admin, private, true), throwsStateError);
  });
}
