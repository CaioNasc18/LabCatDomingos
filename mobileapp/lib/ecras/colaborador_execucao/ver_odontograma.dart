import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../widgets/widgets_comuns.dart';
import '../cliente_nova/odontograma.dart';

/*
PESSOA 5 (Robin) — Ver odontograma (colaborador): os dentes do trabalho
assinalados a dourado, só para consulta (não se pode alterar).
*/
class VerOdontograma extends StatelessWidget {
  const VerOdontograma({super.key, required this.trabalho});

  final Trabalho trabalho;

  // "11, 12, 21" → [11, 12, 21]
  List<int> _dentes() {
    final lista = <int>[];
    for (final parte in trabalho.dentes.split(',')) {
      final n = int.tryParse(parte.trim());
      if (n != null) lista.add(n);
    }
    return lista;
  }

  @override
  Widget build(BuildContext context) {
    final dentes = _dentes();
    return Scaffold(
      appBar: MinhaAppBar(titulo: 'Odontograma', subtitulo: trabalho.tipo),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Cartao(
            filho: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextoDestacado(texto: trabalho.codigoEncomenda),
                const SizedBox(height: 4),
                TextoSecundario(
                  texto:
                      '${dentes.length} dente(s) · '
                      '${resumoDentes(trabalho.dentes)}',
                ),
              ],
            ),
          ),
          Odontograma(selecionados: dentes, soLeitura: true),
          const TextoSecundario(
            texto: 'Notação FDI. A dourado: dentes deste trabalho.',
          ),
        ],
      ),
    );
  }
}
