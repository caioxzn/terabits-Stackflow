#!/usr/bin/env bash

# ==========================================
# TERABITS - DEPLOY AUTOMATIZADO
# ==========================================

set -u

COMPOSE_FILE="docker-compose.yml"
VERSION_FILE="${VERSION_FILE:-$HOME/.local/state/terabits-stackflow/last_stable_version}"
CONTAINER_NAME="terabits-api"
IMAGE_REPOSITORY="ghcr.io/caioxzn/terabits-stackflow"
TIMEOUT_SECONDS=60

# ------------------------------------------
# Argumentos
# ------------------------------------------

if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
    echo "Uso: $0 <image-tag> [--simulate-health-failure]"
    exit 1
fi

IMAGE_TAG="$1"
SIMULATE_HEALTH_FAILURE="false"

if [ "$#" -eq 2 ]; then
    if [ "$2" = "--simulate-health-failure" ]; then
        SIMULATE_HEALTH_FAILURE="true"
    else
        echo "ERRO: Argumento desconhecido: $2"
        echo "Uso: $0 <image-tag> [--simulate-health-failure]"
        exit 1
    fi
fi

# ------------------------------------------
# Função de health check
# ------------------------------------------

wait_for_health_check() {
    local elapsed=0
    local status

    while [ "$elapsed" -lt "$TIMEOUT_SECONDS" ]; do

        if ! status=$(docker inspect \
            --format='{{.State.Health.Status}}' \
            "$CONTAINER_NAME" 2>/dev/null); then
            HEALTH_STATUS="missing"
            return
        fi

        if [ "$status" = "healthy" ]; then
            HEALTH_STATUS="healthy"
            return
        fi

        if [ "$status" = "unhealthy" ]; then
            HEALTH_STATUS="unhealthy"
            return
        fi

        echo "Health check: $status ($elapsed/$TIMEOUT_SECONDS segundos)"

        sleep 2
        elapsed=$((elapsed + 2))
    done

    HEALTH_STATUS="timeout"
}

# ------------------------------------------
# Início do deploy
# ------------------------------------------

echo "=================================="
echo " TERABITS - DEPLOY AUTOMATIZADO"
echo "=================================="

# Verificar Docker
if ! docker info >/dev/null 2>&1; then
    echo "ERRO: Docker não está disponível."
    exit 1
fi

# Identificar versão estável
mkdir -p "$(dirname "$VERSION_FILE")"

if [ -f "$VERSION_FILE" ]; then
    PREVIOUS_TAG=$(tr -d '[:space:]' < "$VERSION_FILE")
else
    PREVIOUS_TAG="main"
fi

echo "Versão anterior: $PREVIOUS_TAG"
echo "Nova versão: $IMAGE_TAG"

# Baixar nova imagem
echo ""
echo "Baixando nova imagem..."

if ! docker pull "$IMAGE_REPOSITORY:$IMAGE_TAG"; then
    echo "ERRO: Falha ao baixar a imagem."
    exit 1
fi

# Configurar variáveis utilizadas pelo Docker Compose
export IMAGE_TAG
export SIMULATE_HEALTH_FAILURE

# ------------------------------------------
# Iniciar nova versão
# ------------------------------------------

echo ""
echo "Iniciando nova versão..."

if docker compose -f "$COMPOSE_FILE" up -d --force-recreate; then

    echo ""
    echo "Aguardando validação de saúde..."

    wait_for_health_check

    HEALTH_STATUS="$HEALTH_STATUS"

    # Validar imagem em execução
    RUNNING_IMAGE=$(docker inspect \
        --format='{{.Config.Image}}' \
        "$CONTAINER_NAME" 2>/dev/null || true)

    EXPECTED_IMAGE="$IMAGE_REPOSITORY:$IMAGE_TAG"

    if [ "$RUNNING_IMAGE" != "$EXPECTED_IMAGE" ]; then
        echo "ERRO: A imagem em execução não corresponde à versão solicitada."
        echo "Esperada: $EXPECTED_IMAGE"
        echo "Encontrada: $RUNNING_IMAGE"
        HEALTH_STATUS="image-mismatch"
    fi

    if [ "$HEALTH_STATUS" = "healthy" ]; then

        echo ""
        echo "DEPLOY CONCLUIDO COM SUCESSO!"

        printf '%s\n' "$IMAGE_TAG" > "$VERSION_FILE"

        echo "Versão estável registrada: $IMAGE_TAG"

        export SIMULATE_HEALTH_FAILURE="false"

        exit 0
    fi

    echo "Falha na validação: $HEALTH_STATUS"

else
    echo "ERRO ao iniciar a nova versão."
fi

# ------------------------------------------
# Rollback
# ------------------------------------------

echo ""
echo "Iniciando rollback..."

export IMAGE_TAG="$PREVIOUS_TAG"
export SIMULATE_HEALTH_FAILURE="false"

if ! docker compose -f "$COMPOSE_FILE" up -d --force-recreate; then
    echo "ERRO CRÍTICO: Falha ao iniciar a versão anterior."
    exit 1
fi

echo ""
echo "Validando versão anterior..."

wait_for_health_check

ROLLBACK_STATUS="$HEALTH_STATUS"

if [ "$ROLLBACK_STATUS" = "healthy" ]; then

    echo ""
    echo "ROLLBACK CONCLUIDO COM SUCESSO!"
    echo "Versão restaurada: $PREVIOUS_TAG"

    exit 1
fi

echo "ERRO CRÍTICO: Rollback não ficou saudável."
echo "Estado: $ROLLBACK_STATUS"

exit 1