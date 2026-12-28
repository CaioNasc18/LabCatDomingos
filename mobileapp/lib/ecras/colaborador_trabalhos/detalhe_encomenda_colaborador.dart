import 'package:flutter/material.dart';

import '../comum/ficheiros.dart';
import '../../modelos/encomenda.dart';
import '../../modelos/trabalho.dart';
import '../../servicos/dados_locais.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';
import '../cliente_consulta/notas_encomenda.dart';
import '../colaborador_execucao/executar_trabalho.dart';
import 'detalhe_trabalho.dart';

/*
PESSOA 4 (Flavio) — Detalhe de uma encomenda (Colaborador).
O separador Notas abre o ecrã da Pessoa 2 (NotasEncomendaColaborador).
Um trabalho já atribuído a mim abre o Executar trabalho (Pessoa 5 (Robin));
os restantes abrem o Detalhe do trabalho.
*/
class DetalheEncomendaColaborador extends StatefulWidget {
  const DetalheEncomendaColaborador({super.key, required this.codigo});

  final String codigo;

  @override
  State<DetalheEncomendaColaborador> createState() =>
      _DetalheEncomendaColaboradorState();
}

class _DetalheEncomendaColaboradorState
    extends State<DetalheEncomendaColaborador> {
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
        builder: (context) => NotasEncomendaColaborador(codigo: widget.codigo),
      ),
    );
  }

  void _verEncomenda() {
    // Já está no separador Encomenda
  }

  Future<void> _abrirTrabalho(Trabalho t) async {
    final eMeu =
        t.responsavel == colaboradorAtual &&
        (t.estado == EstadoTrabalho.execucao ||
            t.estado == EstadoTrabalho.espera);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            eMeu ? ExecutarTrabalho(trabalho: t) : DetalheTrabalho(trabalho: t),
      ),
    );
    setState(() {
      _futuro = _carregar();
    });
  }

  String _textoEtapa(Trabalho t) {
    if (t.estado == EstadoTrabalho.avaliacao) {
      return 'Por aceitar';
    }
    if (t.estado == EstadoTrabalho.disponivel) {
      if (t.responsavel != null) return 'Encaminhado · ${t.responsavel}';
      return 'Disponível · ${_servidor.textoEtapa(t)}';
    }
    if (t.estado == EstadoTrabalho.concluido) {
      return 'Concluído';
    }
    if (t.estado == EstadoTrabalho.espera) {
      return 'Em espera · ${t.responsavel ?? '-'}';
    }
    return '${t.etapa} · ${t.responsavel}';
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
      Cartao(
        filho: Column(
          children: [
            LinhaDado(rotulo: 'Cliente', valor: e.clinica),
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
          // O cartão inteiro abre o trabalho
          aoTocar: () => _abrirTrabalho(t),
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
                  EtiquetaEtapa(etapa: _textoEtapa(t)),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: TextoSecundario(
                      texto: '${t.natureza} · dentes ${resumoDentes(t.dentes)}',
                    ),
                  ),
                  BotaoSecundario(
                    texto: 'Ver ›',
                    aoPressionar: () => _abrirTrabalho(t),
                  ),
                ],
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
      itens.add(OpcaoFicheiro(ficheiro: f, mostrarVisibilidade: true));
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
