import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/app.dart';

import '../helpers/test_di.dart';

/// Navega pelas telas que não dependem do player nativo, nos tamanhos
/// mínimo e padrão da janela. Overflow de layout faz o teste falhar.
void main() {
  for (final size in const [Size(1024, 640), Size(1440, 860)]) {
    group('janela ${size.width.toInt()}x${size.height.toInt()}', () {
      Future<void> pumpApp(WidgetTester tester, {bool withAccount = true}) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        // "Reduzir movimento": sem animações em loop, o pumpAndSettle assenta.
        tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
        await setUpTestDependencies(withAccount: withAccount);
        await tester.pumpWidget(const IptvApp());
        await tester.pumpAndSettle();
      }

      testWidgets('barra lateral mostra as seções e a playlist ativa', (tester) async {
        await pumpApp(tester);
        for (final label in ['Início', 'Ao vivo', 'Filmes', 'Séries', 'Playlists', 'Configurações']) {
          expect(find.text(label), findsOneWidget);
        }
        expect(find.textContaining('Lista Teste'), findsOneWidget);
      });

      testWidgets('sem playlist, abrir Filmes leva para Playlists', (tester) async {
        await pumpApp(tester, withAccount: false);
        await tester.tap(find.text('Filmes'));
        await tester.pumpAndSettle();
        expect(find.text('Adicionar playlist'), findsOneWidget);

        await tester.tap(find.text('Adicionar playlist'));
        await tester.pumpAndSettle();
        expect(find.text('Xtream Codes'), findsOneWidget);
        expect(find.text('Servidor'), findsOneWidget);
      });

      testWidgets('filmes → detalhes do filme', (tester) async {
        await pumpApp(tester);
        await tester.tap(find.text('Filmes'));
        await tester.pumpAndSettle();
        expect(find.text('Continuar assistindo'), findsOneWidget);
        expect(find.text('Filme de Teste'), findsOneWidget);
        // Categoria adulta aparece com cadeado.
        expect(find.byIcon(Icons.lock), findsOneWidget);

        await tester.tap(find.text('Filme de Teste'));
        await tester.pumpAndSettle();
        expect(find.text('Sinopse do filme.'), findsOneWidget);
        expect(find.text('Assistir'), findsOneWidget);

        await tester.tap(find.text('Favoritar'));
        await tester.pumpAndSettle();
        expect(find.text('Favorito'), findsOneWidget);
      });

      testWidgets('séries → temporadas e episódios', (tester) async {
        await pumpApp(tester);
        await tester.tap(find.text('Séries'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Série de Teste'));
        await tester.pumpAndSettle();
        expect(find.text('Temporada 1'), findsOneWidget);
        expect(find.textContaining('Piloto'), findsOneWidget);

        await tester.tap(find.text('Temporada 2'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Volta'), findsOneWidget);
        expect(find.textContaining('Piloto'), findsNothing);
      });

      testWidgets('configurações: todas as seções abrem', (tester) async {
        await pumpApp(tester);
        await tester.tap(find.text('Configurações'));
        await tester.pumpAndSettle();
        for (final section in [
          'Formato de stream',
          'Alterar PIN',
          'Gerenciar categorias',
          'Limpar dados',
          'Informações',
        ]) {
          await tester.tap(find.text(section));
          await tester.pumpAndSettle();
        }
        expect(find.text('Atalhos'), findsOneWidget);
      });
    });
  }
}
