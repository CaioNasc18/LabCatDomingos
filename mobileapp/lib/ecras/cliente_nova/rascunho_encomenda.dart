import 'package:flutter/material.dart';

import '../../tema.dart';

/*
PESSOA 3 (Barbara) — Dados da nova encomenda, preenchidos ao longo dos 4 passos.
O mesmo objeto é partilhado por todos os passos, por isso ao voltar atrás
os campos continuam preenchidos.
*/

class TrabalhoRascunho {
  TrabalhoRascunho({
    required this.tipo,
    required this.natureza,
    required this.dentes,
  });

  final String tipo;
  final String natureza;
  final String dentes;
}

class RascunhoEncomenda {
  // Só o administrador escolhe a clínica (o cliente cria sempre para si)
  String clinica = '';
  int? idCliente;
  String medico = '';
  String paciente = '';
  String idade = '';
  String sexo = '';
  String cor = 'A2';
  String proximaConsulta = '';
  String notaExtra = '';
  final trabalhos = <TrabalhoRascunho>[];
  final ficheiros = <String>[]; // caminhos das cópias no telemóvel
}

// Valida uma data dd/mm/aaaa: tem de existir (nada de 31/02) e não pode
// ser anterior a hoje. Devolve null se estiver certa, ou o texto do erro.
String? validarDataConsulta(String texto) {
  final partes = texto.split('/');
  if (partes.length != 3 || partes[2].length != 4) {
    return 'Escreva a data da consulta no formato dd/mm/aaaa.';
  }
  final dia = int.parse(partes[0]);
  final mes = int.parse(partes[1]);
  final ano = int.parse(partes[2]);
  final data = DateTime(ano, mes, dia);
  if (data.day != dia || data.month != mes || data.year != ano) {
    return 'A data da consulta não existe.';
  }
  final agora = DateTime.now();
  final hoje = DateTime(agora.year, agora.month, agora.day);
  if (data.isBefore(hoje)) {
    return 'A data da consulta não pode ser anterior a hoje.';
  }
  if (ano > agora.year + 2) {
    return 'A data da consulta está demasiado longe.';
  }
  return null;
}

// Indicador "1 Dados · 2 Trabalhos · 3 Ficheiros · 4 Confirmar"
class IndicadorPassos extends StatelessWidget {
  const IndicadorPassos({super.key, required this.atual});

  final int atual;

  static const _nomes = <String>[
    'Dados',
    'Trabalhos',
    'Ficheiros',
    'Confirmar',
  ];

  Widget _passo(int numero) {
    final ativo = numero == atual;
    final feito = numero < atual;
    return Column(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: ativo
                ? CoresLab.creme
                : (feito ? CoresLab.secundario : CoresLab.linha),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              '$numero',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: ativo || feito ? CoresLab.fundo : CoresLab.creme,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _nomes[numero - 1],
          style: TextStyle(
            fontSize: 10,
            color: ativo ? CoresLab.creme : CoresLab.secundario,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [_passo(1), _passo(2), _passo(3), _passo(4)],
    ),
  );
}
