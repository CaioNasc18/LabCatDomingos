import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../widgets/widgets_comuns.dart';
import '../cliente_consulta/notas_encomenda.dart';
import 'nova_nota.dart';

/*
PESSOA 5 (Robin) — Notas do trabalho (aberto em Executar trabalho).
Junta num só ecrã a lista das notas da encomenda (internas, visíveis para
o cliente e as da clínica) e o botão para escrever uma nota nova.
Depois de escrever, a lista é recarregada.
*/
class NotasTrabalho extends StatefulWidget {
  const NotasTrabalho({super.key, required this.trabalho});

  final Trabalho trabalho;

  @override
  State<NotasTrabalho> createState() => _NotasTrabalhoState();
}

class _NotasTrabalhoState extends State<NotasTrabalho> {
  int _versao = 0; // muda para a lista de notas ser recarregada

  Future<void> _adicionarNota() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => NovaNota(trabalho: widget.trabalho),
      ),
    );
    if (!mounted) return;
    setState(() {
      _versao++;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: 'Notas',
        subtitulo: widget.trabalho.codigoEncomenda,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: BotaoComContorno(
              texto: '+ Adicionar nota',
              aoPressionar: _adicionarNota,
            ),
          ),
          Expanded(
            child: ListaNotas(
              key: ValueKey(_versao),
              codigo: widget.trabalho.codigoEncomenda,
              paraCliente: false,
            ),
          ),
        ],
      ),
    );
  }
}
