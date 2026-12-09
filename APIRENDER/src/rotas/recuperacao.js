// Recuperar a palavra-passe na app: POST /recuperar-password/ e /recuperar-password/confirmar/
// Alterar a palavra-passe com sessão iniciada: POST /alterar-password/
// Usa a tabela recuperacao_password (script 07), a mesma do site. Um pedido envia um e-mail
// com um link (para o computador) e um código de 6 dígitos (para a app).
//   token_hash  = sha256(token)
//   codigo_hash = sha256(token_hash + ':' + codigo)
const crypto = require('crypto');
const express = require('express');
const { consulta, pool } = require('../bd');
const { gerarHash, verificarPassword } = require('../passwords');
const { assincrono, exigeLogin } = require('../autenticacao');
const { enviarEmail, escapar } = require('../email');

const router = express.Router();
const VALIDADE_MINUTOS = 60;
const MAX_PEDIDOS_POR_HORA = 3;
const MAX_TENTATIVAS = 5;
const sha256 = (t) => crypto.createHash('sha256').update(t).digest('hex');
const RESPOSTA_PEDIDO = {
  mensagem: 'Se existir uma conta ativa com esse email, enviámos um código de 6 dígitos. É válido durante 1 hora.',
};

function erroPassword(password) {
  if (password.length < 8) return 'A password tem de ter pelo menos 8 caracteres.';
  if (!/[A-Za-z]/.test(password) || !/\d/.test(password)) return 'A password tem de ter letras e números.';
  return null;
}

router.post('/recuperar-password/', assincrono(async (req, res) => {
  const email = String(req.body.email || '').trim().toLowerCase();
  if (!email) return res.status(400).json({ erro: 'Indique o email.' });

  const { rows } = await consulta(
    'SELECT id_utilizador, nome, email FROM utilizador WHERE lower(email) = $1 AND ativo', [email]);
  const u = rows[0];
  // A resposta é sempre a mesma, exista ou não a conta (não se revela quem tem conta)
  if (!u) return res.json(RESPOSTA_PEDIDO);

  const recentes = await consulta(
    `SELECT count(*)::int AS n FROM recuperacao_password
     WHERE id_utilizador = $1 AND data_criacao > now() - interval '1 hour'`, [u.id_utilizador]);
  if (recentes.rows[0].n >= MAX_PEDIDOS_POR_HORA) return res.json(RESPOSTA_PEDIDO);

  const token = crypto.randomBytes(32).toString('base64url');
  const codigo = String(crypto.randomInt(0, 1000000)).padStart(6, '0');
  const tokenHash = sha256(token);
  await consulta('UPDATE recuperacao_password SET usado_em = now() WHERE id_utilizador = $1 AND usado_em IS NULL',
    [u.id_utilizador]);
  await consulta(
    `INSERT INTO recuperacao_password (id_utilizador, token_hash, codigo_hash, origem, expira_em)
     VALUES ($1, $2, $3, 'app', now() + make_interval(mins => $4))`,
    [u.id_utilizador, tokenHash, sha256(`${tokenHash}:${codigo}`), VALIDADE_MINUTOS]);

  const site = (process.env.SITE_URL || 'https://labcatdomingos.onrender.com').replace(/\/$/, '');
  const link = `${site}/recuperar/${token}/`;
  await enviarEmail({
    para: u.email,
    nome: u.nome,
    assunto: 'Repor a palavra-passe — LAB Catarina Domingos',
    texto: `Olá ${u.nome},\n\nRecebemos um pedido para repor a palavra-passe da sua conta.\n\n`
      + `Na aplicação, use o código: ${codigo}\n\nNo computador, abra este link:\n${link}\n\n`
      + `O código e o link são válidos durante ${VALIDADE_MINUTOS} minutos e só podem ser usados uma vez.\n`
      + 'Se não fez este pedido, ignore este e-mail: a palavra-passe atual mantém-se.',
    html: '<div style="font-family:Arial,sans-serif;font-size:15px;line-height:1.5;color:#222;max-width:520px">'
      + '<p style="font:600 13px Arial;letter-spacing:2px;color:#c9a33e;margin:0 0 18px">LAB CATARINA DOMINGOS</p>'
      + '<h1 style="font-size:20px;margin:0 0 16px;color:#070706">Repor a palavra-passe</h1>'
      + `<p>Olá ${escapar(u.nome)},</p><p>Recebemos um pedido para repor a palavra-passe da sua conta. Na aplicação, escreva este código:</p>`
      + `<p style="margin:18px 0;font:600 28px/1 monospace;letter-spacing:6px;color:#070706">${codigo}</p>`
      + `<p>No computador, use o botão:</p><p style="margin:22px 0"><a href="${link}" style="background:#c9a33e;color:#070706;padding:12px 18px;text-decoration:none;font-weight:600;display:inline-block">Escolher nova palavra-passe</a></p>`
      + `<p style="font-size:13px;color:#666">Válido durante ${VALIDADE_MINUTOS} minutos, uma única vez. Se não fez este pedido, ignore este e-mail.</p></div>`,
  });
  res.json(RESPOSTA_PEDIDO);
}));

router.post('/recuperar-password/confirmar/', assincrono(async (req, res) => {
  const email = String(req.body.email || '').trim().toLowerCase();
  const codigo = String(req.body.codigo || '').trim();
  const password = String(req.body.password || '');
  if (!email || !/^\d{6}$/.test(codigo)) return res.status(400).json({ erro: 'Indique o email e o código de 6 dígitos.' });
  const invalida = erroPassword(password);
  if (invalida) return res.status(400).json({ erro: invalida });

  const { rows } = await consulta(
    `SELECT r.id_recuperacao, r.id_utilizador, r.token_hash, r.codigo_hash
     FROM   vw_recuperacoes_ativas r JOIN utilizador u ON u.id_utilizador = r.id_utilizador
     WHERE  lower(u.email) = $1 AND u.ativo
     ORDER  BY r.data_criacao DESC LIMIT 1`, [email]);
  const pedido = rows[0];
  if (!pedido) return res.status(400).json({ erro: 'Código inválido ou expirado. Peça um novo.' });

  const certo = Buffer.from(pedido.codigo_hash);
  const recebido = Buffer.from(sha256(`${pedido.token_hash}:${codigo}`));
  if (!crypto.timingSafeEqual(certo, recebido)) {
    const t = await consulta(
      'UPDATE recuperacao_password SET tentativas = tentativas + 1 WHERE id_recuperacao = $1 RETURNING tentativas',
      [pedido.id_recuperacao]);
    const restantes = MAX_TENTATIVAS - t.rows[0].tentativas;
    if (restantes <= 0) return res.status(429).json({ erro: 'Demasiadas tentativas. Peça um novo código.' });
    return res.status(400).json({ erro: `Código errado. Restam ${restantes} tentativa${restantes === 1 ? '' : 's'}.` });
  }

  const cliente = await pool.connect();
  try {
    await cliente.query('BEGIN');
    await cliente.query('UPDATE utilizador SET password_hash = $1 WHERE id_utilizador = $2',
      [await gerarHash(password), pedido.id_utilizador]);
    await cliente.query('UPDATE recuperacao_password SET usado_em = now() WHERE id_utilizador = $1 AND usado_em IS NULL',
      [pedido.id_utilizador]);
    await cliente.query('COMMIT');
  } catch (erro) {
    await cliente.query('ROLLBACK');
    throw erro;
  } finally {
    cliente.release();
  }
  res.json({ mensagem: 'Password alterada. Já pode entrar com a nova password.' });
}));

// Perfil › Alterar palavra-passe (qualquer perfil, só a própria conta)
router.post('/alterar-password/', exigeLogin, assincrono(async (req, res) => {
  const atual = String(req.body.password_atual || '');
  const nova = String(req.body.password_nova || '');
  if (!atual || !nova) return res.status(400).json({ erro: 'Indique a password atual e a nova.' });
  const invalida = erroPassword(nova);
  if (invalida) return res.status(400).json({ erro: invalida });
  if (atual === nova) return res.status(400).json({ erro: 'A nova password tem de ser diferente da atual.' });

  const { rows } = await consulta('SELECT password_hash FROM utilizador WHERE id_utilizador = $1',
    [req.utilizador.id_utilizador]);
  if (!rows[0] || !(await verificarPassword(atual, rows[0].password_hash))) {
    return res.status(400).json({ erro: 'A password atual está errada.' });
  }
  await consulta('UPDATE utilizador SET password_hash = $1 WHERE id_utilizador = $2',
    [await gerarHash(nova), req.utilizador.id_utilizador]);
  res.json({ mensagem: 'Password alterada.' });
}));

module.exports = router;
