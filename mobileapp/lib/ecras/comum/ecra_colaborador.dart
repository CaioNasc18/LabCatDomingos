import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../servicos/basededados.dart';
import '../../servicos/dados_locais.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';
import '../colaborador_trabalhos/detalhe_encomenda_colaborador.dart';
import '../colaborador_trabalhos/inicio_colaborador.dart';
import '../colaborador_trabalhos/meus_trabalhos.dart';
import '../colaborador_trabalhos/trabalhos_disponiveis.dart';
import 'conta.dart';
import 'notificacoes.dart';

/*
PESSOA 1 (Neru) — Área do Colaborador, com NavigationBar de 5 destinos.
  Início, Disponíveis e Meus Trabalhos -> Pessoa 4 (Flavio)
  Notificações -> Pessoa 2 (Caio) | Perfil -> Pessoa 1 (Neru)
Todos os colaboradores têm as mesmas funcionalidades; o administrador
tem ainda Pedidos por aceitar e Nova encomenda (no Início).
*/
class EcraColaborador extends StatefulWidget {
  const EcraColaborador({super.key});

  @override
  State<EcraColaborador> createState() => _EcraColaboradorState();
}

class _EcraColaboradorState extends State<EcraColaborador> {
  int _indiceAtual = 0;
  int _versao = 0; // muda depois de puxar para atualizar

  // Puxar a lista para baixo: novo /sync/ e o separador volta a ler os dados
  Future<void> _atualizar() async {
    final erro = await Basededados().sincronizar();
    if (!mounted) return;
    setState(() {
      _versao++;
    });
    if (erro != null) mostrarMensagem(context, erro);
  }

  // O Início tem o nome de quem entrou
  List<String> get _titulos => <String>[
    colaboradorAtual,
    'Trabalhos Disponíveis',
    'Meus Trabalhos',
    'Notificações',
    'Conta',
  ];

  void _selecionarDestino(int index) {
    setState(() {
      _indiceAtual = index;
    });
  }

  void _abrirEncomenda(String codigo) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DetalheEncomendaColaborador(codigo: codigo),
      ),
    );
  }

  // Logout: termina a sessão local e volta ao login
  Future<void> _sair() async {
    await Basededados().terminarSessao();
    if (!mounted) return;
    context.go('/login');
  }

  Widget _construirCorpo() {
    switch (_indiceAtual) {
      case 0:
        return const InicioColaborador();
      case 1:
        return const TrabalhosDisponiveis();
      case 2:
        return const MeusTrabalhos();
      case 3:
        return ListaNotificacoes(
          perfil: 'colaborador',
          aoAbrir: _abrirEncomenda,
        );
      default:
        return PerfilColaborador(aoSair: _sair);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: _titulos[_indiceAtual],
        subtitulo: DadosLocais.eAdministrador
            ? 'Administrador'
            : 'Laboratório Catarina Domingos',
        acoes: [
          // Tema claro/escuro (a câmara abre-se dentro do trabalho;
          // as notificações estão na barra de baixo, com o número de não lidas)
          const BotaoTema(),
        ],
      ),
      body: Column(
        children: [
          // "N alterações por enviar" (só aparece se houver)
          AvisoPorEnviar(aoTentar: _atualizar),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _atualizar,
              color: CoresLab.dourado,
              child: KeyedSubtree(
                key: ValueKey('$_indiceAtual-$_versao'),
                child: _construirCorpo(),
              ),
            ),
          ),
        ],
      ),
      // Linha cinza por cima da barra, como no Figma
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: CoresLab.linha)),
        ),
        // Letra um pouco menor só aqui, para "Meus Trabalhos" caber numa linha
        child: NavigationBarTheme(
          data: NavigationBarTheme.of(context).copyWith(
            labelTextStyle: WidgetStateProperty.resolveWith(
              (estados) => TextStyle(
                fontSize: 9,
                letterSpacing: -0.2,
                color: estados.contains(WidgetState.selected)
                    ? CoresLab.creme
                    : CoresLab.secundario,
                fontWeight: estados.contains(WidgetState.selected)
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _indiceAtual,
            onDestinationSelected: _selecionarDestino,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Início',
              ),
              NavigationDestination(
                icon: Icon(Icons.layers_outlined),
                selectedIcon: Icon(Icons.layers),
                label: 'Disponíveis',
              ),
              NavigationDestination(
                icon: Icon(Icons.work_outline),
                selectedIcon: Icon(Icons.work),
                label: 'Meus Trabalhos',
              ),
              NavigationDestination(
                icon: IconeNotificacoes(),
                selectedIcon: IconeNotificacoes(selecionado: true),
                label: 'Notificações',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Perfil',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
