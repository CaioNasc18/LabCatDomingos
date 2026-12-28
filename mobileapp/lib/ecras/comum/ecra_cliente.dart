import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../servicos/basededados.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';
import '../cliente_consulta/detalhe_encomenda_cliente.dart';
import '../cliente_consulta/inicio_cliente.dart';
import '../cliente_consulta/lista_encomendas_cliente.dart';
import '../cliente_nova/passo1_dados.dart';
import 'conta.dart';
import 'notificacoes.dart';

/*
PESSOA 1 (Neru) — Área do Cliente, com NavigationBar de 5 destinos.
Cada separador é um widget de outra pessoa:
  Início e Encomendas -> Pessoa 2 (Caio) | Novo -> Pessoa 3 (Barbara)
  Notificações -> Pessoa 2 (Caio) | Perfil -> Pessoa 1 (Neru)
*/
class EcraCliente extends StatefulWidget {
  const EcraCliente({super.key});

  @override
  State<EcraCliente> createState() => _EcraClienteState();
}

class _EcraClienteState extends State<EcraCliente> {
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

  static const _titulos = <String>[
    'Clínica Dente',
    'Encomendas',
    'Nova Encomenda',
    'Notificações',
    'Conta',
  ];

  void _selecionarDestino(int index) {
    setState(() {
      _indiceAtual = index;
    });
  }

  void _novaEncomenda() {
    _selecionarDestino(2);
  }

  void _encomendaCriada() {
    _selecionarDestino(1);
  }

  void _abrirEncomenda(String codigo) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DetalheEncomendaCliente(codigo: codigo),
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
        return InicioCliente(aoNovaEncomenda: _novaEncomenda);
      case 1:
        return const ListaEncomendasCliente();
      case 2:
        return NovaEncomendaDados(aoTerminar: _encomendaCriada);
      case 3:
        return ListaNotificacoes(perfil: 'cliente', aoAbrir: _abrirEncomenda);
      default:
        return ContaCliente(aoSair: _sair);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // No separador Novo, a AppBar é a da nova encomenda (Passo X de 4)
      appBar: _indiceAtual == 2
          ? null
          : MinhaAppBar(
              titulo: _titulos[_indiceAtual],
              subtitulo: 'Área do cliente',
              acoes: [const BotaoTema()],
            ),
      body: _indiceAtual == 2
          ? _construirCorpo()
          : Column(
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
              icon: Icon(Icons.assignment_outlined),
              selectedIcon: Icon(Icons.assignment),
              label: 'Encomendas',
            ),
            NavigationDestination(
              icon: Icon(Icons.add_circle_outline),
              selectedIcon: Icon(Icons.add_circle),
              label: 'Novo',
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
    );
  }
}
