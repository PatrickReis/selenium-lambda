# 🚀 Web Scraping com Selenium Lambda Docker

> **Executando Web Scraping Serverless com Chrome Headless na AWS Lambda**

---

## 📖 Introdução

Você já precisou fazer web scraping de páginas que renderizam conteúdo via JavaScript? Ou automatizar a captura de screenshots de sites dinâmicos? Se você tentou fazer isso em uma AWS Lambda tradicional, provavelmente descobriu que **não é nada trivial**.

Este projeto resolve exatamente esse problema: **executar um navegador Chrome real dentro de uma função Lambda**, permitindo scraping de qualquer site — inclusive SPAs (Single Page Applications) e páginas com conteúdo dinâmico.

---

## 🤔 O Problema: Por que é tão difícil?

### A Dor do Web Scraping Moderno

O web scraping evoluiu. Antigamente, bastava fazer uma requisição HTTP e parsear o HTML retornado. Hoje, a realidade é diferente:

- **70%+ dos sites modernos** usam JavaScript para renderizar conteúdo
- Frameworks como React, Vue e Angular constroem a página no cliente
- APIs protegidas por tokens dinâmicos e fingerprinting
- Conteúdo carregado via lazy loading e infinite scroll

**Resultado:** Uma simples requisição `requests.get()` retorna uma página vazia ou incompleta.

### Por que não usar Lambda "normal"?

A AWS Lambda tem limitações que tornam a execução de browsers praticamente impossível:

| Limitação | Impacto |
|-----------|---------|
| **Pacote máximo de 250MB** | Chrome + ChromeDriver ultrapassam facilmente |
| **Layers limitadas a 250MB** | Mesmo com compressão, não cabe |
| **Sem acesso a /dev/shm** | Chrome precisa de memória compartilhada |
| **Ambiente read-only** | Exceto /tmp (512MB padrão) |
| **Dependências de sistema** | Sem `apt-get` ou `dnf` disponível |

### Tentativas Frustradas Comuns

```
❌ Usar selenium com Lambda Layer → Excede limite de tamanho
❌ Compilar Chrome manualmente → Faltam dependências do sistema
❌ Usar chrome-aws-lambda (deprecated) → Não funciona com Python 3.10+
❌ Puppeteer com Node.js → Mesmos problemas de tamanho
```

---

## ✅ A Solução: Container Images

Desde dezembro de 2020, a AWS permite usar **imagens Docker** como runtime para Lambda. Isso muda tudo:

### Vantagens dos Containers

| Característica | Benefício |
|----------------|-----------|
| **Até 10GB de imagem** | Espaço de sobra para Chrome + dependências |
| **Controle total do ambiente** | Instalar qualquer pacote do sistema |
| **Reprodutibilidade** | Mesmo ambiente em dev e prod |
| **Flexibilidade** | Qualquer versão de Python, Chrome, etc |

### Como Esta Solução Funciona

```
┌─────────────────────────────────────────────────────────────┐
│                    AWS Lambda Container                     │
│  ┌─────────────────────────────────────────────────────┐    │
│  │  Python 3.14 Runtime                                │    │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  │    │
│  │  │  Selenium   │  │   Chrome    │  │ ChromeDriver│  │    │
│  │  │  WebDriver  │──│  Headless   │──│  v131.x     │  │    │
│  │  └─────────────┘  └─────────────┘  └─────────────┘  │    │
│  └─────────────────────────────────────────────────────┘    │
│                              │                              │
│                              ▼                              │
│                    ┌─────────────────┐                      │
│                    │   /tmp (10GB)   │                      │
│                    │  - user-data    │                      │
│                    │  - screenshots  │                      │
│                    │  - cache        │                      │
│                    └─────────────────┘                      │
└─────────────────────────────────────────────────────────────┘
```

---

## 🎯 Casos de Uso Recomendados

### ✅ Ideal Para

| Caso de Uso | Exemplo |
|-------------|---------|
| **Scraping de SPAs** | Extrair dados de dashboards React/Vue |
| **Monitoramento de preços** | E-commerces com preços dinâmicos |
| **Captura de screenshots** | Gerar previews de URLs para SEO |
| **Testes E2E automatizados** | Smoke tests em produção |
| **Extração de dados protegidos** | Sites com anti-bot básico |
| **Geração de PDFs** | Converter páginas web em PDF |
| **Preenchimento de formulários** | Automação de cadastros |

### ⚠️ Considere Alternativas Se

| Cenário | Alternativa Sugerida |
|---------|---------------------|
| Scraping de alto volume (>1000/hora) | EC2 ou Fargate com pool de browsers |
| Sites com Cloudflare Enterprise | Serviços especializados (Browserless, ScrapingBee) |
| Execução contínua (24/7) | Container em ECS/EKS |
| Latência crítica (<1s) | Lambda com Provisioned Concurrency |

---

## 🏗️ Arquitetura do Projeto

```
selenium-lambda-docker/
│
├── lambda_function.py    # Handler principal da Lambda
│   └── Ações: get_title, get_text, get_url, screenshot
│
├── Dockerfile            # Imagem baseada em public.ecr.aws/lambda/python:3.14
│   ├── Chrome Headless (131.0.6778.204)
│   ├── ChromeDriver (131.0.6778.204)
│   └── Dependências de sistema (GTK, NSS, ALSA, etc)
│
├── deploy-docker.sh      # Script automatizado de deploy
│   ├── Cria repositório ECR
│   ├── Build multi-arch (linux/amd64)
│   ├── Push para ECR
│   └── Atualiza função Lambda
│
└── .gitignore            # Arquivos ignorados
```

---

## 🔧 Configurações Técnicas Importantes

### Chrome Options Essenciais

O Chrome precisa de configurações específicas para rodar no ambiente Lambda:

```python
# Obrigatórios para Lambda
chrome_options.add_argument('--headless=new')      # Modo headless moderno
chrome_options.add_argument('--no-sandbox')         # Lambda não suporta sandbox
chrome_options.add_argument('--disable-dev-shm-usage')  # Usa /tmp ao invés de /dev/shm
chrome_options.add_argument('--single-process')     # Evita fork de processos
chrome_options.add_argument('--no-zygote')          # Desativa zygote process

# Otimizações de performance
chrome_options.add_argument('--disable-gpu')
chrome_options.add_argument('--disable-extensions')
chrome_options.add_argument('--disable-background-networking')
```

### Recursos da Lambda

| Configuração | Valor Recomendado | Por quê? |
|--------------|-------------------|----------|
| **Memória** | 1536 MB (mínimo) | Chrome consome ~800MB |
| **Timeout** | 120 segundos | Páginas pesadas demoram |
| **Ephemeral Storage** | 512 MB+ | Screenshots e cache |
| **Arquitetura** | x86_64 | Chrome otimizado para x86 |

---

## 🚀 Guia de Implementação

### Pré-requisitos

```bash
# Verificar instalações
docker --version        # Docker 20.10+
aws --version          # AWS CLI 2.x
docker buildx version  # Buildx para multi-arch
```

### Deploy em 3 Passos

```bash
# 1. Clone o repositório
git clone https://github.com/seu-usuario/selenium-lambda-docker.git
cd selenium-lambda-docker

# 2. Configure AWS CLI (se ainda não configurou)
aws configure

# 3. Execute o deploy
chmod +x deploy-docker.sh
./deploy-docker.sh
```

### Testando a Função

```bash
# Obter título de uma página
aws lambda invoke \
  --function-name selenium-scraper-docker \
  --cli-binary-format raw-in-base64-out \
  --payload '{"url":"https://example.com","action":"get_title"}' \
  response.json

cat response.json | jq .
```

**Resposta esperada:**
```json
{
  "statusCode": 200,
  "body": "{\"success\": true, \"result\": {\"title\": \"Example Domain\"}}"
}
```

---

## 📊 Performance e Custos

### Tempo de Execução Típico

| Operação | Tempo Médio | Cold Start |
|----------|-------------|------------|
| `get_title` | 3-5s | +8-12s |
| `get_text` | 4-6s | +8-12s |
| `screenshot` | 5-8s | +8-12s |

### Estimativa de Custos (us-east-1)

| Volume Mensal | Custo Aproximado* |
|---------------|-------------------|
| 1.000 execuções | ~$0.50 |
| 10.000 execuções | ~$5.00 |
| 100.000 execuções | ~$50.00 |

*Considerando 1536MB de memória e 10s de execução média.

---

## 🛡️ Boas Práticas

### Segurança

```bash
# ❌ Não faça
- Commitar credenciais AWS
- Usar a Lambda em VPC sem necessidade
- Permitir URLs arbitrárias sem validação

# ✅ Faça
- Use IAM roles com least privilege
- Valide e sanitize URLs de entrada
- Configure VPC apenas se precisar acessar recursos internos
```

### Performance

```python
# ❌ Evite
driver.implicitly_wait(30)  # Espera fixa longa

# ✅ Prefira
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC

wait = WebDriverWait(driver, 10)
element = wait.until(EC.presence_of_element_located((By.ID, "content")))
```

### Resiliência

```python
# Sempre feche o driver
try:
    driver = webdriver.Chrome(...)
    # ... operações
finally:
    if driver:
        driver.quit()
```

---

## 🐛 Troubleshooting

### Problemas Comuns

| Erro | Causa | Solução |
|------|-------|---------|
| `Chrome failed to start` | Memória insuficiente | Aumente para 1536MB+ |
| `Timeout expired` | Página muito pesada | Aumente timeout da Lambda |
| `session not created` | Versão incompatível | Chrome e ChromeDriver devem ter mesma versão |
| `DevToolsActivePort` | Conflito de processos | Adicione `--disable-dev-shm-usage` |

### Debug Avançado

Os logs do ChromeDriver são capturados automaticamente em caso de erro:

```python
# Na resposta de erro
{
  "statusCode": 500,
  "body": {
    "success": false,
    "error": "session not created",
    "chromedriver_log": "Starting ChromeDriver 131.0.6778.204..."
  }
}
```

---

## 🔄 Evoluções Futuras

- [ ] Suporte a múltiplas abas/janelas
- [ ] Pool de conexões reutilizáveis (Provisioned Concurrency)
- [ ] Integração com S3 para screenshots
- [ ] Suporte a proxy rotativo
- [ ] Ações customizadas via seletores CSS/XPath

---

## 📚 Referências

- [AWS Lambda Container Images](https://docs.aws.amazon.com/lambda/latest/dg/images-create.html)
- [Selenium Python Documentation](https://selenium-python.readthedocs.io/)
- [Chrome for Testing](https://googlechromelabs.github.io/chrome-for-testing/)
- [Best Practices for Lambda Container Images](https://aws.amazon.com/blogs/compute/best-practices-for-developing-on-aws-lambda/)

---

## 🛠️ Tecnologias Utilizadas

| Tecnologia | Versão | Função |
|------------|--------|--------|
| Python | 3.14 | Runtime da Lambda |
| Selenium | Latest | Automação do browser |
| Chrome | 131.0.6778.204 | Browser headless |
| ChromeDriver | 131.0.6778.204 | Interface WebDriver |
| Docker | 20.10+ | Containerização |
| AWS Lambda | Container Runtime | Execução serverless |
| Amazon ECR | - | Registry de containers |

---

## 👤 Autor

**Patrick Reis**

---

## 📄 Licença

Este projeto é privado e de uso interno.

---

<p align="center">
  <b>🚀 Serverless Web Scraping Made Possible</b>
</p>
