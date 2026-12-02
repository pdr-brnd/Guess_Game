-- Executado apenas na primeira inicialização do volume (diretório de dados vazio).
-- Mesmo schema criado por repository/postgres.py. Criá-lo aqui evita a corrida de
-- "CREATE TABLE IF NOT EXISTS" quando várias réplicas do backend sobem ao mesmo tempo.
CREATE TABLE IF NOT EXISTS game (
    game_id  TEXT PRIMARY KEY,
    password TEXT,
    attempts INTEGER
);
