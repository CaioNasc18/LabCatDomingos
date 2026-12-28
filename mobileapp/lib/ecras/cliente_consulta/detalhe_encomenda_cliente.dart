import 'package:flutter/material.dart';

import '../comum/ficheiros.dart';
import '../../modelos/encomenda.dart';
import '../../modelos/trabalho.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';
import 'notas_encomenda.dart';

/*
PESSOA 2 (Caio) — Detalhe de uma encomenda (Cliente).
Mostra o estado de cada trabalho, mas não as etapas.
Aberto por: Início e Encomendas (P2), Notificações (P1) e
ecrã de encomenda criada (P3).
*/
class DetalheEncomendaCliente extends StatefulWidget {
  const DetalheEncomendaCliente({super.key, required this.codigo});

  final String codigo;

  @override
  State<DetalheEncomendaCliente> createState() =>
      _DetalheEncomendaClienteState();
}

class _DetalheEncomendaClienteState extends State<DetalheEncomendaCliente> {
  final _servidor = const Servidor(url: urlApi);
  late Future<List<Trabalho>> _futuro;
  late Encomenda _encomenda;

  @override
  void initState() {
    super.initState();
    _futuro = _carregar();
  }

  Future<List<Trabalho>> _carregar() async {
    _encomenda = await _servidor.encomenda(widget.codigo);
    return _servidor.trabalhosDaEncomenda(widget.codigo);
  }

  void _verNotas() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NotasEncomendaCliente(codigo: widget.codigo),
      ),
    );
  }

  void _verEncomenda() {
    // Já está no separador Encomenda
  }

  List<Widget> _construirItens(List<Trabalho> lista) {
    final e = _encomenda;
    final itens = <Widget>[
      Row(
        children: [
          BotaoEscolha(
            texto: 'Encomenda',
            selecionado: true,
            aoPressionar: _verEncomenda,
          ),
          BotaoEscolha(
            texto: 'Notas',
            selecionado: false,
            aoPressionar: _verNotas,
          ),
        ],
      ),
      Row(
        children: [EtiquetaEstado(estado: _servidor.estadoEncomenda(e.codigo))],
      ),
      const SizedBox(height: 10),
      Cartao(
        filho: Column(
          children: [
            LinhaDado(rotulo: 'Paciente', valor: e.paciente),
            LinhaDado(rotulo: 'Idade', valor: '${e.idadePaciente} anos'),
            LinhaDado(rotulo: 'Cor', valor: e.cor),
            LinhaDado(rotulo: 'Médico', valor: e.medico),
            LinhaDado(rotulo: 'Data de criação', valor: e.dataCriacao),
            LinhaDado(rotulo: 'Próxima consulta', valor: e.proximaConsulta),
            LinhaDado(rotulo: 'Prazo', valor: e.prazo),
          ],
        ),
      ),
    ];
    if (e.notaExtra.isNotEmpty) {
      itens.add(const TituloSeccao(texto: 'Nota do pedido'));
      itens.add(Cartao(filho: Text(e.notaExtra)));
    }
    itens.add(const TituloSeccao(texto: 'Trabalhos'));
    for (final t in lista) {
      itens.add(
        Cartao(
          filho: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  TextoDestacado(texto: t.tipo),
                  EtiquetaEstado(estado: _servidor.estadoParaCliente(t)),
                ],
              ),
              const SizedBox(height: 4),
              TextoSecundario(
                texto: '${t.natureza} · dentes ${resumoDentes(t.dentes)}',
              ),
            ],
          ),
        ),
      );
    }
    itens.add(const TituloSeccao(texto: 'Ficheiros'));
    if (e.ficheiros.isEmpty) {
      itens.add(const TextoSecundario(texto: 'Sem ficheiros.'));
    }
    for (final f in e.ficheiros) {
      itens.add(OpcaoFicheiro(ficheiro: f));
    }
    return itens;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: widget.codigo,
        subtitulo: 'Detalhes da encomenda',
      ),
      body: FutureBuilder<List<Trabalho>>(
        future: _futuro,
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: _construirItens(snapshot.data!),
            );
          } else if (snapshot.hasError) {
            return const ErroDados();
          }
          return const AguardaDados();
        },
      ),
    );
  }
}
