
param(
    [Parameter(Mandatory = $true)]
    [string]$ImageTag,

    [switch]$SimulateHealthFailure
)

$ErrorActionPreference = "Stop"

$ComposeFile = "docker-compose.yml"
$VersionFile = ".last_stable_version"
$ContainerName = "terabits-api"

function Wait-ForHealthCheck {
    param(
        [int]$TimeoutSeconds = 60
    )

    $Elapsed = 0

    while ($Elapsed -lt $TimeoutSeconds) {

        $Status = docker inspect --format='{{.State.Health.Status}}' $ContainerName 2>$null

        if ($LASTEXITCODE -ne 0) {
            return "missing"
        }

        if ($Status -eq "healthy") {
            return "healthy"
        }

        if ($Status -eq "unhealthy") {
            return "unhealthy"
        }

        Write-Host "Health check: $Status ($Elapsed/$TimeoutSeconds segundos)"

        Start-Sleep -Seconds 2
        $Elapsed += 2
    }

    return "timeout"
}

Write-Host "=================================="
Write-Host " TERABITS - DEPLOY AUTOMATIZADO"
Write-Host "=================================="

# Verificar Docker
docker info | Out-Null

if ($LASTEXITCODE -ne 0) {
    Write-Host "ERRO: Docker não está disponível."
    exit 1
}

# Identificar versão estável
if (Test-Path $VersionFile) {
    $PreviousTag = (Get-Content $VersionFile -Raw).Trim()
}
else {
    $PreviousTag = "main"
}

Write-Host "Versão anterior: $PreviousTag"
Write-Host "Nova versão: $ImageTag"

# Baixar nova imagem
Write-Host "`nBaixando nova imagem..."

docker pull "ghcr.io/caioxzn/terabits-stackflow:$ImageTag"

if ($LASTEXITCODE -ne 0) {
    Write-Host "ERRO: Falha ao baixar a imagem."
    exit 1
}

# Configurar simulação
if ($SimulateHealthFailure) {
    $env:SIMULATE_HEALTH_FAILURE = "true"
}
else {
    $env:SIMULATE_HEALTH_FAILURE = "false"
}

# Iniciar nova versão
Write-Host "`nIniciando nova versão..."

docker compose -f $ComposeFile up -d --force-recreate

$DeployStarted = ($LASTEXITCODE -eq 0)

if ($DeployStarted) {
    Write-Host "`nAguardando validação de saúde..."

    $HealthStatus = Wait-ForHealthCheck

    if ($HealthStatus -eq "healthy") {

        Write-Host "`nDEPLOY CONCLUIDO COM SUCESSO!"

        Set-Content -Path $VersionFile -Value $ImageTag

        Write-Host "Versão estável registrada: $ImageTag"

        $env:SIMULATE_HEALTH_FAILURE = "false"
        exit 0
    }

    Write-Host "Falha na validação: $HealthStatus"
}
else {
    Write-Host "ERRO ao iniciar a nova versão."
}

# Rollback
Write-Host "`nIniciando rollback..."

$env:SIMULATE_HEALTH_FAILURE = "false"

docker compose -f $ComposeFile up -d --force-recreate

if ($LASTEXITCODE -ne 0) {
    Write-Host "ERRO CRÍTICO: Falha ao iniciar a versão anterior."
    exit 1
}

Write-Host "`nValidando versão anterior..."

$RollbackStatus = Wait-ForHealthCheck

if ($RollbackStatus -eq "healthy") {

    Write-Host "`nROLLBACK CONCLUIDO COM SUCESSO!"
    Write-Host "Versão restaurada: $PreviousTag"

    exit 1
}

Write-Host "ERRO CRÍTICO: Rollback não ficou saudável."
Write-Host "Estado: $RollbackStatus"

exit 1
