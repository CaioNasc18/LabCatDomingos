import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';

/*
PESSOA 4 (Flavio) — Cartão de um trabalho nas listas do colaborador.
*/

// Texto do estado interno de um trabalho
String textoEstadoTrabalho(String estado) {
  switch (estado) {
    case EstadoTrabalho.execucao:
      return 'Em execução';
    case EstadoTrabalho.espera:
      return 'Em espera';
    case EstadoTrabalho.concluido:
      return 'Concluído';
    case EstadoTrabalho.avaliacao:
      return 'Por aceitar';
    default:
      return 'Disponível';
  }
}

class CartaoTrabalho extends StatelessWidget {
  const CartaoTrabalho({
    super.key,
    required this.trabalho,
    required this.textoBotao,
    required this.aoAbrir,
  });

  final Trabalho trabalho;
  final String textoBotao;
  final VoidCallback aoAbrir;

  static const _servidor = Servidor(url: urlApi);

  @override
  Widget build(BuildContext context) {
    final encomenda = _servidor.encomendaDoTrabalho(trabalho);
    final linhas = <Widget>[
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          TextoDestacado(texto: trabalho.codigoEncomenda),
          EtiquetaEstado(estado: textoEstadoTrabalho(trabalho.estado)),
        ],
      ),
      const SizedBox(height: 6),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          TextoDestacado(texto: trabalho.tipo, tamanho: 16),
          EtiquetaEtapa(etapa: _servidor.textoEtapa(trabalho)),
        ],
      ),
      const SizedBox(height: 4),
      TextoSecundario(texto: '${encomenda.clinica} · ${encomenda.paciente}'),
    ];
    if (trabalho.estado == EstadoTrabalho.espera) {
      linhas.add(const SizedBox(height: 4));
      linhas.add(
        Text(
          'Motivo: ${trabalho.motivoEspera}',
          style: const TextStyle(fontSize: 12),
        ),
      );
    }
    linhas.add(
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextoSecundario(texto: 'Prazo: ${encomenda.prazo}'),
          BotaoSecundario(texto: textoBotao, aoPressionar: aoAbrir),
        ],
      ),
    );
    // O cartão inteiro abre (o botão fica como indicação)
    return Cartao(
      aoTocar: aoAbrir,
      filho: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: linhas,
      ),
    );
  }
}
