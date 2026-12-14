import 'package:flutter/material.dart';

import '../account_scope.dart';
import '../core.dart';
import '../domain/drawing_account.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _balances = <String, TextEditingController>{};

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    for (final controller in _balances.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _balanceField(DrawingAccount account) =>
      _balances.putIfAbsent(
        account.userId,
        () => TextEditingController(text: '${account.balance}'),
      );

  @override
  Widget build(BuildContext context) {
    final gate = AccountScope.maybeOf(context);
    final session = gate?.session;
    final account = gate?.account;
    return Ambient(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Cuenta')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            children: [
              if (gate == null || !gate.configured)
                const Text(
                  'Falta SUPABASE_URL o SUPABASE_ANON_KEY. El plano sigue con marca de agua.',
                  style: TextStyle(fontSize: 13, color: T.ink70, height: 1.35),
                )
              else if (session == null) ...[
                const Text(
                  'Entra para ver el saldo del plano. No hay pasarela ni un precio en la app. El saldo lo activa un administrador.',
                  style: TextStyle(fontSize: 13, color: T.ink70, height: 1.35),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: 'Correo'),
                ),
                TextField(
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Clave'),
                ),
                const SizedBox(height: 12),
                Primary(
                  label: gate.busy ? 'Espera...' : 'Entrar',
                  onTap: gate.busy
                      ? null
                      : () => gate.signIn(_email.text, _password.text),
                ),
                const SizedBox(height: 8),
                Ghost(
                  label: 'Crear cuenta',
                  onTap: gate.busy
                      ? null
                      : () => gate.signUp(_email.text, _password.text),
                ),
              ] else ...[
                Text(session.email,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(
                  account == null
                      ? 'Todavia no hay saldo.'
                      : 'Saldo: ${account.balance}',
                  style: const TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 6),
                Text(
                  account?.hasBalance == true
                      ? 'El unifilar de esta cuenta sale sin marca de agua. Sigue siendo un borrador.'
                      : 'El unifilar lleva marca de agua. Un administrador activa el saldo.',
                  style: const TextStyle(
                      fontSize: 12.5, color: T.ink70, height: 1.35),
                ),
                const SizedBox(height: 14),
                Ghost(label: 'Salir', onTap: gate.signOut),
                if (session.isAdmin) ...[
                  const SizedBox(height: 18),
                  const Label('cuentas'),
                  const SizedBox(height: 6),
                  const Text(
                    'La cuenta aparece cuando la persona entra por primera vez.',
                    style: TextStyle(fontSize: 12, color: T.ink70),
                  ),
                  const SizedBox(height: 8),
                  ...gate.accounts.map((row) => _adminRow(gate, row)),
                ],
              ],
              if (gate?.error != null) ...[
                const SizedBox(height: 12),
                Text(gate!.error!,
                    style: const TextStyle(fontSize: 12.5, color: T.clay)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _adminRow(AccountController gate, DrawingAccount account) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${account.email}\nSaldo ${account.balance}',
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
          SizedBox(
            width: 72,
            child: TextField(
              controller: _balanceField(account),
              keyboardType: TextInputType.number,
              textAlign: TextAlign.right,
              decoration: const InputDecoration(isDense: true),
            ),
          ),
          TextButton(
            onPressed: gate.busy
                ? null
                : () {
                    final value =
                        int.tryParse(_balanceField(account).text.trim());
                    if (value == null) return;
                    gate.setBalance(account.userId, value);
                  },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}
