import 'ficheiro_trabalho.dart';

/*
PESSOA 1 (Neru) — Encomenda feita por uma clínica (cliente).
Uma encomenda tem um ou mais trabalhos (ver trabalho.dart).
Os dados vêm da base de dados local, preenchida pelo /sync/.
*/
class Encomenda {
  Encomenda({
    this.id = 0,
    required this.codigo,
    required this.clinica,
    required this.medico,
    required this.paciente,
    required this.idadePaciente,
    required this.cor,
    required this.dataCriacao,
    required this.proximaConsulta,
    required this.prazo,
    this.estado = '',
    this.notaExtra = '',
    this.ficheiros = const [],
    this.aceite = true,
  });

  final int id;
  final String codigo;
  final String clinica;
  final String medico;
  final String paciente;
  final int idadePaciente;
  final String cor; // escala VITA
  final String dataCriacao;
  final String proximaConsulta;
  final String prazo;
  // Estado vindo da API (o cliente já o recebe simplificado)
  final String estado;
  final String notaExtra;
  final List<FicheiroTrabalho> ficheiros;

  // Enquanto o laboratório não aceita o pedido, o estado é "Por aprovar".
  // Depois de aceite, o cliente passa a ver "Em processamento".
  bool aceite;
}
