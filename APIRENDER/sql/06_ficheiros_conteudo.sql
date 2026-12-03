-- =====================================================================
-- Laboratório Catarina Domingos — Projeto Integrado IV
-- 06_ficheiros_conteudo.sql — conteúdo dos ficheiros enviados pela app
-- Correr depois do 05. Pode ser corrido de novo.
--
-- A tabela ficheiro guarda os metadados (nome no ficheiro_path, tipo,
-- visibilidade, tamanho). O conteúdo binário fica nesta tabela, ligada
-- 1:1 ao ficheiro, até existir o armazenamento S3 (Cloudflare R2).
-- O disco do Render é temporário, por isso não pode guardar ficheiros.
-- Limite: 15 MB por ficheiro (verificado na API).
-- =====================================================================

CREATE TABLE IF NOT EXISTS ficheiro_conteudo (
    id_ficheiro   INT PRIMARY KEY REFERENCES ficheiro (id_ficheiro) ON DELETE CASCADE,
    content_type  VARCHAR(100) NOT NULL DEFAULT 'application/octet-stream',
    conteudo      BYTEA NOT NULL
);
