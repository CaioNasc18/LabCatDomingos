import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../servicos/dados_locais.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';
import '../colaborador_execucao/executar_trabalho.dart';

/*
PESSOA 4 (Flavio) — Assumir trabalho: o colaborador escolhe a etapa a executar.
As etapas aparecem sem numeração (não têm ordem obrigatória).
Depois de confirmar, abre o Executar trabalho (Pessoa 5 (Robin)).
*/
class AssumirTrabalho extends StatefulWidget {
  const AssumirTrabalho({super.key, required this.trabalho});

  final Trabalho trabalho;

  @override
  State<AssumirTrabalho> createState() => _AssumirTrabalhoState();
}

class _AssumirTrabalhoState extends State<AssumirTrabalho> {
  final _servidor = const Servidor(url: urlApi);
  late String _etapa;
  bool _aConfirmar = false;

  @override
  void initState() {
    super.initState();
    // Começa na primeira etapa que falta; o colaborador pode escolher outra
    final porFazer = _servidor.etapasPorExecutar(widget.trabalho);
    _etapa = porFazer.contains(widget.trabalho.etapa)
        ? widget.trabalho.etapa
        : (porFazer.isEmpty ? '' : porFazer[0]);
  }

  void _escolherEtapa(String etapa) {
    setState(() {
      _etapa = etapa;
    });
  }

  Future<void> _confirmar() async {
    setState(() {
      _aConfirmar = true;
    });
    try {
      await _servidor.assumirTrabalho(widget.trabalho, _etapa);
    } on ErroApi catch (e) {
      if (!mounted) return;
      setState(() {
        _aConfirmar = false;
      });
      mostrarMensagem(context, e.mensagem);
      return;
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ExecutarTrabalho(trabalho: widget.trabalho),
      ),
    );
    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  List<Widget> _construirItens() {
    final e = _servidor.encomendaDoTrabalho(widget.trabalho);
    final itens = <Widget>[
      Cartao(
        filho: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextoDestacado(texto: widget.trabalho.tipo, tamanho: 16),
            LinhaDado(rotulo: 'Paciente', valor: e.paciente),
            LinhaDado(
              rotulo: 'Dentes',
              valor: resumoDentes(widget.trabalho.dentes),
            ),
          ],
        ),
      ),
      const TituloSeccao(texto: 'Selecionar etapa'),
    ];
    final porFazer = _servidor.etapasPorExecutar(widget.trabalho);
    // Sem etapas para escolher: explica porquê em vez de deixar confirmar
    if (porFazer.isEmpty) {
      final semProcesso = DadosLocais.etapasDoTipo(
        widget.trabalho.idTipo,
      ).isEmpty;
      itens.add(
        Cartao(
          filho: TextoSecundario(
            texto: semProcesso
                ? 'O tipo "${widget.trabalho.tipo}" não tem etapas definidas. '
                      'O administrador tem de ativar um processo com etapas '
                      'para este tipo de trabalho no backoffice.'
                : 'Já não há etapas de produção por fazer neste trabalho. '
                      'Faturação e envio final só aparecem depois de o '
                      'trabalho ser concluído.',
          ),
        ),
      );
      return itens;
    }
    for (final etapa in porFazer) {
      itens.add(
        OpcaoLista(
          texto: etapa,
          selecionada: _etapa == etapa,
          aoTocar: () => _escolherEtapa(etapa),
        ),
      );
    }
    itens.add(
      Cartao(
        filho: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('A etapa $_etapa será atribuída a $colaboradorAtual.'),
            const SizedBox(height: 4),
            TextoSecundario(texto: 'Início a registar: ${_servidor.agora()}'),
          ],
        ),
      ),
    );
    itens.add(
      BotaoPrincipal(
        texto: _aConfirmar ? 'A confirmar...' : 'Confirmar e iniciar etapa',
        aoPressionar: _aConfirmar ? null : _confirmar,
      ),
    );
    return itens;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: 'Assumir trabalho',
        subtitulo: widget.trabalho.codigoEncomenda,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: _construirItens(),
      ),
    );
  }
}
