import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';
import '../colaborador_execucao/executar_trabalho.dart';
import 'assumir_trabalho.dart';
import 'cartao_trabalho.dart';

/*
PESSOA 4 (Flavio) — Separador Meus Trabalhos.
Filtro por estado (botões de escolha) e pesquisa por código.
"Abrir" leva ao ecrã Executar trabalho (Pessoa 5 (Robin)), ou a Assumir trabalho
se o trabalho foi encaminhado e ainda não tem etapa em curso.
*/
class MeusTrabalhos extends StatefulWidget {
  const MeusTrabalhos({super.key});

  @override
  State<MeusTrabalhos> createState() => _MeusTrabalhosState();
}

class _MeusTrabalhosState extends State<MeusTrabalhos> {
  final _servidor = const Servidor(url: urlApi);
  late Future<List<Trabalho>> _futuro;
  late TextEditingController _controladorPesquisa;
  String _pesquisa = '';
  String _filtro = ''; // '' = todos

  @override
  void initState() {
    super.initState();
    _controladorPesquisa = TextEditingController();
    _futuro = _servidor.meusTrabalhos();
  }

  @override
  void dispose() {
    _controladorPesquisa.dispose();
    super.dispose();
  }

  void _pesquisar() {
    setState(() {
      _pesquisa = _controladorPesquisa.text.trim().toLowerCase();
    });
  }

  void _filtrarTodos() {
    setState(() {
      _filtro = '';
    });
  }

  void _filtrarExecucao() {
    setState(() {
      _filtro = EstadoTrabalho.execucao;
    });
  }

  void _filtrarEspera() {
    setState(() {
      _filtro = EstadoTrabalho.espera;
    });
  }

  Future<void> _abrir(Trabalho trabalho) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        // Encaminhado para mim e ainda sem etapa em curso: primeiro assumir
        builder: (context) => trabalho.estado == EstadoTrabalho.disponivel
            ? AssumirTrabalho(trabalho: trabalho)
            : ExecutarTrabalho(trabalho: trabalho),
      ),
    );
    setState(() {
      _futuro = _servidor.meusTrabalhos();
    });
  }

  List<Widget> _construirItens(List<Trabalho> lista) {
    final itens = <Widget>[
      TextField(
        controller: _controladorPesquisa,
        decoration: InputDecoration(
          labelText: 'Pesquisar por código de encomenda',
          suffixIcon: BotaoIcone(icone: Icons.search, aoPressionar: _pesquisar),
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          BotaoEscolha(
            texto: 'Todos',
            selecionado: _filtro.isEmpty,
            aoPressionar: _filtrarTodos,
          ),
          BotaoEscolha(
            texto: 'Execução',
            selecionado: _filtro == EstadoTrabalho.execucao,
            aoPressionar: _filtrarExecucao,
          ),
          BotaoEscolha(
            texto: 'Espera',
            selecionado: _filtro == EstadoTrabalho.espera,
            aoPressionar: _filtrarEspera,
          ),
        ],
      ),
    ];
    var mostrados = 0;
    for (final t in lista) {
      final passaFiltro = _filtro.isEmpty || t.estado == _filtro;
      final passaPesquisa =
          _pesquisa.isEmpty ||
          t.codigoEncomenda.toLowerCase().contains(_pesquisa);
      if (passaFiltro && passaPesquisa) {
        itens.add(
          CartaoTrabalho(
            trabalho: t,
            textoBotao: 'Abrir ›',
            aoAbrir: () => _abrir(t),
          ),
        );
        mostrados++;
      }
    }
    if (mostrados == 0) {
      itens.add(
        const Center(
          child: TextoSecundario(texto: 'Sem trabalhos neste filtro.'),
        ),
      );
    }
    return itens;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Trabalho>>(
      future: _futuro,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return ListView(
            padding: const EdgeInsets.all(20),
            children: _construirItens(snapshot.data!),
          );
        } else if (snapshot.hasError) {
          return const ErroDados();
        }
        return const AguardaDados();
      },
    );
  }
}
