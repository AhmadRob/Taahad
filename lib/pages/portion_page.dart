import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/portion.dart';
import '../state/app_state.dart';
import '../widgets/portion_picker.dart';

/// Edit the memorized portion (from Home or Settings).
class PortionPage extends StatefulWidget {
  const PortionPage({super.key});

  @override
  State<PortionPage> createState() => _PortionPageState();
}

class _PortionPageState extends State<PortionPage> {
  late Portion _portion = context.read<AppState>().portion;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    return Scaffold(
      appBar: AppBar(title: Text(t.yourPortion)),
      body: PortionPicker(
          initial: state.portion, onChanged: (p) => _portion = p),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.m),
          child: FilledButton(
              onPressed: () async {
                if (_portion.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(t.pickSomething)));
                  return;
                }
                await state.setPortion(_portion);
                if (context.mounted) Navigator.of(context).pop();
              },
              child: Text(t.save),
            ),
        ),
      ),
    );
  }
}
