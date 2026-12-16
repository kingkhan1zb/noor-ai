import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/l10n/khatm_strings.dart';
import 'package:noor_ai/core/l10n/noor_l10n.dart';
import 'package:noor_ai/presentation/screens/community/khatm_models.dart';

void main() {
  group('splitting the 30 paras', () {
    test('five members get six paras each, all covered once', () {
      final split = splitKhatmParas(<String>['a', 'b', 'c', 'd', 'e']);
      expect(split.keys, <String>['a', 'b', 'c', 'd', 'e']);
      for (final list in split.values) {
        expect(list, hasLength(6));
      }
      final all = split.values.expand((list) => list).toList()..sort();
      expect(all, List<int>.generate(30, (index) => index + 1));
    });

    test('uneven counts go to the earlier members first', () {
      final split = splitKhatmParas(<String>['a', 'b', 'c', 'd']);
      expect(split['a'], hasLength(8));
      expect(split['b'], hasLength(8));
      expect(split['c'], hasLength(7));
      expect(split['d'], hasLength(7));
    });

    test('no members or no paras yields empty lists', () {
      expect(splitKhatmParas(const <String>[]), isEmpty);
      final none = splitKhatmParas(<String>['a'], paras: 0);
      expect(none['a'], isEmpty);
    });
  });

  group('progress helpers', () {
    KhatmAssignment para(int number, KhatmParaStatus status, {String? user}) =>
        KhatmAssignment(groupId: 'g', paraNo: number, status: status, userId: user);

    test('counts completed and claimed separately', () {
      final assignments = <KhatmAssignment>[
        para(1, KhatmParaStatus.completed, user: 'a'),
        para(2, KhatmParaStatus.completed, user: 'b'),
        para(3, KhatmParaStatus.claimed, user: 'a'),
        para(4, KhatmParaStatus.open),
      ];
      expect(khatmCompletedCount(assignments), 2);
      expect(khatmClaimedCount(assignments), 1);
      expect(khatmCompletion(assignments), closeTo(2 / 30, 1e-9));
    });

    test('completion is clamped to 0..1', () {
      expect(khatmCompletion(const <KhatmAssignment>[]), 0);
      final full = <KhatmAssignment>[
        for (var index = 1; index <= 30; index++)
          para(index, KhatmParaStatus.completed),
        para(31, KhatmParaStatus.completed),
      ];
      expect(khatmCompletion(full), 1);
    });
  });

  group('row parsing', () {
    test('group, member, assignment and progress rows', () {
      final group = KhatmGroup.fromRow(<String, dynamic>{
        'id': 'g1',
        'owner_id': 'u1',
        'name': 'Family',
        'invite_code': 'ABC123',
        'created_at': '2026-12-16T10:00:00Z',
        'completed_at': null,
      });
      expect(group.name, 'Family');
      expect(group.isOwner('u1'), isTrue);
      expect(group.isOwner('u2'), isFalse);
      expect(group.isComplete, isFalse);

      final member = KhatmMember.fromRow(<String, dynamic>{
        'group_id': 'g1',
        'user_id': 'u1',
        'role': 'owner',
      });
      expect(member.isOwner, isTrue);

      final assignment = KhatmAssignment.fromRow(<String, dynamic>{
        'group_id': 'g1',
        'para_no': 7,
        'user_id': 'u2',
        'status': 'claimed',
      });
      expect(assignment.paraNo, 7);
      expect(assignment.status, KhatmParaStatus.claimed);
      expect(assignment.isMine('u2'), isTrue);
      expect(assignment.isMine('u1'), isFalse);

      final progress = KhatmProgress.fromRow(<String, dynamic>{
        'member_id': 'u2',
        'claimed_count': 3,
        'completed_count': 2,
      });
      expect(progress.claimedCount, 3);
      expect(progress.completedCount, 2);
    });

    test('unknown statuses fall back to open', () {
      expect(khatmStatusFrom('weird'), KhatmParaStatus.open);
      expect(khatmStatusFrom(null), KhatmParaStatus.open);
      expect(khatmStatusFrom('completed'), KhatmParaStatus.completed);
    });

    test('invite codes are normalised like the halaqah ones', () {
      expect(khatmNormalizeCode(' ab-c 12 '), 'ABC12');
    });
  });

  group('localisation', () {
    test('every language has its own Khatm title', () {
      for (final language in AppLanguage.values) {
        final strings = NoorStrings(language);
        final title = strings.khatm('khatm.title');
        expect(title, isNotEmpty);
        expect(title, isNot('khatm.title'), reason: 'missing ${language.code}');
      }
    });

    test('placeholders are filled', () {
      final strings = NoorStrings(AppLanguage.english);
      expect(
        strings.khatm('khatm.para', <String, String>{'number': '4'}),
        contains('4'),
      );
      expect(
        strings.khatm('khatm.code', <String, String>{'code': 'XYZ'}),
        contains('XYZ'),
      );
    });
  });
}
