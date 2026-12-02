import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/store.dart';
import '../design.dart';
import '../i18n.dart';
import '../security/pin.dart';
import 'lang_button.dart';

/// The door: shown once a manager PIN or a rep PIN exists. A rep picks her name,
/// the manager just enters the PIN. A wrong try never says which part was wrong.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.store});

  final Store store;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _manager = true;
  String? _repId;
  final _pin = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _enter() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final String res;
    if (_manager) {
      res = await widget.store.loginManager(_pin.text);
    } else if (_repId == null) {
      res = 'wrong';
    } else {
      res = await widget.store.loginRep(_repId!, _pin.text);
    }
    if (!mounted) return;
    _pin.clear();
    setState(() {
      _busy = false;
      _error = res == 'ok' ? null : res;
    });
    if (res == 'ok') widget.store.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final reps = widget.store.data.employees.where((e) => e.active && e.pin.isSet).toList()..sort((a, b) => a.name.compareTo(b.name));
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(T.s5),
            children: [
              Align(alignment: AlignmentDirectional.centerEnd, child: LangButton(store: widget.store)),
              Text(context.t('login.title'), style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: T.s4),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: true, label: Text(context.t('login.manager'))),
                  ButtonSegment(value: false, label: Text(context.t('login.rep'))),
                ],
                selected: {_manager},
                onSelectionChanged: (v) => setState(() {
                  _manager = v.first;
                  _error = null;
                }),
              ),
              const SizedBox(height: T.s4),
              if (!_manager)
                if (reps.isEmpty)
                  Text(context.t('login.err.noReps'))
                else
                  DropdownButtonFormField<String>(
                    key: const Key('login-rep'),
                    initialValue: _repId,
                    decoration: InputDecoration(labelText: context.t('login.pickRep')),
                    items: [for (final e in reps) DropdownMenuItem(value: e.id, child: Text(e.name))],
                    onChanged: (v) => setState(() => _repId = v),
                  ),
              const SizedBox(height: T.s3),
              TextField(
                key: const Key('login-pin'),
                controller: _pin,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: [LengthLimitingTextInputFormatter(pinLength)],
                decoration: InputDecoration(labelText: context.t('login.pin')),
                onSubmitted: (_) => _enter(),
              ),
              if (_error != null) ...[
                const SizedBox(height: T.s3),
                Text(
                  context.t(_error == 'locked' ? 'login.err.locked' : _error == 'noPin' ? 'login.err.noPin' : 'login.err.wrong'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: T.s4),
              FilledButton(key: const Key('login-enter'), onPressed: _busy ? null : _enter, child: Text(context.t('login.enter'))),
            ],
          ),
        ),
      ),
    );
  }
}
