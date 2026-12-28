import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';
import '../cliente_nova/adicionar_ficheiro.dart';
import '../comum/ficheiros.dart';

/*
PESSOA 5 (Robin) — Consultar ficheiros de um trabalho (aberto em Executar trabalho).
Lista os ficheiros (da clínica e do laboratório) e permite acrescentar um.
*/
class FicheirosTrabalho extends StatefulWidget {
  const FicheirosTrabalho({super.key, required this.trabalho});

  final Trabalho trabalho;

  @override
  State<FicheirosTrabalho> createState() => _FicheirosTrabalhoState();
}

class _FicheirosTrabalhoState extends State<FicheirosTrabalho> {
  final _servidor = const Servidor(url: urlApi);

  Future<void> _adicionar() async {
    await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (context) => AdicionarFicheiroColaborador(
          codigoEncomenda: widget.trabalho.codigoEncomenda,
          etapa: widget.trabalho.etapa,
          idTrabalho: widget.trabalho.id,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.trabalho;
    final ficheiros = _servidor.ficheirosDoTrabalho(t);
    final itens = <Widget>[];
    if (ficheiros.isEmpty) {
      itens.add(const TextoSecundario(texto: 'Ainda não há ficheiros.'));
    }
    for (final f in ficheiros) {
      itens.add(OpcaoFicheiro(ficheiro: f, mostrarVisibilidade: true));
    }
    itens.add(const SizedBox(height: 20));
    itens.add(
      BotaoComContorno(texto: '+ Adicionar ficheiro', aoPressionar: _adicionar),
    );

    return Scaffold(
      appBar: MinhaAppBar(
        titulo: 'Ficheiros',
        subtitulo: '${t.codigoEncomenda} · ${t.tipo}',
      ),
      body: ListView(padding: const EdgeInsets.all(20), children: itens),
    );
  }
}
