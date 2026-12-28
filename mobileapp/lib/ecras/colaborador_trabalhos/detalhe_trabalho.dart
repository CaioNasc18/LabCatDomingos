import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';
import '../colaborador_execucao/historico_etapas.dart';
import '../colaborador_execucao/ver_odontograma.dart';
import 'assumir_trabalho.dart';
import 'cartao_trabalho.dart';

/*
PESSOA 4 (Flavio) — Detalhe de um trabalho (antes de o assumir).
Mostra as etapas já concluídas (sem numeração) e a etapa disponível.
*/
class DetalheTrabalho extends StatelessWidget {
  const DetalheTrabalho({super.key, required this.trabalho});

  final Trabalho trabalho;

  static const _servidor = Servidor(url: urlApi);

  Future<void> _assumir(BuildContext context) async {
    final assumido = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => AssumirTrabalho(trabalho: trabalho),
      ),
    );
    if (assumido == true && context.mounted) {
      Navigator.pop(context, true);
    }
  }

  List<Widget> _construirItens(BuildContext context) {
    final e = _servidor.encomendaDoTrabalho(trabalho);
    final itens = <Widget>[
      Row(
        children: [
          EtiquetaEstado(estado: textoEstadoTrabalho(trabalho.estado)),
        ],
      ),
      const SizedBox(height: 10),
      Cartao(
        filho: Column(
          children: [
            LinhaDado(rotulo: 'Paciente', valor: e.paciente),
            LinhaDado(rotulo: 'Idade', valor: '${e.idadePaciente} anos'),
            LinhaDado(rotulo: 'Cor', valor: e.cor),
            LinhaDado(rotulo: 'Médico', valor: e.medico),
            LinhaDado(rotulo: 'Próxima consulta', valor: e.proximaConsulta),
          ],
        ),
      ),
      const TituloSeccao(texto: 'Trabalho'),
      Cartao(
        filho: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextoDestacado(texto: trabalho.tipo),
            TextoSecundario(
              texto:
                  '${trabalho.natureza} · dentes ${resumoDentes(trabalho.dentes)}',
            ),
          ],
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.grid_view),
        title: const Text('Ver odontograma'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => VerOdontograma(trabalho: trabalho),
          ),
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.history),
        title: const Text('Histórico das etapas'),
        subtitle: Text('${trabalho.concluidas.length} concluída(s)'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => HistoricoEtapas(trabalho: trabalho),
          ),
        ),
      ),
      const TituloSeccao(texto: 'Etapas concluídas'),
    ];
    if (trabalho.concluidas.isEmpty) {
      itens.add(const TextoSecundario(texto: 'Ainda nenhuma etapa concluída.'));
    }
    for (final c in trabalho.concluidas) {
      itens.add(
        ListTile(
          leading: const Icon(Icons.check_circle_outline),
          title: Text(c.etapa),
          subtitle: Text('${c.data} · ${c.colaborador}'),
        ),
      );
    }
    itens.add(const Divider(height: 30));
    if (_servidor.podeAssumir(trabalho)) {
      itens.add(
        Row(
          children: [
            const TextoSecundario(texto: 'Disponível:  '),
            EtiquetaEtapa(etapa: _servidor.textoEtapa(trabalho)),
          ],
        ),
      );
      itens.add(const SizedBox(height: 20));
      itens.add(
        BotaoPrincipal(
          texto: 'Assumir Trabalho',
          aoPressionar: () => _assumir(context),
        ),
      );
    } else {
      itens.add(
        TextoSecundario(
          texto:
              'Responsável: ${trabalho.responsavel ?? '-'} · '
              'etapa ${trabalho.etapa}',
        ),
      );
    }
    return itens;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: trabalho.tipo,
        subtitulo: trabalho.codigoEncomenda,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: _construirItens(context),
      ),
    );
  }
}
