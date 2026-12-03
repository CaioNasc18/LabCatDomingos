// Ficheiros dos trabalhos (Aula 11)
//   POST /ficheiros/      envio em multipart/form-data
//   GET  /ficheiros/:id   transferência do conteúdo (bytes)
//
// Os metadados ficam na tabela ficheiro; o conteúdo em ficheiro_conteudo
// (script 06), até existir armazenamento S3.
const express = require('express');
const multer = require('multer');
const { consulta, transacao } = require('../bd');
const { exigeLogin, assincrono } = require('../autenticacao');

const router = express.Router();

const TAMANHO_MAXIMO = 15 * 1024 * 1024; // 15 MB
const TIPOS = ['stl', 'imagem', 'pdf', 'outro'];
const VISIBILIDADES = ['interna', 'cliente'];

// Guarda o ficheiro em memória só durante o pedido (vai depois para a BD)
const receber = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: TAMANHO_MAXIMO, files: 1 },
}).single('ficheiro');

// O trabalho existe e o utilizador pode mexer nele?
async function podeUsarTrabalho(u, idTrabalho) {
  const { rows } = await consulta(
    `SELECT e.id_cliente FROM encomenda_tipo_trabalho ett
     JOIN encomenda e ON e.id_encomenda = ett.id_encomenda
     WHERE ett.id_encomenda_tipo = $1`,
    [idTrabalho],
  );
  if (rows.length === 0) return false;
  if (u.perfil === 'cliente') return rows[0].id_cliente === u.id_cliente;
  return Boolean(u.id_colaborador);
}

router.post('/ficheiros/', exigeLogin, (req, res, next) => {
  receber(req, res, (erro) => {
    if (erro && erro.code === 'LIMIT_FILE_SIZE') {
      return res.status(413).json({ erro: 'O ficheiro tem mais de 15 MB.' });
    }
    if (erro) return next(erro);
    return next();
  });
}, assincrono(async (req, res) => {
  const u = req.utilizador;
  const campos = req.body || {};
  const idTrabalho = Number(campos.trabalho_id);
  const tipo = String(campos.tipo || '');
  // O cliente envia sempre ficheiros visíveis para ele
  const visibilidade = u.perfil === 'cliente' ? 'cliente' : String(campos.visibilidade || 'interna');
  const nome = String(campos.nome || (req.file && req.file.originalname) || '').trim();

  if (!req.file) return res.status(400).json({ erro: 'Falta o ficheiro (campo "ficheiro").' });
  if (!Number.isInteger(idTrabalho) || idTrabalho <= 0) {
    return res.status(400).json({ erro: 'Indique o trabalho_id.' });
  }
  if (!TIPOS.includes(tipo)) {
    return res.status(400).json({ erro: `tipo tem de ser um de: ${TIPOS.join(', ')}.` });
  }
  if (!VISIBILIDADES.includes(visibilidade)) {
    return res.status(400).json({ erro: 'visibilidade tem de ser "interna" ou "cliente".' });
  }
  if (!nome || nome.length > 200) return res.status(400).json({ erro: 'Nome de ficheiro inválido.' });
  if (!(await podeUsarTrabalho(u, idTrabalho))) {
    return res.status(404).json({ erro: 'Trabalho não encontrado.' });
  }

  const criado = await transacao(u.id_utilizador, async (bd) => {
    const { rows: [f] } = await bd.query(
      `INSERT INTO ficheiro (id_encomenda_tipo, id_utilizador, tipo_ficheiro, ficheiro_path,
                             visibilidade, tamanho_ficheiro)
       VALUES ($1, $2, $3, $4, $5, $6)
       RETURNING id_ficheiro, id_encomenda_tipo, tipo_ficheiro, ficheiro_path, visibilidade,
                 data_upload, tamanho_ficheiro`,
      [idTrabalho, u.id_utilizador, tipo, nome, visibilidade, req.file.size || 1],
    );
    await bd.query(
      'INSERT INTO ficheiro_conteudo (id_ficheiro, content_type, conteudo) VALUES ($1, $2, $3)',
      [f.id_ficheiro, req.file.mimetype || 'application/octet-stream', req.file.buffer],
    );
    return f;
  });

  res.status(201).json({
    id: criado.id_ficheiro,
    trabalho_id: criado.id_encomenda_tipo,
    nome: criado.ficheiro_path,
    tipo: criado.tipo_ficheiro,
    visibilidade: criado.visibilidade,
    tamanho: criado.tamanho_ficheiro,
    criado_em: criado.data_upload,
    url: `${req.protocol}://${req.get('host')}/ficheiros/${criado.id_ficheiro}`,
  });
}));

router.get('/ficheiros/:id', exigeLogin, assincrono(async (req, res) => {
  const u = req.utilizador;
  const { rows } = await consulta(
    `SELECT f.ficheiro_path, f.visibilidade, f.id_utilizador, e.id_cliente,
            c.content_type, c.conteudo
     FROM   ficheiro f
     JOIN   ficheiro_conteudo c ON c.id_ficheiro = f.id_ficheiro
     JOIN   encomenda_tipo_trabalho ett ON ett.id_encomenda_tipo = f.id_encomenda_tipo
     JOIN   encomenda e ON e.id_encomenda = ett.id_encomenda
     WHERE  f.id_ficheiro = $1`,
    [Number(req.params.id) || 0],
  );
  const f = rows[0];
  const cliente = u.perfil === 'cliente';
  const permitido = f && (cliente
    ? f.id_cliente === u.id_cliente
      && (f.visibilidade === 'cliente' || f.id_utilizador === u.id_utilizador)
    : Boolean(u.id_colaborador));
  if (!permitido) return res.status(404).json({ erro: 'Ficheiro não encontrado.' });

  const nome = f.ficheiro_path.split('/').pop();
  res.set('Content-Type', f.content_type);
  res.set('Content-Disposition', `attachment; filename*=UTF-8''${encodeURIComponent(nome)}`);
  res.send(f.conteudo);
}));

module.exports = router;
