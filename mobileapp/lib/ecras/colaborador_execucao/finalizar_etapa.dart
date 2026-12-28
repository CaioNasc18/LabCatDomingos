import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';
import 'encaminhar_trabalho.dart';

/*
PESSOA 5 (Robin) — Finalizar etapa.
Depois de concluir a etapa, o colaborador escolhe:
  - encaminhar para um colega (ecrã Encaminhar trabalho), ou
  - deixar o trabalho disponível: todas as etapas que faltam ficam
    disponíveis e quem o assumir escolhe a etapa.
*/
class FinalizarEtapa extends StatefulWidget {
  const FinalizarEtapa({super.key, required this.trabalho});

  final Trabalho trabalho;

  @override
  State<FinalizarEtapa> createState() => _FinalizarEtapaState();
}

class _FinalizarEtapaState extends State<FinalizarEtapa> {
  final _servidor = const Servidor(url: urlApi);
  bool _encaminhar = true;

  void _escolherEncaminhar() {
    setState(() {
      _encaminhar = true;
    });
  }

  void _escolherDisponivel() {
    setState(() {
      _encaminhar = false;
    });
  }

  Future<void> _confirmar() async {
    if (_encaminhar) {
      final encaminhado = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) => EncaminharTrabalho(trabalho: widget.trabalho),
        ),
      );
      if (encaminhado == true && mounted) {
        Navigator.pop(context, true);
      }
      return;
    }
    try {
      await _servidor.finalizarEtapa(widget.trabalho);
    } on ErroApi catch (e) {
      if (mounted) mostrarMensagem(context, e.mensagem);
      return;
    }
    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  List<Widget> _construirItens() {
    final itens = <Widget>[
      Cartao(
        filho: Column(
          children: [
            LinhaDado(rotulo: 'Etapa', valor: widget.trabalho.etapa),
            LinhaDado(rotulo: 'Início', valor: widget.trabalho.inicio),
            LinhaDado(rotulo: 'Conclusão automática', valor: _servidor.agora()),
          ],
        ),
      ),
      const TituloSeccao(texto: 'Depois de concluir'),
      Row(
        children: [
          BotaoEscolha(
            texto: 'Encaminhar',
            selecionado: _encaminhar,
            aoPressionar: _escolherEncaminhar,
          ),
          BotaoEscolha(
            texto: 'Deixar disponível',
            selecionado: !_encaminhar,
            aoPressionar: _escolherDisponivel,
          ),
        ],
      ),
      TextoSecundario(
        texto: _encaminhar
            ? 'Escolhe a etapa seguinte e o colega que a vai executar.'
            : 'O trabalho volta aos disponíveis, com todas as etapas que '
                  'ainda faltam fazer.',
      ),
    ];
    itens.add(const SizedBox(height: 20));
    itens.add(
      BotaoPrincipal(texto: 'Confirmar conclusão', aoPressionar: _confirmar),
    );
    return itens;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: 'Finalizar etapa',
        subtitulo:
            '${widget.trabalho.codigoEncomenda} · ${widget.trabalho.tipo}',
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: _construirItens(),
      ),
    );
  }
}
