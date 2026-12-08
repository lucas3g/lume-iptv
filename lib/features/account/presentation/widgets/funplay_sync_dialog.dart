import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../bloc/playlists_bloc.dart';

/// Pede o MAC da conta Fun Play e dispara o registro em `/api/register_device`.
class FunPlaySyncDialog extends StatefulWidget {
  const FunPlaySyncDialog({super.key, required this.bloc});

  final PlaylistsBloc bloc;

  @override
  State<FunPlaySyncDialog> createState() => _FunPlaySyncDialogState();
}

class _FunPlaySyncDialogState extends State<FunPlaySyncDialog> {
  final TextEditingController _mac = TextEditingController();
  late final int _addedAtOpen = widget.bloc.state.added;

  @override
  void dispose() {
    _mac.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PlaylistsBloc, PlaylistsState>(
      bloc: widget.bloc,
      listenWhen: (a, b) => b.added != a.added,
      listener: (context, state) {
        if (state.added > _addedAtOpen) Navigator.of(context).pop();
      },
      builder: (context, state) {
        return AlertDialog(
          title: const Text('Sincronizar Fun Play'),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Na TV, abra Configurações e copie a linha Endereço Mac. '
                  'A Chave do dispositivo não serve: o Fun Play identifica '
                  'a conta pelo MAC.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _mac,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Endereço Mac',
                    hintText: 'aa:bb:cc:dd:ee:ff',
                  ),
                  onSubmitted: state.submitting ? null : (_) => _submit(),
                ),
                if (state.submitting) const LinearProgressIndicator(),
                if (!state.submitting &&
                    state.message != null &&
                    state.added == _addedAtOpen)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      state.message!,
                      style: const TextStyle(color: AppColors.warning),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: state.submitting
                  ? null
                  : () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: state.submitting ? null : _submit,
              child: const Text('Importar'),
            ),
          ],
        );
      },
    );
  }

  void _submit() => widget.bloc.add(FunPlaySyncRequested(_mac.text));
}
