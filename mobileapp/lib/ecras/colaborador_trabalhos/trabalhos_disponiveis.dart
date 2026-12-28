import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';
import 'detalhe_encomenda_colaborador.dart';

/*
PESSOA 4 (Flavio) — Separador Trabalhos Disponíveis.
Os trabalhos são agrupados por encomenda (Map).
Pesquisa por código (TextField).
*/
class TrabalhosDisponiveis extends StatefulWidget {
  const TrabalhosDisponiveis({super.key});

  @override
  State<TrabalhosDisponiveis> createState() => _TrabalhosDisponiveisState();
}

class _TrabalhosDisponiveisState extends State<TrabalhosDisponiveis> {
  final _servidor = const Servidor(url: urlApi);
  late Future<List<Trabalho>> _futuro;
  late TextEditingController _controladorPesquisa;
  String _pesquisa = '';

  @override
  void initState() {
    super.initState();
    _controladorPesquisa = TextEditingController();
    _futuro = _servidor.trabalhosDisponiveis();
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

  Future<void> _abrir(String codigo) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DetalheEncomendaColaborador(codigo: codigo),
      ),
    );
    setState(() {
      _futuro = _servidor.trabalhosDisponiveis();
    });
  }

  // Agrupa os trabalhos pelo código da encomenda
  Map<String, List<Trabalho>> _agrupar(List<Trabalho> lista) {
    final grupos = <String, List<Trabalho>>{};
    for (final t in lista) {
      if (_pesquisa.isEmpty ||
          t.codigoEncomenda.toLowerCase().contains(_pesquisa)) {
        if (grupos[t.codigoEncomenda] == null) {
          grupos[t.codigoEncomenda] = <Trabalho>[];
        }
        grupos[t.codigoEncomenda]!.add(t);
      }
    }
    return grupos;
  }

  Widget _cartaoEncomenda(String codigo, List<Trabalho> lista) {
    final encomenda = _servidor.encomendaDoTrabalho(lista[0]);
    final linhas = <Widget>[
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          TextoDestacado(texto: codigo),
          EtiquetaEstado(estado: _servidor.estadoEncomenda(codigo)),
        ],
      ),
      TextoSecundario(texto: '${encomenda.clinica} · ${encomenda.medico}'),
      const SizedBox(height: 6),
    ];
    for (final t in lista) {
      linhas.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              TextoDestacado(texto: t.tipo),
              EtiquetaEtapa(etapa: _servidor.textoEtapa(t)),
            ],
          ),
        ),
      );
    }
    linhas.add(
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextoSecundario(texto: 'Prazo: ${encomenda.prazo}'),
          BotaoSecundario(
            texto: 'Ver detalhes ›',
            aoPressionar: () => _abrir(codigo),
          ),
        ],
      ),
    );
    // O cartão inteiro abre os detalhes
    return Cartao(
      aoTocar: () => _abrir(codigo),
      filho: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: linhas,
      ),
    );
  }

  List<Widget> _construirItens(List<Trabalho> lista) {
    final grupos = _agrupar(lista);
    var total = 0;
    for (final g in grupos.values) {
      total += g.length;
    }
    final itens = <Widget>[
      TextField(
        controller: _controladorPesquisa,
        decoration: InputDecoration(
          labelText: 'Pesquisar por código de encomenda',
          suffixIcon: BotaoIcone(icone: Icons.search, aoPressionar: _pesquisar),
        ),
      ),
      const SizedBox(height: 8),
      TextoSecundario(texto: '$total trabalhos disponíveis'),
      const SizedBox(height: 8),
    ];
    for (final codigo in grupos.keys) {
      itens.add(_cartaoEncomenda(codigo, grupos[codigo]!));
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
