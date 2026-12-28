import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';

/*
PESSOA 5 (Robin) — Histórico das etapas de um trabalho (colaborador).
Primeiro a etapa em curso (se houver), depois as concluídas, da mais
recente para a mais antiga: quem fez, início, fim, duração e as
observações escritas ao finalizar. Sem numeração (as etapas não têm
ordem obrigatória).
*/
class HistoricoEtapas extends StatelessWidget {
  const HistoricoEtapas({super.key, required this.trabalho});

  final Trabalho trabalho;

  Widget _cartaoConcluida(EtapaConcluida c) => Cartao(
    filho: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.check_circle_outline, color: CoresLab.dourado, size: 20),
            const SizedBox(width: 8),
            Expanded(child: TextoDestacado(texto: c.etapa)),
            if (c.duracao.isNotEmpty) TextoSecundario(texto: c.duracao),
          ],
        ),
        const SizedBox(height: 6),
        LinhaDado(rotulo: 'Colaborador', valor: c.colaborador),
        LinhaDado(rotulo: 'Início', valor: c.inicio),
        LinhaDado(rotulo: 'Fim', valor: c.fim),
        if (c.observacoes.isNotEmpty) ...[
          const SizedBox(height: 6),
          TextoSecundario(texto: c.observacoes),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final itens = <Widget>[];
    if (trabalho.idExecucao != null && trabalho.etapa.isNotEmpty) {
      itens.add(const TituloSeccao(texto: 'Em curso'));
      itens.add(
        Cartao(
          filho: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.timelapse, color: CoresLab.dourado, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: TextoDestacado(texto: trabalho.etapa)),
                ],
              ),
              const SizedBox(height: 6),
              LinhaDado(
                rotulo: 'Colaborador',
                valor: trabalho.responsavel ?? '-',
              ),
              LinhaDado(rotulo: 'Início', valor: trabalho.inicio),
            ],
          ),
        ),
      );
    }
    itens.add(const TituloSeccao(texto: 'Concluídas'));
    if (trabalho.concluidas.isEmpty) {
      itens.add(const TextoSecundario(texto: 'Ainda nenhuma etapa concluída.'));
    }
    // Mais recente primeiro
    for (final c in trabalho.concluidas.reversed) {
      itens.add(_cartaoConcluida(c));
    }
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: 'Histórico das etapas',
        subtitulo: '${trabalho.tipo} · ${trabalho.codigoEncomenda}',
      ),
      body: ListView(padding: const EdgeInsets.all(20), children: itens),
    );
  }
}
