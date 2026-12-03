// GET /sync/ e GET /sync/?desde=<servidor_em anterior>
//
// Sem "desde": todos os dados a que o utilizador tem acesso (primeira vez).
// Com "desde": só as encomendas que mudaram desde essa data (com todos os
// seus trabalhos, dentes, execuções, notas e ficheiros) e as notificações
// novas. As tabelas pequenas de configuração vêm sempre completas e estão
// indicadas em "seccoes_completas".
//
// Cliente: só o que é seu; estados simplificados (fn_estado_cliente);
//          sem etapas, sem execuções, sem notas e ficheiros internos.
// Colaborador / administrador: tudo.
//
// Limitação (igual à da aula): o que for apagado no servidor não é detetado
// pelo /sync/ incremental.
const express = require('express');
const { consulta } = require('../bd');
const { exigeLogin, assincrono } = require('../autenticacao');

const router = express.Router();

// Secções que vêm sempre completas (a app substitui a tabela inteira)
const SEMPRE_COMPLETAS = [
  'clientes', 'tipos_trabalho', 'etapas', 'colaboradores',
  'trabalhos_disponiveis', 'trabalhos_atribuidos',
];

async function linhas(sql, valores) {
  const { rows } = await consulta(sql, valores);
  return rows;
}

// Encomendas com alguma alteração depois de "desde" (com 5 s de margem).
// As datas da BD estão em UTC (sem fuso).
async function encomendasAlteradas(desde) {
  const rows = await linhas(
    `WITH d AS (SELECT ($1::TIMESTAMPTZ AT TIME ZONE 'UTC') - INTERVAL '5 seconds' AS t)
     SELECT e.id_encomenda
     FROM   encomenda e, d
     WHERE  e.data_criacao > d.t
        OR  e.data_aceitacao > d.t
        OR  EXISTS (SELECT 1 FROM encomenda_tipo_trabalho ett
                    JOIN historico_estado h ON h.id_encomenda_tipo = ett.id_encomenda_tipo
                    WHERE ett.id_encomenda = e.id_encomenda AND h.data_hora > d.t)
        OR  EXISTS (SELECT 1 FROM encomenda_tipo_trabalho ett
                    JOIN execucao_etapa x ON x.id_encomenda_tipo = ett.id_encomenda_tipo
                    WHERE ett.id_encomenda = e.id_encomenda
                      AND (x.data_inicio > d.t OR x.data_fim > d.t))
        OR  EXISTS (SELECT 1 FROM encomenda_tipo_trabalho ett
                    JOIN nota n ON n.id_encomenda_tipo = ett.id_encomenda_tipo
                    WHERE ett.id_encomenda = e.id_encomenda AND n.data_criacao > d.t)
        OR  EXISTS (SELECT 1 FROM encomenda_tipo_trabalho ett
                    JOIN ficheiro f ON f.id_encomenda_tipo = ett.id_encomenda_tipo
                    WHERE ett.id_encomenda = e.id_encomenda AND f.data_upload > d.t)
        OR  EXISTS (SELECT 1 FROM encomenda_tipo_trabalho ett
                    JOIN fotografia f ON f.id_encomenda_tipo = ett.id_encomenda_tipo
                    WHERE ett.id_encomenda = e.id_encomenda AND f.data_upload > d.t)`,
    [desde],
  );
  return rows.map((r) => r.id_encomenda);
}

// $1 = id do cliente (ou NULL = todos), $2 = encomendas (ou NULL = todas)
const FILTRO = `($1::INT IS NULL OR e.id_cliente = $1)
            AND ($2::INT[] IS NULL OR e.id_encomenda = ANY($2::INT[]))`;

// Acrescenta a cada ficheiro o nome e o url para o descarregar (Aula 11).
// O url é uma rota da própria API: precisa do cabeçalho Authorization.
function comUrl(ficheiros, base) {
  return ficheiros.map(({ tem_conteudo: temConteudo, ...f }) => ({
    ...f,
    nome: String(f.ficheiro_path).split('/').pop(),
    url: f.origem === 'ficheiro' && temConteudo ? `${base}/ficheiros/${f.id}` : null,
  }));
}

async function dadosEncomendas(u, cliente, ids, base) {
  const f = [cliente ? u.id_cliente : null, ids];
  const estado = cliente ? 'fn_estado_cliente(est.nome)' : 'est.nome';
  // O cliente só vê as notas e ficheiros visíveis e os que ele próprio enviou
  const visivel = (alias) => (cliente
    ? `AND (${alias}.visibilidade = 'cliente' OR ${alias}.id_utilizador = $3)`
    : '');
  const fv = [...f, u.id_utilizador];

  return {
    encomendas: await linhas(
      `SELECT e.id_encomenda, e.codigo, e.id_cliente, e.id_medico, e.id_paciente,
              ${estado} AS estado, e.data_criacao,
              ${cliente ? '' : 'e.data_aceitacao,'} e.data_limite, e.observacoes
       FROM   encomenda e
       JOIN   estado_encomenda est ON est.id_estado = e.id_estado
       WHERE  ${FILTRO}
       ORDER  BY e.data_criacao DESC`, f),

    trabalhos: await linhas(
      `SELECT ett.id_encomenda_tipo, ett.id_encomenda, e.codigo, ett.id_tipo_trabalho,
              tt.nome AS tipo_trabalho, ${estado} AS estado,
              ett.natureza, ett.cor, ett.material_a_enviar, ett.data_prevista_consulta,
              ett.notas, e.id_paciente, e.data_limite,
              ${cliente ? 'NULL' : `CASE WHEN est.nome = 'Em espera' THEN (
                SELECT h.observacoes FROM historico_estado h
                WHERE  h.id_encomenda_tipo = ett.id_encomenda_tipo
                ORDER  BY h.data_hora DESC, h.id_historico DESC LIMIT 1) END`} AS motivo_espera
       FROM   encomenda_tipo_trabalho ett
       JOIN   encomenda e               ON e.id_encomenda = ett.id_encomenda
       JOIN   tipo_trabalho tt          ON tt.id_tipo_trabalho = ett.id_tipo_trabalho
       JOIN   estado_encomenda_tipo est ON est.id_estado = ett.id_estado
       WHERE  ${FILTRO}
       ORDER  BY ett.id_encomenda_tipo`, f),

    pacientes: await linhas(
      `SELECT DISTINCT pa.id_paciente, pa.nome, fn_idade(pa.data_nascimento) AS idade, pa.sexo
       FROM   paciente pa JOIN encomenda e ON e.id_paciente = pa.id_paciente
       WHERE  ${FILTRO}`, f),

    medicos: await linhas(
      `SELECT DISTINCT m.id_medico, m.cedula_profissional
       FROM   medico m JOIN encomenda e ON e.id_medico = m.id_medico
       WHERE  ${FILTRO}`, f),

    trabalho_dentes: await linhas(
      `SELECT o.id_encomenda_tipo, o.numero_dente
       FROM   odontograma o
       JOIN   encomenda_tipo_trabalho ett ON ett.id_encomenda_tipo = o.id_encomenda_tipo
       JOIN   encomenda e ON e.id_encomenda = ett.id_encomenda
       WHERE  ${FILTRO}
       ORDER  BY o.id_encomenda_tipo, o.numero_dente`, f),

    execucoes: cliente ? [] : await linhas(
      `SELECT x.id_execucao, x.id_encomenda_tipo, x.id_etapa, et.nome AS etapa,
              x.id_colaborador, u.nome AS colaborador,
              x.id_colaborador_seguinte, x.id_etapa_seguinte,
              x.data_inicio, x.data_fim, x.estado_execucao, x.observacoes
       FROM   execucao_etapa x
       JOIN   etapa et ON et.id_etapa = x.id_etapa
       JOIN   encomenda_tipo_trabalho ett ON ett.id_encomenda_tipo = x.id_encomenda_tipo
       JOIN   encomenda e ON e.id_encomenda = ett.id_encomenda
       LEFT   JOIN colaborador c ON c.id_colaborador = x.id_colaborador
       LEFT   JOIN utilizador u  ON u.id_utilizador = c.id_utilizador
       WHERE  ${FILTRO}
       ORDER  BY x.id_execucao`, f),

    notas: await linhas(
      `SELECT n.id_nota, n.id_encomenda_tipo, n.conteudo, n.visibilidade, n.data_criacao,
              n.id_utilizador, u.nome AS autor
       FROM   nota n
       JOIN   utilizador u ON u.id_utilizador = n.id_utilizador
       JOIN   encomenda_tipo_trabalho ett ON ett.id_encomenda_tipo = n.id_encomenda_tipo
       JOIN   encomenda e ON e.id_encomenda = ett.id_encomenda
       WHERE  ${FILTRO} ${visivel('n')}
       ORDER  BY n.data_criacao`, cliente ? fv : f),

    ficheiros: comUrl(await linhas(
      `SELECT f.origem, f.id, f.id_encomenda_tipo, f.tipo_ficheiro, f.ficheiro_path,
              f.visibilidade, f.data_upload, f.tamanho_ficheiro, f.id_utilizador,
              f.tem_conteudo
       FROM (
         SELECT 'ficheiro' AS origem, id_ficheiro AS id, id_encomenda_tipo, tipo_ficheiro,
                ficheiro_path, visibilidade, data_upload, tamanho_ficheiro, id_utilizador,
                EXISTS (SELECT 1 FROM ficheiro_conteudo fc
                        WHERE fc.id_ficheiro = ficheiro.id_ficheiro) AS tem_conteudo
         FROM   ficheiro
         UNION ALL
         SELECT 'fotografia', id_fotografia, id_encomenda_tipo, 'imagem',
                ficheiro_path, visibilidade, data_upload, tamanho_ficheiro, id_utilizador,
                FALSE
         FROM   fotografia
       ) f
       JOIN   encomenda_tipo_trabalho ett ON ett.id_encomenda_tipo = f.id_encomenda_tipo
       JOIN   encomenda e ON e.id_encomenda = ett.id_encomenda
       WHERE  ${FILTRO} ${visivel('f')}
       ORDER  BY f.data_upload`, cliente ? fv : f), base),
  };
}

async function dadosConfiguracao(u, cliente) {
  return {
    clientes: cliente
      ? await linhas(`SELECT id_cliente, nome, nif, morada, tipo_entidade
                      FROM cliente WHERE id_cliente = $1`, [u.id_cliente])
      : await linhas(`SELECT id_cliente, nome, nif, morada, tipo_entidade
                      FROM cliente WHERE ativo ORDER BY nome`),

    tipos_trabalho: await linhas(
      'SELECT id_tipo_trabalho, nome FROM tipo_trabalho WHERE ativo ORDER BY nome'),

    // Etapas do processo ativo de cada tipo (a app não as deve numerar)
    etapas: cliente ? [] : await linhas(
      `SELECT e.id_etapa, p.id_tipo_trabalho, e.nome, e.ordem, e.obrigatoria
       FROM   etapa e JOIN processo p ON p.id_processo = e.id_processo AND p.ativo
       WHERE  e.ativa
       ORDER  BY p.id_tipo_trabalho, e.ordem`),

    colaboradores: cliente ? [] : await linhas(
      `SELECT id_colaborador, id_utilizador, nome, e_administrador
       FROM   vw_colaboradores WHERE ativo ORDER BY nome`),

    trabalhos_disponiveis: cliente ? [] : await linhas(
      'SELECT * FROM vw_trabalhos_disponiveis ORDER BY data_limite NULLS LAST'),

    trabalhos_atribuidos: cliente ? [] : await linhas(
      `SELECT * FROM vw_trabalhos_atribuidos WHERE id_colaborador = $1
       ORDER BY data_limite NULLS LAST`, [u.id_colaborador]),
  };
}

router.get('/sync/', exigeLogin, assincrono(async (req, res) => {
  const u = req.utilizador;
  const cliente = u.perfil === 'cliente';
  if (cliente && !u.id_cliente) {
    return res.status(403).json({ erro: 'Utilizador cliente sem registo na tabela cliente.' });
  }
  if (!cliente && !u.id_colaborador) {
    return res.status(403).json({ erro: 'Perfil sem acesso à aplicação.' });
  }

  let desde = req.query.desde ? String(req.query.desde) : null;
  if (desde && Number.isNaN(Date.parse(desde))) {
    return res.status(400).json({ erro: 'Parâmetro "desde" inválido (use o servidor_em do último /sync/).' });
  }

  // Hora do servidor ANTES de ler os dados (o próximo "desde" usa este valor)
  const { rows: [agora] } = await consulta(
    `SELECT to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"') AS t`);

  const ids = desde ? await encomendasAlteradas(desde) : null;

  const base = `${req.protocol}://${req.get('host')}`;
  const encomendas = await dadosEncomendas(u, cliente, ids, base);
  const configuracao = await dadosConfiguracao(u, cliente);
  const notificacoes = await linhas(
    `SELECT id_notificacao, tipo, mensagem, lida, data_criacao
     FROM   notificacao
     WHERE  id_utilizador = $1
       AND  ($2::TIMESTAMPTZ IS NULL
             OR data_criacao > ($2::TIMESTAMPTZ AT TIME ZONE 'UTC') - INTERVAL '5 seconds')
     ORDER  BY data_criacao DESC`, [u.id_utilizador, desde]);

  res.json({
    completo: !desde,
    seccoes_completas: desde ? SEMPRE_COMPLETAS : Object.keys({ ...encomendas, ...configuracao, notificacoes }),
    ...configuracao,
    ...encomendas,
    notificacoes,
    servidor_em: agora.t,
    eu: {
      id_utilizador: u.id_utilizador,
      nome: u.nome,
      email: u.email,
      perfil: u.perfil,
      cliente_id: u.id_cliente,
      colaborador_id: u.id_colaborador,
    },
  });
}));

module.exports = router;
