import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../servicos/dados_locais.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';
import 'rascunho_encomenda.dart';

/*
PESSOA 3 (Barbara) — Nova encomenda, passo 4: Confirmar.
Mostra o resumo e cria a encomenda através da classe Servidor.
Para corrigir um dado, volta-se atrás com a seta da AppBar.
*/
class Passo4Confirmar extends StatefulWidget {
  const Passo4Confirmar({
    super.key,
    required this.rascunho,
    required this.aoCriada,
  });

  final RascunhoEncomenda rascunho;
  final void Function(String codigo) aoCriada;

  @override
  State<Passo4Confirmar> createState() => _Passo4ConfirmarState();
}

class _Passo4ConfirmarState extends State<Passo4Confirmar> {
  final _servidor = const Servidor(url: urlApi);
  bool _aCriar = false;

  Future<void> _concluir() async {
    setState(() {
      _aCriar = true;
    });
    final r = widget.rascunho;
    final novos = <Trabalho>[];
    for (final t in r.trabalhos) {
      novos.add(
        Trabalho(
          id: 0,
          codigoEncomenda: '',
          tipo: t.tipo,
          natureza: t.natureza,
          dentes: t.dentes,
          etapa: '',
          estado: EstadoTrabalho.disponivel,
        ),
      );
    }
    final String codigo;
    try {
      codigo = await _servidor.criarEncomenda(
        medico: r.medico,
        paciente: r.paciente,
        idadePaciente: int.parse(r.idade),
        sexoPaciente: r.sexo,
        cor: r.cor,
        proximaConsulta: r.proximaConsulta,
        notaExtra: r.notaExtra,
        ficheiros: r.ficheiros,
        novosTrabalhos: novos,
        idCliente: r.idCliente,
      );
    } on ErroApi catch (e) {
      if (!mounted) return;
      setState(() {
        _aCriar = false;
      });
      mostrarMensagem(context, e.mensagem);
      return;
    }
    if (!mounted) return;
    widget.aoCriada(codigo);
  }

  List<Widget> _construirItens() {
    final r = widget.rascunho;
    final itens = <Widget>[
      const IndicadorPassos(atual: 4),
      const TituloSeccao(texto: 'Dados'),
      Cartao(
        filho: Column(
          children: [
            LinhaDado(
              rotulo: 'Cliente',
              valor: widget.rascunho.clinica.isEmpty
                  ? clienteAtual
                  : widget.rascunho.clinica,
            ),
            LinhaDado(rotulo: 'Médico', valor: r.medico),
            LinhaDado(rotulo: 'Paciente', valor: r.paciente),
            LinhaDado(rotulo: 'Idade', valor: '${r.idade} anos'),
            LinhaDado(rotulo: 'Sexo', valor: r.sexo),
            LinhaDado(rotulo: 'Cor', valor: r.cor),
            LinhaDado(
              rotulo: 'Próxima consulta',
              valor: r.proximaConsulta.isEmpty ? '-' : r.proximaConsulta,
            ),
          ],
        ),
      ),
      const TituloSeccao(texto: 'Trabalhos'),
    ];
    for (final t in r.trabalhos) {
      itens.add(
        Cartao(
          filho: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextoDestacado(texto: t.tipo),
              TextoSecundario(
                texto: '${t.natureza} · dentes ${resumoDentes(t.dentes)}',
              ),
            ],
          ),
        ),
      );
    }
    itens.add(const TituloSeccao(texto: 'Nota do pedido'));
    itens.add(
      Cartao(filho: Text(r.notaExtra.isEmpty ? 'Sem nota.' : r.notaExtra)),
    );
    itens.add(const SizedBox(height: 12));
    itens.add(
      BotaoPrincipal(
        texto: _aCriar ? 'A criar...' : 'Concluir',
        aoPressionar: _aCriar ? null : _concluir,
      ),
    );
    return itens;
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: _construirItens(),
    );
  }
}
