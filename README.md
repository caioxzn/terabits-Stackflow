# Terabits StackFlow

**Automação de CI/CD, deploy e rollback para aplicações containerizadas.**

## Sobre o projeto

O **Terabits StackFlow** é uma Prova de Conceito (PoC) desenvolvida no Projeto Integrador da formação em DevOps da Aponti.

O projeto demonstra uma abordagem simplificada para automatizar o ciclo de entrega de aplicações, desde a execução de testes automatizados até a construção, publicação e implantação de imagens Docker.

A solução considera um cenário de infraestrutura baseado em VPS e containers, priorizando a padronização dos processos, a redução de etapas manuais e a recuperação automática em caso de falhas.

**Importante:** a PoC foi desenvolvida em ambiente de laboratório e não está implantada na infraestrutura real da Terabits Software.

## Objetivos

- Automatizar testes durante o processo de integração contínua.
- Construir e publicar imagens Docker no GitHub Container Registry (GHCR).
- Automatizar implantações utilizando Docker Compose.
- Validar a aplicação por meio de health checks.
- Implementar rollback automático para a última versão estável.

## Arquitetura

A solução integra GitHub Actions, Docker, GHCR e um runner self-hosted para automatizar o processo de entrega.

### Fluxo de funcionamento

1. O desenvolvedor realiza um push ou abre um Pull Request.
2. O GitHub Actions executa os testes automatizados com Pytest.
3. Após a aprovação dos testes, a imagem Docker é construída.
4. Em eventos de push, a imagem é publicada no GHCR.
5. Quando ocorre um push na `main`, o runner self-hosted executa o deploy.
6. O script `deploy.sh` utiliza Docker Compose para iniciar a nova versão.
7. Um health check verifica o funcionamento da aplicação.
8. Caso ocorra uma falha, a última versão estável é restaurada automaticamente.

### Diagrama

```text
             GITHUB REPOSITORY
                     |
                     v
               GITHUB ACTIONS
                     |
                     v
             TESTES AUTOMATIZADOS
                   PYTEST
                     |
                     v
                DOCKER BUILD
                     |
                     v
                    GHCR
                     |
               Push na main
                     |
                     v
             SELF-HOSTED RUNNER
                     |
                     v
                  deploy.sh
                     |
                     v
               DOCKER COMPOSE
                     |
                     v
                NOVA VERSÃO
                     |
                     v
                HEALTH CHECK
                 /       \
                v         v
            Saudável    Falha
                |         |
                v         v
          Versão estável ROLLBACK
                            |
                            v
                    Versão anterior
                       restaurada
```

### Comportamento da pipeline

A pipeline está definida em `.github/workflows/ci.yml` e possui três jobs: testes, construção/publicação da imagem e deploy.

| Evento | Testes | Build | Publicação | Deploy |
|---|---|---|---|---|
| Pull Request | Sim | Sim | Não | Não |
| Push na `develop` | Sim | Sim | Sim | Não |
| Push na `main` | Sim | Sim | Sim | Sim |

O deploy é executado exclusivamente após um push na `main`, utilizando um runner self-hosted com ambiente Linux e acesso ao Docker.

## Tecnologias utilizadas

| Tecnologia | Finalidade |
|---|---|
| Python 3.14 | Linguagem da aplicação. |
| FastAPI | Desenvolvimento da API. |
| Pytest | Testes automatizados. |
| Docker | Construção e execução de containers. |
| Docker Compose | Gerenciamento da aplicação containerizada. |
| GitHub Actions | Automação do CI/CD. |
| GHCR | Armazenamento das imagens Docker. |
| Bash | Automação do deploy e rollback. |
| WSL | Ambiente Linux utilizado no laboratório para executar o runner self-hosted. |
| PowerShell | Linguagem utilizada em uma implementação alternativa do script de deploy. |

## Estrutura do projeto

```text
terabits-stackflow/
├── .github/
│   └── workflows/
│       └── ci.yml
├── app/
│   ├── main.py
│   └── services.py
├── tests/
│   ├── test_api.py
│   └── test_unit.py
├── .gitignore
├── Dockerfile
├── docker-compose.yml
├── deploy.sh
├── requirements.txt
└── README.md
```

## Estratégia de branches

O projeto utiliza branches separadas para organizar o desenvolvimento e manter uma implementação alternativa do script de deploy.

- **`main`:** branch principal, destinada à versão integrada e ao fluxo de deploy automatizado.
- **`develop`:** branch de desenvolvimento, que contém a implementação atual do processo de deploy utilizando Bash (`deploy.sh`).
- **`powershell`:** branch independente que mantém uma implementação alternativa do script de deploy utilizando PowerShell (`script.ps1`).

Durante a evolução do projeto, o script PowerShell foi mantido na branch `powershell`, enquanto na `develop` foi substituído pela implementação em Bash. Dessa forma, as duas abordagens ficam separadas, sem interferir no fluxo principal de CI/CD.

## Aplicação

A aplicação desenvolvida com FastAPI funciona como um serviço de exemplo para demonstrar o processo de CI/CD.

| Método | Endpoint | Descrição |
|---|---|---|
| GET | `/health` | Verifica a saúde da aplicação. |
| POST | `/applications` | Cadastra uma aplicação. |
| GET | `/applications` | Lista as aplicações cadastradas. |

A documentação interativa da API está disponível em `/docs`.

## Deploy e rollback

O processo de implantação é automatizado pelo script `deploy.sh`, que recebe como parâmetro a tag da imagem Docker a ser implantada.

Durante o deploy, o script:

1. Verifica a disponibilidade do Docker.
2. Identifica a última versão estável registrada.
3. Baixa a nova imagem do GHCR.
4. Atualiza a aplicação utilizando Docker Compose.
5. Aguarda a validação do health check.

### Rollback automático

Se a nova versão não passar no health check, o script:

1. Identifica a última versão estável.
2. Restaura a imagem anterior.
3. Recria o container utilizando Docker Compose.
4. Executa novamente o health check para validar a recuperação.

A última versão estável é registrada em um arquivo persistente fora do repositório:

```text
$HOME/.local/state/terabits-stackflow/last_stable_version
```

Se o rollback for concluído com sucesso, o script informa a recuperação, mas retorna código de saída 1 para que o GitHub Actions registre que a nova implantação falhou.

## Executando localmente

### Pré-requisitos

- Python 3.14 ou superior compatível.
- Git.
- Docker e Docker Compose.

### 1. Clonar o repositório

```bash
git clone https://github.com/caioxzn/terabits-stackflow.git
cd terabits-stackflow
```

### 2. Criar e ativar o ambiente virtual

**Windows:**

```powershell
python -m venv .venv
.venv\Scripts\activate
```

**Linux:**

```bash
python3 -m venv .venv
source .venv/bin/activate
```

### 3. Instalar as dependências

```bash
python -m pip install --upgrade pip
pip install -r requirements.txt
```

### 4. Executar os testes

```bash
python -m pytest -v
```

### 5. Iniciar a aplicação

```bash
uvicorn app.main:app --reload
```

A API estará disponível em `http://localhost:8000` e sua documentação em `http://localhost:8000/docs`.

## Testando o rollback

O mecanismo de recuperação pode ser validado utilizando o parâmetro `--simulate-health-failure` do script `deploy.sh`.

Esse parâmetro simula uma falha no endpoint `/health`, permitindo testar o comportamento do rollback sem provocar uma falha real.

Exemplo:

```bash
./deploy.sh "sha-IDENTIFICADOR_DO_COMMIT" --simulate-health-failure
```

Durante a simulação, a nova versão é implantada, o health check identifica a falha e o script tenta restaurar a última versão estável.

**Observação:** o parâmetro é destinado exclusivamente aos testes do mecanismo de rollback e não deve ser utilizado em implantações normais.

## Limitações da PoC

Por se tratar de uma demonstração técnica, algumas funcionalidades não fazem parte do escopo atual:

- Não está implantada na infraestrutura real da Terabits Software.
- Utiliza Docker Compose, sem Kubernetes.
- Não contempla alta disponibilidade ou infraestrutura distribuída.
- Não possui monitoramento centralizado ou observabilidade avançada.

Essas limitações são intencionais e estão alinhadas à proposta de desenvolver uma solução inicial, simples e adequada ao cenário considerado.

## Considerações finais

O Terabits stackflow demonstra como ferramentas do ecossistema DevOps podem ser integradas para automatizar etapas importantes do ciclo de entrega de software.

A solução reúne testes automatizados, construção e publicação de imagens Docker, deploy e rollback baseado em health checks, buscando reduzir intervenções manuais e aumentar a confiabilidade do processo de implantação.
