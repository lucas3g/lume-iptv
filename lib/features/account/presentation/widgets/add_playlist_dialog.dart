import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/playlist_account.dart';
import '../bloc/playlists_bloc.dart';

/// Diálogo com abas Xtream Codes / URL M3U. Recebe o bloc da página
/// (sem acessar o get_it nem o context para buscá-lo).
class AddPlaylistDialog extends StatefulWidget {
  const AddPlaylistDialog({super.key, required this.bloc});

  final PlaylistsBloc bloc;

  @override
  State<AddPlaylistDialog> createState() => _AddPlaylistDialogState();
}

class _AddPlaylistDialogState extends State<AddPlaylistDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _host = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _m3u = TextEditingController();
  late final int _addedAtOpen = widget.bloc.state.added;

  @override
  void dispose() {
    for (final c in [_name, _host, _user, _pass, _m3u]) {
      c.dispose();
    }
    _tabs.dispose();
    super.dispose();
  }

  bool get _isXtream => _tabs.index == 0;

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.bloc.add(
      PlaylistAddRequested(
        PlaylistAccount(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          name: _name.text,
          type: _isXtream ? PlaylistType.xtream : PlaylistType.m3u,
          url: _isXtream ? _host.text : _m3u.text,
          username: _isXtream ? _user.text : '',
          password: _isXtream ? _pass.text : '',
        ),
      ),
    );
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Obrigatório' : null;

  Widget _field(
    TextEditingController c,
    String label, {
    String? hint,
    bool obscure = false,
    bool required = true,
    bool autofocus = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: c,
        autofocus: autofocus,
        obscureText: obscure,
        decoration: InputDecoration(labelText: label, hintText: hint),
        validator: required ? _required : null,
        onFieldSubmitted: (_) => _submit(),
      ),
    );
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
          title: const Text('Adicionar playlist'),
          content: SizedBox(
            width: 520,
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TabBar(
                    controller: _tabs,
                    onTap: (_) => setState(() {}),
                    tabs: const [
                      Tab(text: 'Xtream Codes'),
                      Tab(text: 'URL M3U'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _field(
                    _name,
                    'Nome',
                    hint: 'Minha lista',
                    required: false,
                    autofocus: true,
                  ),
                  if (_isXtream) ...[
                    _field(_host, 'Servidor', hint: 'http://servidor.com:8080'),
                    _field(_user, 'Usuário'),
                    _field(_pass, 'Senha', obscure: true),
                  ] else
                    _field(
                      _m3u,
                      'URL da lista',
                      hint: 'http://.../get.php?username=...',
                    ),
                  if (state.submitting) const LinearProgressIndicator(),
                  if (!state.submitting &&
                      state.message != null &&
                      state.added == _addedAtOpen)
                    Text(
                      state.message!,
                      style: const TextStyle(color: AppColors.warning),
                    ),
                ],
              ),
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
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );
  }
}
