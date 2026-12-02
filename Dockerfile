# Backend Flask (guess_game) — imagem do serviço "backend"
ARG PYTHON_VERSION=3.12
FROM python:${PYTHON_VERSION}-slim

ENV PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

# Dependências primeiro, para aproveitar o cache de camadas
COPY requirements.txt .
RUN pip install -r requirements.txt gunicorn==23.0.0

# Código da aplicação (sem alterações)
COPY run.py .
COPY guess ./guess
COPY repository ./repository

RUN useradd --system --no-create-home app
USER app

EXPOSE 5000

# Configuração do banco vem de variáveis FLASK_DB_* (ver docker-compose.yml)
CMD ["gunicorn", "--bind", "0.0.0.0:5000", "--workers", "2", "--access-logfile", "-", "run:app"]
