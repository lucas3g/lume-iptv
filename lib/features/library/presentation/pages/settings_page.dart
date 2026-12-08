import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/focusable_tile.dart';
import '../../../../core/widgets/pin_dialog.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../../catalog/domain/entities/category.dart';
import '../../../catalog/domain/entities/content_type.dart';
import '../bloc/settings_bloc.dart';

enum _Section {
  general('Informações', Icons.info_outline),
  format('Formato de stream', Icons.stream),
  pin('Alterar PIN', Icons.pin),
  categories('Gerenciar categorias', Icons.category),
  clear('Limpar dados', Icons.delete_sweep);

  const _Section(this.label, this.icon);

  final String label;
  final IconData icon;
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.account});

  final PlaylistAccount? account;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final SettingsBloc _bloc = getIt<SettingsBloc>();
  _Section _section = _Section.general;

  @override
  void initState() {
    super.initState();
    _bloc.add(SettingsStarted(widget.account));
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  void _select(_Section s) {
    setState(() => _section = s);
    if (s == _Section.categories) _bloc.add(SettingsCategoriesRequested(_bloc.state.categoriesType));
  }

  Widget _content(_Section section, SettingsState state) => switch (section) {
        _Section.general => _GeneralSection(account: state.account),
        _Section.format => _FormatSection(state: state, bloc: _bloc),
        _Section.pin => _PinSection(bloc: _bloc),
        _Section.categories => _CategoriesSection(state: state, bloc: _bloc),
        _Section.clear => _ClearSection(state: state, bloc: _bloc),
      };

  /// Celular: lista de seções; cada uma abre numa tela própria.
  Widget _narrowList() => ListView(
        children: [
          for (final s in _Section.values)
            ListTile(
              leading: Icon(s.icon),
              title: Text(s.label),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                _select(s);
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: Text(s.label)),
                      body: DecoratedBox(
                        decoration: AppTheme.backgroundGradient,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: BlocBuilder<SettingsBloc, SettingsState>(
                            bloc: _bloc,
                            builder: (_, state) => _content(s, state),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: DecoratedBox(
        decoration: AppTheme.backgroundGradient,
        child: BlocConsumer<SettingsBloc, SettingsState>(
          bloc: _bloc,
          listenWhen: (_, b) => b.message != null,
          listener: (context, state) => ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.message!))),
          builder: (context, state) => MediaQuery.sizeOf(context).width < 600
              ? _narrowList()
              : Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 280,
                  child: FocusTraversalGroup(
                    child: ListView(
                      children: [
                        for (final s in _Section.values)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: FocusableTile(
                              autofocus: s == _Section.general,
                              selected: s == _section,
                              onTap: () => _select(s),
                              child: Row(
                                children: [
                                  Icon(s.icon, size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(s.label, overflow: TextOverflow.ellipsis),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: FocusTraversalGroup(
                    child: _content(_section, state),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GeneralSection extends StatelessWidget {
  const _GeneralSection({required this.account});

  final PlaylistAccount? account;

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(color: AppColors.textSecondary);
    final a = account;
    return ListView(
      children: [
        const Text('Lume IPTV', style: TextStyle(fontFamily: 'Bricolage', fontSize: 26, fontWeight: FontWeight.w700)),
        const Text('Versão 1.0.0', style: label),
        const SizedBox(height: 24),
        if (a == null)
          const Text('Nenhuma playlist selecionada.', style: label)
        else ...[
          Text('Playlist: ${a.name}'),
          Text('Tipo: ${a.isXtream ? 'Xtream Codes' : 'M3U'}'),
          Text('Servidor: ${a.url}', style: label),
          if (a.isXtream) Text('Usuário: ${a.username}', style: label),
        ],
        const SizedBox(height: 24),
        const Text('Atalhos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        const Text(
          'Setas: navegar · Enter: selecionar · Esc: voltar\n'
          'Listas: F favorita o item focado (ou clique longo)\n'
          'Player: Espaço play/pause · ←/→ ±10 s (Shift ±30 s) · ↑/↓ troca canal\n'
          'N/P próximo/anterior · A áudio · L legenda · F tela cheia',
          style: label,
        ),
      ],
    );
  }
}

class _FormatSection extends StatelessWidget {
  const _FormatSection({required this.state, required this.bloc});

  final SettingsState state;
  final SettingsBloc bloc;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        const Text('Formato usado nos canais ao vivo (contas Xtream).',
            style: TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 12),
        for (final f in StreamFormat.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: FocusableTile(
              selected: f == state.settings.streamFormat,
              onTap: () => bloc.add(SettingsStreamFormatChanged(f)),
              child: Row(
                children: [
                  Expanded(child: Text(f.label)),
                  if (f == state.settings.streamFormat) const Icon(Icons.check, size: 18),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _PinSection extends StatefulWidget {
  const _PinSection({required this.bloc});

  final SettingsBloc bloc;

  @override
  State<_PinSection> createState() => _PinSectionState();
}

class _PinSectionState extends State<_PinSection> {
  final _current = TextEditingController();
  final _next = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  void _submit() {
    widget.bloc.add(SettingsPinChangeRequested(current: _current.text, next: _next.text));
    _current.clear();
    _next.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 360,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('O PIN padrão é 0000. Ele protege categorias bloqueadas.',
                style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            TextField(
              controller: _current,
              obscureText: true,
              maxLength: 4,
              decoration: const InputDecoration(labelText: 'PIN atual', counterText: ''),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _next,
              obscureText: true,
              maxLength: 4,
              decoration: const InputDecoration(labelText: 'Novo PIN', counterText: ''),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 16),
            FocusableTile(onTap: _submit, child: const Text('Salvar PIN')),
          ],
        ),
      ),
    );
  }
}

class _CategoriesSection extends StatelessWidget {
  const _CategoriesSection({required this.state, required this.bloc});

  final SettingsState state;
  final SettingsBloc bloc;

  static const _types = {
    ContentType.live: 'TV ao Vivo',
    ContentType.movie: 'Filmes',
    ContentType.series: 'Séries',
  };

  Future<void> _toggleLock(BuildContext context, Category category) async {
    final ok = await showPinDialog(context, validate: bloc.validatePin);
    if (ok) bloc.add(SettingsCategoryLockToggled(category));
  }

  @override
  Widget build(BuildContext context) {
    if (state.account == null) {
      return const EmptyView(message: 'Selecione uma playlist primeiro.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (final e in _types.entries)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FocusableTile(
                  selected: e.key == state.categoriesType,
                  onTap: () => bloc.add(SettingsCategoriesRequested(e.key)),
                  child: Text(e.value),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const Text('Olho: mostrar/ocultar · Cadeado: bloquear com PIN (pede o PIN)',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        const SizedBox(height: 8),
        Expanded(
          child: state.loadingCategories
              ? const LoadingView()
              : ListView.builder(
                  itemCount: state.categories.length,
                  itemBuilder: (context, i) {
                    final c = state.categories[i];
                    final hidden = bloc.isHidden(c);
                    final locked = bloc.isLocked(c);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Opacity(
                              opacity: hidden ? 0.5 : 1,
                              child: Text(c.name, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                          Tooltip(
                            message: hidden ? 'Mostrar' : 'Ocultar',
                            child: FocusableTile(
                              onTap: () => bloc.add(SettingsCategoryHiddenToggled(c)),
                              padding: const EdgeInsets.all(8),
                              child: Icon(hidden ? Icons.visibility_off : Icons.visibility,
                                  size: 20),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Tooltip(
                            message: locked ? 'Desbloquear' : 'Bloquear',
                            child: FocusableTile(
                              onTap: () => _toggleLock(context, c),
                              padding: const EdgeInsets.all(8),
                              child: Icon(locked ? Icons.lock : Icons.lock_open, size: 20),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ClearSection extends StatelessWidget {
  const _ClearSection({required this.state, required this.bloc});

  final SettingsState state;
  final SettingsBloc bloc;

  Future<void> _confirm(BuildContext context, String what, SettingsDataCleared event) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Apagar $what?'),
        content: const Text('Esta ação não pode ser desfeita.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (ok ?? false) bloc.add(event);
  }

  @override
  Widget build(BuildContext context) {
    if (state.account == null) {
      return const EmptyView(message: 'Selecione uma playlist primeiro.');
    }
    final items = [
      ('favoritos', const SettingsDataCleared(progress: false)),
      ('"continuar assistindo"', const SettingsDataCleared(favorites: false)),
      ('tudo (favoritos e progresso)', const SettingsDataCleared()),
    ];
    return ListView(
      children: [
        Text('Dados da playlist "${state.account!.name}"',
            style: const TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 12),
        for (final (label, event) in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: FocusableTile(
              onTap: () => _confirm(context, label, event),
              child: Text('Apagar $label'),
            ),
          ),
      ],
    );
  }
}
