import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../servicos/servidor.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';

/*
PESSOA 5 (Robin) — Concluir trabalho.
Um trabalho pode ser concluído em qualquer etapa.
*/
class ConcluirTrabalho extends StatefulWidget {
  const ConcluirTrabalho({super.key, required this.trabalho});

  final Trabalho trabalho;

  @override
  State<ConcluirTrabalho> createState() => _ConcluirTrabalhoState();
}

class _ConcluirTrabalhoState extends State<ConcluirTrabalho> {
  final _servidor = const Servidor(url: urlApi);
  late TextEditingController _controladorObservacao;

  @override
  void initState() {
    super.initState();
    _controladorObservacao = TextEditingController();
  }

  @override
  void dispose() {
    _controladorObservacao.dispose();
    super.dispose();
  }

  void _cancelar() {
    Navigator.pop(context, false);
  }

  Future<void> _confirmar() async {
    try {
      await _servidor.concluirTrabalho(
        widget.trabalho,
        _controladorObservacao.text.trim(),
      );
    } on ErroApi catch (e) {
      if (mounted) mostrarMensagem(context, e.mensagem);
      return;
    }
    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = _servidor.encomendaDoTrabalho(widget.trabalho);
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: widget.trabalho.tipo,
        subtitulo: widget.trabalho.codigoEncomenda,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Cartao(
            filho: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TextoSecundario(texto: 'ETAPA ATUAL', tamanho: 10),
                Text(
                  widget.trabalho.etapa,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: CoresLab.dourado,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.check_circle_outline, size: 48),
          const SizedBox(height: 10),
          const Text(
            'Concluir este trabalho?',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              '${widget.trabalho.codigoEncomenda} · ${widget.trabalho.tipo} · '
              '${e.paciente}',
            ),
          ),
          const SizedBox(height: 6),
          const TextoSecundario(
            texto:
                'O estado passa a Concluído e o trabalho deixa de aparecer '
                'em Meus trabalhos. Pode ser concluído em qualquer etapa.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controladorObservacao,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Observações finais'),
          ),
          const SizedBox(height: 20),
          BotaoPrincipal(
            texto: 'Confirmar conclusão',
            aoPressionar: _confirmar,
          ),
          const SizedBox(height: 10),
          BotaoComContorno(texto: 'Cancelar', aoPressionar: _cancelar),
        ],
      ),
    );
  }
}
