import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../servicos/dados_locais.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';
import '../cliente_consulta/detalhe_encomenda_cliente.dart';
import '../colaborador_trabalhos/detalhe_encomenda_colaborador.dart';
import 'encomenda_criada.dart';
import 'passo2_trabalhos.dart';
import 'passo3_ficheiros.dart';
import 'passo4_confirmar.dart';
import 'rascunho_encomenda.dart';

/*
PESSOA 3 (Barbara) — Nova encomenda (separador "Novo" da área do cliente).
Os 4 passos mudam dentro do próprio separador, por isso a barra de
navegação de baixo continua visível durante toda a criação (como no Figma).
A seta da AppBar e o botão "voltar" do Android recuam um passo.
O administrador abre o mesmo ecrã (Início › Nova encomenda) e, no passo 1,
escolhe a clínica para quem é a encomenda.
*/
class NovaEncomendaDados extends StatefulWidget {
  const NovaEncomendaDados({super.key, required this.aoTerminar});

  // Chamado no fim (o separador muda para Encomendas)
  final VoidCallback aoTerminar;

  @override
  State<NovaEncomendaDados> createState() => _NovaEncomendaDadosState();
}

class _NovaEncomendaDadosState extends State<NovaEncomendaDados> {
  final _rascunho = RascunhoEncomenda();
  int _passo = 1; // 1 a 4; 5 = encomenda criada
  String _codigo = '';

  void _irPara(int passo) {
    setState(() {
      _passo = passo;
    });
  }

  void _voltar() {
    if (_passo > 1 && _passo < 5) {
      _irPara(_passo - 1);
    }
  }

  void _criada(String codigo) {
    setState(() {
      _codigo = codigo;
      _passo = 5;
    });
  }

  void _verEncomenda() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DadosLocais.eCliente
            ? DetalheEncomendaCliente(codigo: _codigo)
            : DetalheEncomendaColaborador(codigo: _codigo),
      ),
    );
  }

  Widget _corpo() {
    switch (_passo) {
      case 1:
        return Passo1Dados(rascunho: _rascunho, aoSeguinte: () => _irPara(2));
      case 2:
        return Passo2Trabalhos(
          rascunho: _rascunho,
          aoSeguinte: () => _irPara(3),
        );
      case 3:
        return Passo3Ficheiros(
          rascunho: _rascunho,
          aoSeguinte: () => _irPara(4),
        );
      case 4:
        return Passo4Confirmar(rascunho: _rascunho, aoCriada: _criada);
      default:
        return EncomendaCriada(
          codigo: _codigo,
          aoVerEncomenda: _verEncomenda,
          aoVoltar: widget.aoTerminar,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Nos passos 2 a 4, o "voltar" do Android recua um passo
      canPop: _passo == 1 || _passo == 5,
      onPopInvokedWithResult: (saiu, resultado) {
        if (!saiu) _voltar();
      },
      child: Scaffold(
        appBar: _passo == 5
            ? null
            : MinhaAppBar(
                titulo: 'Nova Encomenda',
                subtitulo: 'Passo $_passo de 4',
                aoVoltar: _passo > 1 ? _voltar : null,
              ),
        body: _corpo(),
      ),
    );
  }
}

/*
Passo 1: Dados (médico, paciente, idade, sexo, data da consulta e cor).
Usa a idade do paciente em vez da data de nascimento.
*/
class Passo1Dados extends StatefulWidget {
  const Passo1Dados({
    super.key,
    required this.rascunho,
    required this.aoSeguinte,
  });

  final RascunhoEncomenda rascunho;
  final VoidCallback aoSeguinte;

  @override
  State<Passo1Dados> createState() => _Passo1DadosState();
}

class _Passo1DadosState extends State<Passo1Dados> {
  late TextEditingController _controladorMedico;
  late TextEditingController _controladorPaciente;
  late TextEditingController _controladorIdade;
  late TextEditingController _controladorConsulta;
  // Administrador: pesquisa na lista de clínicas
  late TextEditingController _controladorPesquisa;
  bool _listaClinicasAberta = false;
  String _mensagem = '';

  @override
  void initState() {
    super.initState();
    final r = widget.rascunho;
    _controladorMedico = TextEditingController(text: r.medico);
    _controladorPaciente = TextEditingController(text: r.paciente);
    _controladorIdade = TextEditingController(text: r.idade);
    _controladorConsulta = TextEditingController(text: r.proximaConsulta);
    _controladorPesquisa = TextEditingController();
  }

  @override
  void dispose() {
    _controladorMedico.dispose();
    _controladorPaciente.dispose();
    _controladorIdade.dispose();
    _controladorConsulta.dispose();
    _controladorPesquisa.dispose();
    super.dispose();
  }

  void _escolherCor(String cor) {
    setState(() {
      widget.rascunho.cor = cor;
    });
  }

  void _escolherClinica(String nome) {
    setState(() {
      widget.rascunho.clinica = nome;
      widget.rascunho.idCliente = DadosLocais.clinicas[nome];
      _listaClinicasAberta = false;
      _controladorPesquisa.clear();
    });
  }

  // Abre/fecha a lista de clínicas por baixo do campo
  void _alternarListaClinicas() {
    setState(() {
      _listaClinicasAberta = !_listaClinicasAberta;
    });
  }

  // A lista filtra enquanto se escreve na pesquisa
  void _pesquisar(String texto) {
    setState(() {});
  }

  void _limparConsulta() {
    setState(() {
      _controladorConsulta.clear();
    });
  }

  // Cliente: cartão com a sua clínica. Administrador: lista para escolher.
  List<Widget> _clinica() {
    if (!DadosLocais.eAdministrador) {
      return [
        Cartao(
          filho: Row(
            children: [
              Icon(Icons.apartment, color: CoresLab.secundario),
              const SizedBox(width: 10),
              TextoDestacado(texto: clienteAtual),
            ],
          ),
        ),
      ];
    }
    // Administrador: campo tipo "select" que abre uma lista com pesquisa
    // (sem dropdown). A lista filtra pelo nome da clínica.
    final escolhida = widget.rascunho.clinica;
    final itens = <Widget>[
      const TituloSeccao(texto: 'Clínica'),
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _alternarListaClinicas,
        child: InputDecorator(
          isFocused: _listaClinicasAberta,
          decoration: InputDecoration(
            labelText: 'Clínica',
            prefixIcon: const Icon(Icons.apartment),
            suffixIcon: Icon(
              _listaClinicasAberta ? Icons.expand_less : Icons.expand_more,
            ),
          ),
          child: Text(
            escolhida.isEmpty ? 'Escolher clínica' : escolhida,
            style: TextStyle(
              color: escolhida.isEmpty ? CoresLab.secundario : CoresLab.creme,
            ),
          ),
        ),
      ),
    ];
    if (_listaClinicasAberta) {
      final pesquisa = _controladorPesquisa.text.trim().toLowerCase();
      final nomes = <String>[];
      for (final nome in DadosLocais.clinicas.keys) {
        if (nome.toLowerCase().contains(pesquisa)) nomes.add(nome);
      }
      itens.add(const SizedBox(height: 8));
      itens.add(
        Cartao(
          filho: Column(
            children: [
              TextField(
                controller: _controladorPesquisa,
                onChanged: _pesquisar,
                decoration: const InputDecoration(
                  labelText: 'Pesquisar clínica',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 8),
              for (final nome in nomes)
                OpcaoLista(
                  texto: nome,
                  selecionada: escolhida == nome,
                  aoTocar: () => _escolherClinica(nome),
                ),
              if (nomes.isEmpty)
                TextoSecundario(
                  texto: DadosLocais.clinicas.isEmpty
                      ? 'Sem clínicas. Sincronize primeiro.'
                      : 'Nenhuma clínica com esse nome.',
                ),
            ],
          ),
        ),
      );
    }
    itens.add(const SizedBox(height: 12));
    return itens;
  }

  void _escolherSexo(String sexo) {
    setState(() {
      widget.rascunho.sexo = sexo;
    });
  }

  // Devolve o texto do primeiro erro, ou null se estiver tudo certo
  String? _validar() {
    if (DadosLocais.eAdministrador && widget.rascunho.idCliente == null) {
      return 'Escolha a clínica.';
    }
    if (_controladorMedico.text.trim().isEmpty) {
      return 'Indique o médico responsável.';
    }
    if (_controladorPaciente.text.trim().isEmpty) {
      return 'Indique o nome do paciente.';
    }
    final idade = int.tryParse(_controladorIdade.text.trim());
    if (idade == null || idade > 120) {
      return 'Indique uma idade entre 0 e 120 anos.';
    }
    if (widget.rascunho.sexo.isEmpty) {
      return 'Indique o sexo do paciente.';
    }
    final consulta = _controladorConsulta.text.trim();
    if (consulta.isNotEmpty) {
      return validarDataConsulta(consulta);
    }
    return null;
  }

  // Calendário: a data escolhida é escrita no campo (dd/mm/aaaa).
  // Só deixa escolher de hoje em diante, como a validação.
  Future<void> _abrirCalendario() async {
    final hoje = DateTime.now();
    final inicio = DateTime(hoje.year, hoje.month, hoje.day);
    var inicial = inicio;
    if (validarDataConsulta(_controladorConsulta.text) == null) {
      final p = _controladorConsulta.text.split('/');
      inicial = DateTime(int.parse(p[2]), int.parse(p[1]), int.parse(p[0]));
    }
    final escolhida = await showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: inicio,
      lastDate: DateTime(hoje.year + 2, 12, 31),
      helpText: 'Data da consulta',
    );
    if (escolhida == null) return;
    String doisDigitos(int n) => n.toString().padLeft(2, '0');
    setState(() {
      _controladorConsulta.text =
          '${doisDigitos(escolhida.day)}/${doisDigitos(escolhida.month)}/${escolhida.year}';
    });
  }

  void _seguinte() {
    final erro = _validar();
    setState(() {
      _mensagem = erro ?? '';
    });
    if (erro != null) return;

    final r = widget.rascunho;
    r.medico = _controladorMedico.text.trim();
    r.paciente = _controladorPaciente.text.trim();
    r.idade = _controladorIdade.text.trim();
    r.proximaConsulta = _controladorConsulta.text.trim();
    widget.aoSeguinte();
  }

  // Duas linhas de botões com as cores VITA
  Widget _linhaCores(int inicio) {
    final botoes = <Widget>[];
    for (var i = inicio; i < inicio + 4; i++) {
      final cor = coresVita[i];
      botoes.add(
        BotaoEscolha(
          texto: cor,
          selecionado: widget.rascunho.cor == cor,
          aoPressionar: () => _escolherCor(cor),
        ),
      );
    }
    return Row(children: botoes);
  }

  @override
  Widget build(BuildContext context) {
    final sexo = widget.rascunho.sexo;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const IndicadorPassos(atual: 1),
        ..._clinica(),
        TextField(
          controller: _controladorMedico,
          decoration: const InputDecoration(
            labelText: 'Médico responsável',
            hintText: 'Cédula profissional',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _controladorPaciente,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Paciente'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _controladorIdade,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(3),
          ],
          decoration: const InputDecoration(labelText: 'Idade do paciente'),
        ),
        const TituloSeccao(texto: 'Sexo'),
        Row(
          children: [
            BotaoEscolha(
              texto: 'Masculino',
              selecionado: sexo == 'Masculino',
              aoPressionar: () => _escolherSexo('Masculino'),
            ),
            BotaoEscolha(
              texto: 'Feminino',
              selecionado: sexo == 'Feminino',
              aoPressionar: () => _escolherSexo('Feminino'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Tocar no campo abre o calendário (não se escreve à mão)
        TextField(
          controller: _controladorConsulta,
          readOnly: true,
          onTap: _abrirCalendario,
          decoration: InputDecoration(
            labelText: 'Data da consulta (opcional)',
            hintText: 'Toque para escolher no calendário',
            prefixIcon: const Icon(Icons.calendar_month_outlined),
            suffixIcon: _controladorConsulta.text.isEmpty
                ? null
                : BotaoIcone(icone: Icons.close, aoPressionar: _limparConsulta),
          ),
        ),
        const TituloSeccao(texto: 'Cor (escala VITA)'),
        _linhaCores(0),
        _linhaCores(4),
        Text(_mensagem, style: TextStyle(color: CoresLab.dourado)),
        const SizedBox(height: 12),
        BotaoPrincipal(texto: 'Seguinte', aoPressionar: _seguinte),
      ],
    );
  }
}
