import 'package:flutter/material.dart';

import '../../modelos/encomenda.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';
import 'cartao_encomenda.dart';
import 'detalhe_encomenda_cliente.dart';

/*
PESSOA 2 (Caio) — Separador Início do Cliente.
Resumo por estado, botão "+ Nova Encomenda" e encomendas recentes.
*/
class InicioCliente extends StatefulWidget {
  const InicioCliente({super.key, required this.aoNovaEncomenda});

  final VoidCallback aoNovaEncomenda;

  @override
  State<InicioCliente> createState() => _InicioClienteState();
}

class _InicioClienteState extends State<InicioCliente> {
  final _servidor = const Servidor(url: urlApi);
  late Future<List<Encomenda>> _futuro;

  @override
  void initState() {
    super.initState();
    _futuro = _servidor.encomendasDoCliente();
  }

  // Abre o detalhe e, ao voltar, volta a pedir os dados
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

  int _contar(List<Encomenda> lista, String estado) {
    var total = 0;
    for (final e in lista) {
      if (_servidor.estadoEncomenda(e.codigo) == estado) {
        total++;
      }
    }
    return total;
  }

  List<Widget> _construirItens(List<Encomenda> lista) {
    final itens = <Widget>[
      CartaoResumo(
        numeros: [
          NumeroResumo(
            valor: _contar(lista, 'Por iniciar'),
            legenda: 'Por iniciar',
          ),
          NumeroResumo(
            valor: _contar(lista, 'Em processamento'),
            legenda: 'Em proc.',
          ),
          NumeroResumo(
            valor: _contar(lista, 'Em espera'),
            legenda: 'Em espera',
          ),
          NumeroResumo(
            valor: _contar(lista, 'Concluído'),
            legenda: 'Concluídos',
          ),
        ],
      ),
      BotaoPrincipal(
        texto: '+ Nova Encomenda',
        aoPressionar: widget.aoNovaEncomenda,
      ),
      const TituloSeccao(texto: 'Encomendas recentes'),
    ];
    var mostradas = 0;
    for (final e in lista) {
      if (mostradas < 3) {
        itens.add(
          CartaoEncomendaCliente(encomenda: e, aoAbrir: () => _abrir(e)),
        );
        mostradas++;
      }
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
