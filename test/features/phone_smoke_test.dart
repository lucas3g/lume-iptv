import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/app.dart';
import 'package:iptv_player/features/catalog/presentation/widgets/category_chips.dart';
import 'package:iptv_player/features/home/presentation/widgets/aurora_tab_bar.dart';

import '../helpers/test_di.dart';

/// Telas de celular (iPhone 390×844): abas, listas e detalhes sem overflow.
void main() {
  Future<void> pumpPhone(WidgetTester tester, {bool withAccount = true}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // "Reduzir movimento": sem animações em loop, o pumpAndSettle assenta.
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await setUpTestDependencies(withAccount: withAccount);
    await tester.pumpWidget(const IptvApp());
    await tester.pumpAndSettle();
  }

  Future<void> tab(WidgetTester tester, String label) async {
    await tester.tap(find.descendant(of: find.byType(AuroraTabBar), matching: find.text(label)));
    await tester.pumpAndSettle();
  }

  testWidgets('sem playlist: convite para cadastrar', (tester) async {
    await pumpPhone(tester, withAccount: false);
    await tester.tap(find.text('Adicionar playlist'));
    await tester.pumpAndSettle();
    expect(find.text('Playlists'), findsWidgets);
  });

  testWidgets('início sem chave do TMDB mostra o aviso', (tester) async {
    await pumpPhone(tester);
    expect(find.byType(AuroraTabBar), findsOneWidget);
    expect(find.textContaining('chave do TMDB'), findsOneWidget);
  });

  testWidgets('ao vivo: categorias em faixa e canal na lista', (tester) async {
    await pumpPhone(tester);
    await tab(tester, 'Ao vivo');
    expect(find.text('Notícias'), findsOneWidget);
    expect(find.text('Canal Um'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.info_outline));
    await tester.pumpAndSettle();
    expect(find.text('Assistir'), findsOneWidget);
  });

  testWidgets('filmes → detalhes', (tester) async {
    await pumpPhone(tester);
    await tab(tester, 'Filmes');
    // Categoria adulta com cadeado, no fim da faixa.
    await tester.scrollUntilVisible(
      find.byIcon(Icons.lock),
      150,
      scrollable: find.descendant(of: find.byType(CategoryChips), matching: find.byType(Scrollable)),
    );
    expect(find.byIcon(Icons.lock), findsOneWidget);
    await tester.tap(find.text('Filme de Teste'));
    await tester.pumpAndSettle();
    expect(find.text('Sinopse do filme.'), findsOneWidget);
    expect(find.text('Assistir'), findsOneWidget);
  });

  testWidgets('séries → temporadas e episódios', (tester) async {
    await pumpPhone(tester);
    await tab(tester, 'Séries');
    await tester.tap(find.text('Série de Teste'));
    await tester.pumpAndSettle();
    expect(find.text('Temporada 1'), findsOneWidget);
    expect(find.textContaining('Piloto'), findsOneWidget);
  });

  testWidgets('ajustes → configurações em lista', (tester) async {
    await pumpPhone(tester);
    await tab(tester, 'Ajustes');
    expect(find.text('Destaques (TMDB)'), findsOneWidget);
    await tester.tap(find.text('Configurações'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Formato de stream'));
    await tester.pumpAndSettle();
    expect(find.text('Formato de stream'), findsWidgets);
  });
}
