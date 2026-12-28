import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import 'ecras/colaborador_execucao/ecra_camera.dart';
import 'ecras/comum/ecra_cliente.dart';
import 'ecras/comum/ecra_colaborador.dart';
import 'ecras/comum/pagina_inicial.dart';
import 'ecras/comum/pagina_login.dart';
import 'servicos/basededados.dart';
import 'ecras/pagina_login.dart';
import 'tema.dart';
import 'widgets/widgets_comuns.dart';

/*
PESSOA 1 (Neru) — Programa principal da aplicação móvel do LAB Catarina Domingos.
Rotas com GoRouter. A rota "/" é só uma passagem:
verifica a sessão e encaminha pelo perfil.
O Administrador usa o ecrã do Colaborador, com Pedidos por aceitar e
Nova encomenda (para uma clínica) no Início.
*/
final _router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (context, state) => const PaginaInicial()),
    GoRoute(path: '/login', builder: (context, state) => const PaginaLogin()),
    GoRoute(path: '/cliente', builder: (context, state) => const EcraCliente()),
    GoRoute(
      path: '/colaborador',
      builder: (context, state) => const EcraColaborador(),
      routes: [
        // Sub-rota da Aula 12: o extra é o id do trabalho (opcional)
        GoRoute(
          path: 'camera',
          builder: (context, state) =>
              EcraCamera(trabalhoId: state.extra as int?),
        ),
      ],
    ),
  ],
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Tema escolhido da última vez (guardado no telemóvel)
  try {
    temaClaro.value =
        await Basededados().obterResposta('preferencia:tema') == 'claro';
  } catch (e) {
    temaClaro.value = false;
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: temaClaro,
      builder: (context, claro, filho) {
        CoresLab.claro = claro;
        return MaterialApp.router(
          title: 'LAB Catarina Domingos',
          debugShowCheckedModeBanner: false,
          theme: temaLab(),
          routerConfig: _router,
          scaffoldMessengerKey: chaveAvisos,
          // Português de Portugal no calendário (showDatePicker) e nos textos do Flutter
          locale: const Locale('pt', 'PT'),
          supportedLocales: const [Locale('pt', 'PT')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // Os botões do Android (voltar, início, recentes) não tapam o conteúdo
          builder: (context, child) => ColoredBox(
            color: CoresLab.fundo,
            child: SafeArea(top: false, child: child!),
          ),
        );
      },
    );
  }
}
