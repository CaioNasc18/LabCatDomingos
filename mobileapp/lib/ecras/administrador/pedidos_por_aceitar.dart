import 'package:flutter/material.dart';

import '../../modelos/encomenda.dart';
import '../../servicos/basededados.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';
import 'aceitar_pedido.dart';

/*
PESSOA 4 (Flavio) — ADMINISTRADOR — Pedidos por aceitar (encomendas "Em avaliação").
Igual à lista do backoffice (vw_pedidos_por_aceitar). Tocar num pedido
abre o ecrã Aceitar pedido. Puxar para baixo sincroniza.
*/
class PedidosPorAceitar extends StatefulWidget {
  const PedidosPorAceitar({super.key});

  @override
  State<PedidosPorAceitar> createState() => _PedidosPorAceitarState();
}

class _PedidosPorAceitarState extends State<PedidosPorAceitar> {
  final _servidor = const Servidor(url: urlApi);
  List<Encomenda> _pedidos = [];

  @override
  void initState() {
    super.initState();
    _pedidos = _servidor.pedidosPorAceitar();
  }

  Future<void> _atualizar() async {
    final erro = await Basededados().sincronizar();
    if (!mounted) return;
    setState(() {
      _pedidos = _servidor.pedidosPorAceitar();
    });
    if (erro != null) mostrarMensagem(context, erro);
  }

  Future<void> _abrir(Encomenda e) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => AceitarPedido(encomenda: e)),
    );
    if (!mounted) return;
    setState(() {
      _pedidos = _servidor.pedidosPorAceitar();
    });
  }

  Widget _cartao(Encomenda e) {
    final trabalhos = _servidor.tiposDaEncomenda(e.codigo);
    // O cartão inteiro abre o pedido
    return Cartao(
      aoTocar: () => _abrir(e),
      filho: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextoDestacado(texto: e.codigo),
              TextoSecundario(texto: e.dataCriacao),
            ],
          ),
          const SizedBox(height: 4),
          Text(e.clinica),
          TextoSecundario(texto: 'Paciente: ${e.paciente}'),
          const SizedBox(height: 4),
          TextoSecundario(texto: trabalhos),
          const SizedBox(height: 6),
          const Align(
            alignment: Alignment.centerRight,
            child: TextoDestacado(texto: 'Analisar ›'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: 'Pedidos por aceitar',
        subtitulo: '${_pedidos.length} em avaliação',
      ),
      body: RefreshIndicator(
        onRefresh: _atualizar,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            for (final e in _pedidos) _cartao(e),
            if (_pedidos.isEmpty)
              const Center(
                child: TextoSecundario(texto: 'Não há pedidos por aceitar.'),
              ),
          ],
        ),
      ),
    );
  }
}
