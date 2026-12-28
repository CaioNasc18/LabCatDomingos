import 'package:flutter/material.dart';

import '../../modelos/encomenda.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';

/*
PESSOA 2 (Caio) — Cartão de uma encomenda nas listas do cliente.
O cliente vê apenas o estado, nunca as etapas.
*/
class CartaoEncomendaCliente extends StatelessWidget {
  const CartaoEncomendaCliente({
    super.key,
    required this.encomenda,
    required this.aoAbrir,
  });

  final Encomenda encomenda;
  final VoidCallback aoAbrir;

  static const _servidor = Servidor(url: urlApi);

  @override
  Widget build(BuildContext context) {
    // O cartão inteiro abre (o botão fica como indicação)
    return Cartao(
      aoTocar: aoAbrir,
      filho: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              TextoDestacado(texto: encomenda.codigo),
              EtiquetaEstado(
                estado: _servidor.estadoEncomenda(encomenda.codigo),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextoDestacado(texto: encomenda.paciente, tamanho: 16),
          TextoSecundario(texto: encomenda.medico),
          const SizedBox(height: 4),
          Text(
            _servidor.resumoTrabalhos(encomenda.codigo),
            style: const TextStyle(fontSize: 12),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextoSecundario(texto: 'Prazo: ${encomenda.prazo}'),
              BotaoSecundario(texto: 'Ver detalhes ›', aoPressionar: aoAbrir),
            ],
          ),
        ],
      ),
    );
  }
}
