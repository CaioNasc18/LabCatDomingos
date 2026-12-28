import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../servicos/servidor.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';

/*
PESSOA 5 (Robin) — Colocar trabalho em espera. O motivo é obrigatório.
O cliente passa a ver o estado "Em espera" e recebe uma notificação.
*/
class ColocarEmEspera extends StatefulWidget {
  const ColocarEmEspera({super.key, required this.trabalho});

  final Trabalho trabalho;

  @override
  State<ColocarEmEspera> createState() => _ColocarEmEsperaState();
}

class _ColocarEmEsperaState extends State<ColocarEmEspera> {
  final _servidor = const Servidor(url: urlApi);
  late TextEditingController _controladorMotivo;
  String _mensagem = '';

  @override
  void initState() {
    super.initState();
    _controladorMotivo = TextEditingController();
  }

  @override
  void dispose() {
    _controladorMotivo.dispose();
    super.dispose();
  }

  void _cancelar() {
    Navigator.pop(context, false);
  }

  Future<void> _confirmar() async {
    final motivo = _controladorMotivo.text.trim();
    if (motivo.isEmpty) {
      setState(() {
        _mensagem = 'O motivo da espera é obrigatório.';
      });
      return;
    }
    try {
      await _servidor.colocarEmEspera(widget.trabalho, motivo);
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
        titulo: 'Colocar em espera',
        subtitulo:
            '${widget.trabalho.codigoEncomenda} · ${widget.trabalho.tipo}',
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Cartao(
            filho: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.warning_amber, color: CoresLab.dourado),
                    SizedBox(width: 8),
                    TextoDestacado(texto: 'A produção será suspensa'),
                  ],
                ),
                SizedBox(height: 6),
                TextoSecundario(
                  texto: 'O cliente passa a ver o estado Em espera.',
                ),
              ],
            ),
          ),
          Cartao(
            filho: Column(
              children: [
                LinhaDado(rotulo: 'Etapa atual', valor: widget.trabalho.etapa),
                LinhaDado(rotulo: 'Paciente', valor: e.paciente),
              ],
            ),
          ),
          TextField(
            controller: _controladorMotivo,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Motivo da espera *'),
          ),
          const SizedBox(height: 8),
          Text(_mensagem, style: TextStyle(color: CoresLab.dourado)),
          const SizedBox(height: 16),
          BotaoPrincipal(texto: 'Colocar em espera', aoPressionar: _confirmar),
          const SizedBox(height: 10),
          BotaoComContorno(texto: 'Cancelar', aoPressionar: _cancelar),
        ],
      ),
    );
  }
}
