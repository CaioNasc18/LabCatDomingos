import 'package:flutter/material.dart';

import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';

/*
PESSOA 3 (Barbara) — Encomenda criada com sucesso (último passo da nova encomenda).
"Ver Encomenda" abre o detalhe (ecrã da Pessoa 2 (Caio)); "Voltar" vai para a
lista de encomendas.
*/
class EncomendaCriada extends StatelessWidget {
  const EncomendaCriada({
    super.key,
    required this.codigo,
    required this.aoVerEncomenda,
    required this.aoVoltar,
  });

  final String codigo;
  final VoidCallback aoVerEncomenda;
  final VoidCallback aoVoltar;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 80, 20, 20),
      children: [
        Icon(Icons.check_circle_outline, size: 90, color: CoresLab.dourado),
        const SizedBox(height: 24),
        const Text(
          'Encomenda criada com sucesso',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 24),
        Cartao(
          filho: Column(
            children: [
              LinhaDado(rotulo: 'Encomenda', valor: codigo),
              const LinhaDado(rotulo: 'Estado', valor: 'Por iniciar'),
            ],
          ),
        ),
        const Center(
          child: TextoSecundario(
            texto: 'Será notificado quando o laboratório aceitar o pedido.',
          ),
        ),
        const SizedBox(height: 40),
        BotaoPrincipal(texto: 'Ver Encomenda', aoPressionar: aoVerEncomenda),
        const SizedBox(height: 10),
        BotaoComContorno(texto: 'Voltar', aoPressionar: aoVoltar),
      ],
    );
  }
}
