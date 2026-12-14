import 'package:flutter/widgets.dart';

import 'data/http_account.dart';
import 'domain/account_client.dart';
import 'domain/drawing_account.dart';

class AccountController extends ChangeNotifier {
  AccountController({
    required AccountClient client,
    required this.store,
  }) : client = client {
    client.onSession = (next) {
      session = next;
      store.write(next);
    };
  }

  final AccountClient client;
  final FileAccountSessionStore store;

  AccountSession? session;
  DrawingAccount? account;
  List<DrawingAccount> accounts = const [];
  String? error;
  bool busy = false;

  bool get configured => client.isConfigured;

  Future<void> restore() async {
    if (!configured) return;
    try {
      final saved = await store.read();
      if (saved == null) return;
      session = saved.expiresWithin(const Duration(seconds: 30), DateTime.now())
          ? await client.refresh(saved)
          : saved;
      await store.write(session);
      account = await client.openAccount(session!);
      if (session!.isAdmin) accounts = await client.listAccounts(session!);
      error = null;
    } on AccountException catch (error) {
      await _clear(error.message);
    } catch (error) {
      await _clear('$error');
    }
    notifyListeners();
  }

  Future<void> signIn(String email, String password) =>
      _enter(() => client.signIn(email, password));

  Future<void> signUp(String email, String password) async {
    await _run(() async {
      final created = await client.signUp(email, password);
      if (created == null) {
        error =
            'Revisa el correo para confirmar la cuenta. Despues entra con la misma clave.';
        return;
      }
      await _adopt(created);
    });
  }

  Future<void> signOut() async {
    await _clear(null);
    notifyListeners();
  }

  Future<void> setBalance(String userId, int balance) async {
    final current = session;
    if (current == null) return;
    await _run(() async {
      await client.setBalance(current, userId, balance);
      accounts = await client.listAccounts(session ?? current);
      final own = accounts.where((row) => row.userId == current.userId);
      if (own.isNotEmpty) account = own.single;
      error = null;
    });
  }

  Future<void> _enter(
    Future<AccountSession?> Function() call,
  ) async {
    await _run(() async {
      final next = await call();
      if (next == null) {
        error = 'No se pudo entrar.';
        return;
      }
      await _adopt(next);
    });
  }

  Future<void> _adopt(AccountSession next) async {
    session = next;
    await store.write(next);
    account = await client.openAccount(next);
    session = _current(next);
    if (session!.isAdmin) {
      accounts = await client.listAccounts(session!);
      session = _current(session!);
    }
    error = null;
  }

  AccountSession _current(AccountSession fallback) => session ?? fallback;

  Future<void> _run(Future<void> Function() body) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await body();
    } on AccountException catch (error) {
      this.error = error.message;
    } catch (error) {
      this.error = '$error';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _clear(String? message) async {
    session = null;
    account = null;
    accounts = const [];
    error = message;
    await store.write(null);
  }
}

class AccountScope extends InheritedNotifier<AccountController> {
  const AccountScope({
    super.key,
    required AccountController controller,
    required super.child,
  }) : super(notifier: controller);

  static AccountController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AccountScope>()?.notifier;
}
