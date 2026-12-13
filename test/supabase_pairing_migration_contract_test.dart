import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  late String pairingMigration;
  late String reactivationMigration;
  late String expirationFixMigration;
  late String pairingBackend;

  setUpAll(() async {
    pairingMigration = await File(
      'supabase/migrations/202607160001_device_pairing.sql',
    ).readAsString();
    reactivationMigration = await File(
      'supabase/migrations/202607190001_reactivate_removed_sync_device.sql',
    ).readAsString();
    expirationFixMigration = await File(
      'supabase/migrations/202611260001_pairing_expiration_error.sql',
    ).readAsString();
    pairingBackend = await File(
      'lib/pairing/supabase_device_pairing_backend.dart',
    ).readAsString();
  });

  test('pairing RPC signatures and JSON fields match the Dart adapter', () {
    final register = _latestFunction(
      reactivationMigration,
      'register_sync_device',
    );
    final create = _latestFunction(pairingMigration, 'create_pairing_session');
    final claim = _latestFunction(
      expirationFixMigration,
      'claim_pairing_session',
    );
    final list = _latestFunction(pairingMigration, 'list_paired_devices');

    expect(
      register.signature,
      'p_device_uuid uuid, p_device_name text, p_platform text',
    );
    expect(create.signature, 'p_device_uuid uuid');
    expect(
      claim.signature,
      'p_device_uuid uuid, p_device_name text, p_platform text, '
      'p_token text default null, p_pairing_code text default null',
    );
    expect(list.signature, 'p_device_uuid uuid');

    for (final key in [
      'token',
      'pairing_code',
      'expires_at',
      'group_uuid',
      'owner_device_uuid',
      'created_at',
      'devices',
      'device_uuid',
      'device_name',
      'platform',
      'paired_at',
      'last_sync_at',
    ]) {
      expect(pairingMigration, contains("'$key'"), reason: 'SQL JSON key $key');
      expect(pairingBackend, contains("'$key'"), reason: 'Dart JSON key $key');
    }
    for (final parameter in [
      'p_device_uuid',
      'p_device_name',
      'p_platform',
      'p_token',
      'p_pairing_code',
    ]) {
      expect(pairingBackend, contains("'$parameter'"));
      expect(pairingMigration, contains(parameter));
    }
  });

  test('registration rejects unauthenticated and cross-identity UUID reuse', () {
    final register = _latestFunction(
      reactivationMigration,
      'register_sync_device',
    );
    final body = _normalize(register.body);

    expect(body, contains('if auth.uid() is null'));
    expect(body, contains("raise exception 'authentication required'"));
    expect(body, contains("raise exception 'invalid device details'"));
    expect(body, contains('v_existing_auth <> auth.uid()'));
    expect(
      body,
      contains("raise exception 'device identity already registered'"),
    );
    expect(
      body,
      contains(
        "raise exception 'authentication already registered to another device'",
      ),
    );

    final reactivation = _normalize(reactivationMigration);
    expect(reactivation, contains('v_removed_at is not null'));
    expect(reactivation, contains('set group_uuid = v_group_uuid'));
    expect(reactivation, contains('removed_at = null'));
  });

  test(
    'pair invitations expire, reject invalid/reused tokens and lock claims',
    () {
      final create = _normalize(
        _latestFunction(pairingMigration, 'create_pairing_session').body,
      );
      final claim = _normalize(
        _latestFunction(expirationFixMigration, 'claim_pairing_session').body,
      );

      expect(create, contains("interval '5 minutes'"));
      expect(create, contains("extensions.digest(v_token, 'sha256')"));
      expect(create, contains('auth_user_id = auth.uid()'));
      expect(claim, contains('for update'));
      expect(claim, contains("interval '5 minutes'"));
      expect(
        claim,
        isNot(contains('perform public.cleanup_expired_pairing_tokens()')),
      );
      expect(
        claim.indexOf('select * into v_pairing'),
        lessThan(claim.indexOf('v_pairing.expires_at <= now()')),
      );
      expect(claim, contains("'pairing_expired'"));
      expect(claim, contains("'invalid_pairing'"));
      expect(claim, contains('consumed_at is not null'));
      expect(claim, contains('consumed_at = now()'));
      expect(claim, contains("'too_many_attempts'"));
      expect(claim, contains('> 8'));
      expect(claim, contains("'already_paired'"));
      expect(claim, contains("'already_in_shared_group'"));
    },
  );

  test(
    'group membership and device administration are scoped to caller group',
    () {
      final currentGroup = _normalize(
        _latestFunction(pairingMigration, 'current_sync_group').body,
      );
      final list = _normalize(
        _latestFunction(pairingMigration, 'list_paired_devices').body,
      );
      final rename = _normalize(
        _latestFunction(pairingMigration, 'rename_paired_device').body,
      );
      final remove = _normalize(
        _latestFunction(pairingMigration, 'remove_paired_device').body,
      );

      expect(currentGroup, contains('auth_user_id = auth.uid()'));
      expect(currentGroup, contains('removed_at is null'));
      expect(list, contains('auth_user_id = auth.uid()'));
      expect(list, contains('d.group_uuid = v_group_uuid'));
      expect(list, contains('d.removed_at is null'));
      expect(rename, contains('auth_user_id = auth.uid()'));
      expect(rename, contains('group_uuid = v_group_uuid'));
      expect(rename, contains("raise exception 'device not found'"));
      expect(remove, contains('p_current_device_uuid = p_target_device_uuid'));
      expect(remove, contains('auth_user_id = auth.uid()'));
      expect(remove, contains('group_uuid = v_group_uuid'));
      expect(
        remove,
        contains("raise exception 'cannot remove current device'"),
      );
    },
  );

  test(
    'pairing tables remain RPC-only with RLS enabled and no direct grants',
    () {
      final sql = _normalize(pairingMigration);
      for (final table in [
        'sync_groups',
        'paired_devices',
        'pairing_tokens',
        'pairing_attempts',
      ]) {
        expect(
          sql,
          contains('alter table public.$table enable row level security'),
        );
        expect(
          sql,
          contains('revoke all on public.$table from anon, authenticated'),
        );
      }
      expect(
        RegExp(
          r'create policy\s+\w+\s+on\s+public\.(sync_groups|paired_devices|pairing_tokens|pairing_attempts)',
        ).hasMatch(sql),
        isFalse,
        reason: 'Pairing tables are intentionally RPC-only; sync-data RLS policies are separate.',
      );
      expect(
        sql,
        contains('grant execute on function public.register_sync_device'),
      );
      expect(
        sql,
        contains('grant execute on function public.claim_pairing_session'),
      );
    },
  );
}

_SqlFunction _latestFunction(String sql, String name) {
  final expression = RegExp(
    'create or replace function public\\.$name\\(([^)]*)\\)'
    r'[\s\S]*?\bas\s+\$\$([\s\S]*?)\$\$\s*;',
    caseSensitive: false,
  );
  final matches = expression.allMatches(sql).toList(growable: false);
  if (matches.isEmpty) throw StateError('SQL function $name was not found.');
  final match = matches.last;
  return _SqlFunction(
    signature: _normalize(match.group(1)!),
    body: match.group(2)!,
  );
}

String _normalize(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

class _SqlFunction {
  const _SqlFunction({required this.signature, required this.body});

  final String signature;
  final String body;
}
