import 'package:flutter/material.dart';

import '../../modelos/encomenda.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';
import 'cartao_encomenda.dart';
import 'detalhe_encomenda_cliente.dart';

/*
PESSOA 2 (Caio) — Separador Encomendas do Cliente.
Pesquisa por código ou paciente e lista das encomendas.
*/
class ListaEncomendasCliente extends StatefulWidget {
  const ListaEncomendasCliente({super.key});

  @override
  State<ListaEncomendasCliente> createState() => _ListaEncomendasClienteState();
}

class _ListaEncomendasClienteState extends State<ListaEncomendasCliente> {
  final _servidor = const Servidor(url: urlApi);
  late Future<List<Encomenda>> _futuro;
  late TextEditingController _controladorPesquisa;
  String _pesquisa = '';

  @override
  void initState() {
    super.initState();
    _controladorPesquisa = TextEditingController();
    _futuro = _servidor.encomendasDoCliente();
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

  Future<void> _abrir(Encomenda encomenda) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DetalheEncomendaCliente(codigo: encomenda.codigo),
      ),
    );
    setState(() {
      _futuro = _servidor.encomendasDoCliente();
    });
  }

  List<Encomenda> _filtrar(List<Encomenda> todas) {
    final lista = <Encomenda>[];
    for (final e in todas) {
      final texto = '${e.codigo} ${e.paciente}'.toLowerCase();
      if (_pesquisa.isEmpty || texto.contains(_pesquisa)) {
        lista.add(e);
      }
    }
    return lista;
  }

  // Pesquisa e cartões numa só lista com scroll: quando o teclado abre,
  // a lista encolhe e continua a deslizar (sem faixas de overflow).
  List<Widget> _construirItens(List<Encomenda> lista) {
    final itens = <Widget>[
      TextField(
        controller: _controladorPesquisa,
        textInputAction: TextInputAction.search,
        onSubmitted: (texto) => _pesquisar(),
        decoration: InputDecoration(
          labelText: 'Pesquisar por código ou paciente',
          suffixIcon: BotaoIcone(icone: Icons.search, aoPressionar: _pesquisar),
        ),
      ),
      const SizedBox(height: 12),
    ];
    for (final e in lista) {
      itens.add(CartaoEncomendaCliente(encomenda: e, aoAbrir: () => _abrir(e)));
    }
    if (lista.isEmpty) {
      itens.add(const Center(child: TextoSecundario(texto: 'Sem encomendas.')));
    }
    return itens;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Encomenda>>(
      future: _futuro,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            children: _construirItens(_filtrar(snapshot.data!)),
          );
        } else if (snapshot.hasError) {
          return const ErroDados();
        }
        return const AguardaDados();
      },
    );
  }
}
