# Guess Game — Docker Compose

Jogo de adivinhação (Flask + React) empacotado com Docker Compose: **NGINX** (frontend + proxy reverso/load balancer) → **3× backend Flask** → **PostgreSQL** com volume persistente. O código da aplicação não foi alterado; só foram adicionados arquivos de infraestrutura.

## URL de acesso

Depois de `docker compose up -d --build`, abra: **http://localhost:8080**

(Porta configurável em `.env`, variável `HTTP_PORT`.)

## Pré-requisitos

Docker Engine 24+ e Docker Compose v2 (`docker compose`, com espaço).

## Como rodar

```bash
git clone https://github.com/pdr-brnd/Guess_Game.git
cd Guess_Game
docker compose up -d --build
docker compose ps          # todos "healthy"/"running"
```

Como jogar: na página inicial, crie um jogo com uma frase secreta e anote o `game_id`; em *Breaker*, informe o `game_id` e tente adivinhar.

Parar: `docker compose down` (mantém os dados). Apagar também o banco: `docker compose down -v`.

## Estrutura

| Arquivo | Função |
|---|---|
| `docker-compose.yml` | Orquestra `db`, `backend` (3 réplicas) e `frontend` |
| `Dockerfile` | Imagem do backend Flask (Python 3.12 + gunicorn) |
| `frontend/Dockerfile` | Build multi-stage: Node 18 compila o React → NGINX serve o resultado |
| `frontend/nginx.conf` | Frontend estático + proxy reverso com balanceamento |
| `postgres-init/01-schema.sql` | Cria a tabela `game` na primeira inicialização do banco |
| `.env` | Versões dos componentes, réplicas, porta e credenciais de demonstração |

## Decisões de design

**Serviços.** `frontend` (NGINX) é o único exposto ao host. O navegador fala só com ele: arquivos estáticos do React são servidos direto; `/create` e `/guess/<id>` (e `/health`) são encaminhados ao backend. Assim o front usa URLs relativas (`REACT_APP_BACKEND_URL` vazio no build), sem CORS e sem URL do backend fixada na imagem.

**Balanceamento.** O backend roda com `deploy.replicas: 3` (ajustável por `BACKEND_REPLICAS` ou `docker compose up -d --scale backend=5`). O DNS interno do Docker devolve um IP por réplica para o nome `backend`; o NGINX usa `resolver 127.0.0.11 valid=5s` com o host em variável, o que o faz reconsultar o DNS a cada poucos segundos e distribuir as requisições em round-robin. Vantagem sobre um bloco `upstream` estático: réplicas recriadas (atualização, falha) mudam de IP e o NGINX as enxerga sem reload. Se uma réplica falha, `proxy_next_upstream` repete a requisição em outra. O log do NGINX mostra o `upstream=` de cada requisição (`docker compose logs frontend`).

**Banco e volume.** Postgres 16 com o volume nomeado `pgdata` em `/var/lib/postgresql/data`, separado do ciclo de vida dos containers. `down` sem `-v` preserva os dados. O `01-schema.sql` cria a tabela `game` (mesmo schema de `repository/postgres.py`) na primeira subida: sem ele, as réplicas executariam `CREATE TABLE IF NOT EXISTS` simultaneamente e algumas cairiam com `UniqueViolation` (corrida do Postgres no catálogo).

**Redes.** `app` liga NGINX e backends; `data` é `internal: true` e liga backends e Postgres, sem rota para fora. O banco não é alcançável do host nem do NGINX.

**Resiliência.** Todos os serviços têm `restart: always`. Healthchecks: `pg_isready` no banco e `GET /health` nos backends; `depends_on` com `service_healthy` garante a ordem db → backend → frontend.

**Backend.** `gunicorn` (2 workers por réplica) em vez do servidor de desenvolvimento do Flask, rodando como usuário sem privilégios. A configuração do banco vai pelas variáveis `FLASK_DB_*` que a aplicação já lê.

## Atualização de componentes

Todas as versões ficam no `.env`. Troque o valor e reaplique. Exemplo, NGINX 1.27 -> 1.28:

1. No `.env`, altere `NGINX_VERSION=1.27` para `NGINX_VERSION=1.28` (em qualquer editor).
2. Reaplique:

```bash
docker compose up -d --build
```

O Compose recria apenas os serviços cujas imagens mudaram.

| Componente | Variável | Efeito |
|---|---|---|
| PostgreSQL | `POSTGRES_VERSION` | Troca a imagem `postgres:<versão>-alpine`; volume reaproveitado |
| Backend | `PYTHON_VERSION`, `BACKEND_VERSION` | Reconstrói a imagem com outro Python / nova tag |
| Frontend | `NODE_VERSION`, `NGINX_VERSION`, `FRONTEND_VERSION` | Reconstrói o build React / troca o NGINX |

Atualizar só um serviço: `docker compose up -d --build backend`.

Observações: (1) mudança de **versão maior** do Postgres (ex.: 16→17) não reaproveita o diretório de dados; faça antes `docker compose exec db pg_dumpall -U postgres > backup.sql` e restaure depois. Versões menores (16.x) são só trocar a tag. (2) As imagens `guess-game/backend` e `guess-game/frontend` são construídas localmente; para usar um registry, troque `build:` por `image: registry/…:tag`.

## Testes de resiliência

```bash
# Ver o balanceamento (campo upstream= alterna entre IPs)
for i in $(seq 6); do curl -s localhost:8080/health; done
docker compose logs frontend | tail

# Simular falha de uma réplica (encerra o processo principal por dentro):
# o jogo continua e o container volta sozinho (RestartCount sobe)
docker compose exec backend python -c "import os,signal; os.kill(1, signal.SIGTERM)"
curl -s localhost:8080/health
docker compose ps
docker inspect -f '{{.RestartCount}}' guess-game-backend-1
# Obs.: "docker kill"/"docker stop" contam como parada manual e o Docker
# não aplica a política de restart nesses casos (comportamento do Docker).

# Persistência: crie um jogo, rode "docker compose restart db" e jogue de novo com o mesmo game_id
```

## Credenciais

`.env` contém credenciais **de demonstração** do banco (`postgres` / `secretpass`). Em uso real, troque-as e não versione o `.env`.
